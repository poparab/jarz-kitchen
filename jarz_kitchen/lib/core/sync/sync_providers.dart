// Sync state, scheduling and the lifecycle widget main.dart wraps the app with.
import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../providers.dart';
import 'backend.dart';
import 'remote_store.dart';
import 'row_mapping.dart' show tableByName;
import 'settings_repo.dart';
import 'sync_service.dart';

class SyncState {
  const SyncState({this.running = false, this.lastAt, this.error, this.summary});
  final bool running;
  final DateTime? lastAt;
  final String? error;
  final String? summary;
}

/// How long after the last local change a sync starts.
final syncDebounceProvider = Provider<Duration>((ref) => const Duration(seconds: 5));

/// Waits between retries of a failed backend start; the last one repeats.
final backendRetryDelaysProvider =
    Provider<List<Duration>>((ref) => const [Duration(seconds: 15), Duration(seconds: 60), Duration(minutes: 5)]);

typedef SyncRun = Future<SyncReport> Function();

/// Returns the job of one full sync, or null while the backend is not ready. Tests override it.
final syncRunnerProvider = Provider<SyncRun? Function()>((ref) => () {
      final backend = ref.read(backendControllerProvider);
      if (!backend.ready || backend.householdId == null) return null;
      final client = ref.read(backendControllerProvider.notifier).client;
      if (client == null) return null;
      return SyncService(
        db: ref.read(dbProvider),
        remote: SupabaseRemoteStore(client, backend.householdId!),
        householdId: backend.householdId!,
      ).syncAll;
    });

class SyncController extends Notifier<SyncState> {
  Timer? _debounce;
  Future<void>? _inFlight;
  bool _dirty = false;

  @override
  SyncState build() {
    final db = ref.read(dbProvider);
    final sub = db
        .tableUpdates(TableUpdateQuery.onAllTables([for (final t in AppDatabase.syncedTables) tableByName(db, t)]))
        .listen((_) => localChanged());
    ref.onDispose(() {
      _debounce?.cancel();
      sub.cancel();
    });
    Future.microtask(() async {
      final v = await ref.read(settingsRepoProvider).get(SyncService.lastSyncKey);
      final at = DateTime.tryParse(v ?? '');
      if (ref.mounted && at != null && state.lastAt == null) {
        state = SyncState(running: state.running, lastAt: at, error: state.error, summary: state.summary);
      }
    });
    return const SyncState();
  }

  /// A synced table changed. Syncs shortly after the last change. A change during a sync (possibly one
  /// of the sync's own writes) asks for exactly one more run; that run writes nothing when nothing is
  /// new, so it cannot loop.
  void localChanged() {
    if (_inFlight != null) {
      _dirty = true;
      return;
    }
    if (ref.read(syncRunnerProvider)() == null) return; // the ready transition syncs everything
    _debounce?.cancel();
    _debounce = Timer(ref.read(syncDebounceProvider), () => unawaited(syncNow()));
  }

  /// Runs a full sync if the backend is ready. Never throws. While one runs, returns that one.
  Future<void> syncNow() {
    final current = _inFlight;
    if (current != null) return current;
    _debounce?.cancel();
    final run = ref.read(syncRunnerProvider)();
    if (run == null) return Future.value();
    return _inFlight = _run(run).whenComplete(() {
      _inFlight = null;
      if (_dirty && ref.mounted) {
        _dirty = false;
        localChanged();
      }
    });
  }

  Future<void> _run(SyncRun run) async {
    state = SyncState(running: true, lastAt: state.lastAt);
    try {
      final r = await run();
      if (!ref.mounted) return;
      state = SyncState(
        lastAt: r.ok ? DateTime.now() : state.lastAt,
        summary: r.toString(),
        error: r.ok ? null : 'Sync problem: ${[for (final e in r.errors.entries) '${e.key}: ${e.value}'].join('; ')}',
      );
    } catch (e) {
      if (ref.mounted) state = SyncState(lastAt: state.lastAt, error: 'Sync failed: $e');
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);

/// Wrap the app: `MaterialApp.router(builder: (c, child) => SyncLifecycle(child: child!), ...)`.
/// Syncs when the backend becomes ready, shortly after local changes, when the app goes to the
/// background, on resume and every 10 minutes while open. A failed backend start is retried.
class SyncLifecycle extends ConsumerStatefulWidget {
  const SyncLifecycle({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<SyncLifecycle> createState() => _SyncLifecycleState();
}

class _SyncLifecycleState extends ConsumerState<SyncLifecycle> with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _retry;
  int _attempt = 0;
  bool _background = false;

  void _kick() => unawaited(ref.read(syncControllerProvider.notifier).syncNow());

  bool _retryable(BackendState s) => s.status == BackendStatus.error && !s.permanent;

  void _refreshBackend() {
    _retry?.cancel();
    _retry = null;
    unawaited(ref.read(backendControllerProvider.notifier).refresh().then((_) {
      if (mounted) _onBackend(ref.read(backendControllerProvider)); // an unchanged state notifies nobody
    }));
  }

  void _onBackend(BackendState s) {
    if (s.checking) return;
    if (_retryable(s) && !_background) {
      final delays = ref.read(backendRetryDelaysProvider);
      _retry ??= Timer(delays[_attempt < delays.length ? _attempt : delays.length - 1], () {
        _attempt++;
        _refreshBackend();
      });
    } else {
      _retry?.cancel();
      _retry = null;
      if (s.status == BackendStatus.ready) _attempt = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual<BackendState>(backendControllerProvider, (_, next) => _onBackend(next), fireImmediately: true);
    ref.read(syncControllerProvider.notifier); // starts watching local changes
    _timer = Timer.periodic(const Duration(minutes: 10), (_) {
      if (_retryable(ref.read(backendControllerProvider))) {
        _refreshBackend();
      } else {
        _kick();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _background = false;
      _attempt = 0;
      if (_retryable(ref.read(backendControllerProvider))) {
        _refreshBackend();
      } else {
        _kick();
      }
    } else if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      _background = true;
      _retry?.cancel();
      _retry = null;
      _kick(); // best effort: the system may stop the app before it finishes
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<BackendStatus>(backendStatusProvider, (prev, next) {
      if (next == BackendStatus.ready) _kick();
    });
    return widget.child;
  }
}
