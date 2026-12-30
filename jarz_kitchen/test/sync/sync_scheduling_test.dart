import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/sync/backend.dart';
import 'package:jarz_kitchen/core/sync/settings_repo.dart';
import 'package:jarz_kitchen/core/sync/sync_providers.dart';
import 'package:jarz_kitchen/core/sync/sync_service.dart';
import 'package:jarz_kitchen/core/sync/sync_warning_card.dart';

import 'sync_test.dart' show FakeRemote;

class FakeBackend extends BackendController {
  FakeBackend(this.initial, {this.onRefresh});
  final BackendState initial;
  final BackendState Function(int n)? onRefresh;
  int refreshes = 0;

  @override
  BackendState build() => initial;

  @override
  Future<void> refresh() async {
    refreshes++;
    final next = onRefresh?.call(refreshes);
    if (next != null) state = next;
  }
}

const _ready = BackendState(status: BackendStatus.ready, checking: false, householdId: 'hh');
const _offline = BackendState(status: BackendStatus.error, checking: false, message: 'SocketException');
const _noHousehold = BackendState(status: BackendStatus.error, checking: false, permanent: true);

AppDatabase memDb() => AppDatabase.forTesting(NativeDatabase.memory());

Future<void> addWeigh(AppDatabase db, String id, {DateTime? at}) => db.into(db.weighIns).insert(WeighInsCompanion.insert(
    id: id, person: 'him', day: DateTime(2026, 12, 1), kg: 140, updatedAt: Value(at ?? DateTime(2026, 12, 1))));

