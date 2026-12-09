// Sync state, scheduling and the lifecycle widget main.dart wraps the app with.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'backend.dart';
import 'remote_store.dart';
import 'settings_repo.dart';
import 'sync_service.dart';

class SyncState {
  const SyncState({this.running = false, this.lastAt, this.error, this.summary});
  final bool running;
  final DateTime? lastAt;
  final String? error;
  final String? summary;
}

class SyncController extends Notifier<SyncState> {
  @override
  SyncState build() {
    Future.microtask(() async {
      final v = await ref.read(settingsRepoProvider).get(SyncService.lastSyncKey);
      final at = DateTime.tryParse(v ?? '');
      if (at != null && state.lastAt == null) state = SyncState(lastAt: at);
    });
    return const SyncState();
  }

  /// Runs a full sync if the backend is ready. Never throws.
  Future<void> syncNow() async {
    if (state.running) return;
    final backend = ref.read(backendControllerProvider);
    if (!backend.ready || backend.householdId == null) return;
    final client = ref.read(backendControllerProvider.notifier).client;
    if (client == null) return;
    state = SyncState(running: true, lastAt: state.lastAt);
    try {
      final svc = SyncService(
        db: ref.read(dbProvider),
        remote: SupabaseRemoteStore(client, backend.householdId!),
        householdId: backend.householdId!,
      );
      final r = await svc.syncAll();
      state = SyncState(
        lastAt: r.ok ? DateTime.now() : state.lastAt,
        summary: r.toString(),
        error: r.ok ? null : 'Sync problem: ${r.errors.entries.first.value}',
      );
    } catch (e) {
      state = SyncState(lastAt: state.lastAt, error: 'Sync failed: $e');
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);

/// Wrap the app: `MaterialApp.router(builder: (c, child) => SyncLifecycle(child: child!), ...)`.
/// Syncs when the backend becomes ready, on resume, and every 10 minutes while open.
class SyncLifecycle extends ConsumerStatefulWidget {
  const SyncLifecycle({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<SyncLifecycle> createState() => _SyncLifecycleState();
}

class _SyncLifecycleState extends ConsumerState<SyncLifecycle> with WidgetsBindingObserver {
  Timer? _timer;

  void _kick() => unawaited(ref.read(syncControllerProvider.notifier).syncNow());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 10), (_) => _kick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _kick();
  }

  @override
  void dispose() {
    _timer?.cancel();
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