Future<void> settle(Duration d) => Future<void>.delayed(d);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('sync after local changes', () {
    late AppDatabase db;
    late FakeRemote remote;
    late ProviderContainer c;
    var runs = 0;
    Completer<void>? gate;

    setUp(() {
      db = memDb();
      remote = FakeRemote();
      runs = 0;
      gate = null;
      c = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        syncDebounceProvider.overrideWithValue(const Duration(milliseconds: 40)),
        syncRunnerProvider.overrideWithValue(() => () async {
              runs++;
              final r = await SyncService(db: db, remote: remote, householdId: 'hh').syncAll();
              await gate?.future;
              return r;
            }),
      ]);
      c.read(syncControllerProvider);
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    test('a burst of changes gives one sync, and remote writes do not loop', () async {
      remote.data['weigh_ins'] = {
        'r1': {'id': 'r1', 'household_id': 'hh', 'person': 'her', 'day': '2026-12-02T00:00:00Z', 'kg': 70.0, 'source': 'manual', 'deleted': false, 'updated_at': '2026-12-02T10:00:00Z'}
      };
      await addWeigh(db, 'a');
      await addWeigh(db, 'b');
      await settle(const Duration(milliseconds: 500));
      // one debounced run, plus one for the pulled row's own write; then quiet
      expect(runs, lessThanOrEqualTo(2));
      final after = runs;
      await settle(const Duration(milliseconds: 300));
      expect(runs, after);
      expect(remote.data['weigh_ins']!.keys, containsAll(['a', 'b', 'r1']));
    });

    test('a change during a sync triggers exactly one more, never two at once', () async {
      gate = Completer<void>();
      final first = c.read(syncControllerProvider.notifier).syncNow();
      final again = c.read(syncControllerProvider.notifier).syncNow();
      expect(identical(first, again), isTrue);
      await settle(const Duration(milliseconds: 50));
      await addWeigh(db, 'late', at: DateTime.now());
      await addWeigh(db, 'later', at: DateTime.now());
      expect(runs, 1);
      gate!.complete();
      await first;
      await settle(const Duration(milliseconds: 500));
      expect(runs, 2);
      expect(remote.data['weigh_ins']!.keys, containsAll(['late', 'later']));
    });

    test('pending changes are seen until pushed; a row older than the pull mark still arrives', () async {
      expect(await hasLocalPending(db), isFalse);
      await addWeigh(db, 'a');
      expect(await hasLocalPending(db), isTrue);
      final svc = SyncService(db: db, remote: remote, householdId: 'hh');
      await svc.syncAll();
      expect(await hasLocalPending(db), isFalse);
      // the other phone edited offline before this phone's mark and uploaded afterwards
      remote.data['weigh_ins']!['old'] = {'id': 'old', 'household_id': 'hh', 'person': 'her', 'day': '2026-11-30T00:00:00Z', 'kg': 70.0, 'source': 'manual', 'deleted': false, 'updated_at': '2026-11-30T10:00:00Z'};
      await svc.syncAll();
      expect((await db.select(db.weighIns).get()).map((w) => w.id), contains('old'));
    });
  });

  test('cached household is used only for the same account', () async {
    final db = memDb();
    final s = SettingsRepo(db);
    await s.set('supabase.householdId', 'hh');
    await s.set(householdUserKey, 'user-1');
    expect((await cachedHousehold(s, 'user-1'))?.householdId, 'hh');
    expect(await cachedHousehold(s, 'user-2'), isNull);
    await db.close();
  });

  Future<FakeBackend> pumpLifecycle(WidgetTester tester, BackendState initial, {BackendState Function(int)? onRefresh}) async {
    final db = memDb();
    final backend = FakeBackend(initial, onRefresh: onRefresh);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dbProvider.overrideWithValue(db),
        backendControllerProvider.overrideWith(() => backend),
        syncRunnerProvider.overrideWithValue(() => null),
      ],
      child: const SyncLifecycle(child: SizedBox()),
    ));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
    return backend;
  }

  testWidgets('an offline start is retried with backoff and stops when ready', (tester) async {
    final b = await pumpLifecycle(tester, _offline, onRefresh: (n) => n < 3 ? _offline : _ready);
    await tester.pump(const Duration(seconds: 14));
    expect(b.refreshes, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(b.refreshes, 1);
    await tester.pump(const Duration(seconds: 61));
    expect(b.refreshes, 2);
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    expect(b.refreshes, 3);
    await tester.pump(const Duration(minutes: 30));
    expect(b.refreshes, 3);
  });

  testWidgets('a permanent error is never retried', (tester) async {
    final b = await pumpLifecycle(tester, _noHousehold);
    await tester.pump(const Duration(minutes: 25));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(minutes: 5));
    expect(b.refreshes, 0);
  });

  test('warning card rules', () {
    final now = DateTime(2026, 12, 30, 12);
    final fresh = SyncState(lastAt: now.subtract(const Duration(hours: 1)));
    final stale = SyncState(lastAt: now.subtract(const Duration(hours: 25)));
    bool show(BackendStatus s, SyncState sync, bool pending) => showSyncWarning(status: s, sync: sync, pending: pending, now: now);
    expect(show(BackendStatus.ready, fresh, true), isFalse);
    expect(show(BackendStatus.ready, stale, false), isFalse);
    expect(show(BackendStatus.ready, stale, true), isTrue);
    expect(show(BackendStatus.ready, const SyncState(error: 'x'), false), isTrue);
    expect(show(BackendStatus.error, fresh, false), isTrue);
    expect(show(BackendStatus.signedOut, stale, true), isFalse);
    expect(show(BackendStatus.notConfigured, stale, true), isFalse);
  });

  testWidgets('warning card: hidden when fine, button retries and shows progress', (tester) async {
    final db = memDb();
    final done = Completer<void>();
    final backend = FakeBackend(_offline, onRefresh: (n) => _ready);
    var runs = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dbProvider.overrideWithValue(db),
        backendControllerProvider.overrideWith(() => backend),
        syncRunnerProvider.overrideWithValue(() => () async {
              runs++;
              await done.future;
              return SyncReport();
            }),
      ],
      child: const MaterialApp(home: Scaffold(body: SyncWarningCard())),
    ));
    await tester.pump();
    expect(find.textContaining('Not saved to the server yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sync-warning-now')));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(backend.refreshes, 1);
    expect(runs, 1);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Not saved to the server yet'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await db.close();
  });
}
