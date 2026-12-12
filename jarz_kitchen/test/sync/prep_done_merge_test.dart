import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/sync/done_merge.dart';
import 'package:jarz_kitchen/core/sync/remote_store.dart';
import 'package:jarz_kitchen/core/sync/row_mapping.dart';
import 'package:jarz_kitchen/core/sync/sync_service.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';

class _Remote implements RemoteStore {
  final Map<String, Map<String, dynamic>> rows = {};
  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> r) async {
    if (table != 'prep_sessions') return;
    for (final x in r) {
      rows[x['id'] as String] = Map<String, dynamic>.from(x);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetch(String table, {DateTime? since, required int offset, required int limit}) async {
    if (table != 'prep_sessions') return [];
    final all = rows.values.where((r) => since == null || !DateTime.parse(r['updated_at'] as String).isBefore(since)).toList();
    return all.skip(offset).take(limit).toList();
  }
}

String enc(Map<String, (bool, String)> m) =>
    encodeDoneEntries({for (final e in m.entries) e.key: DoneEntry(e.value.$1, DateTime.parse(e.value.$2))});

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('mergeDoneEntries', () {
    DoneEntry e(bool v, String at) => DoneEntry(v, DateTime.parse(at));
    test('later entry wins in both orders; tick vs untick', () {
      final a = {'t1': e(true, '2026-12-11T17:00:00Z'), 't2': e(true, '2026-12-11T17:10:00Z')};
      final b = {'t1': e(false, '2026-12-11T17:05:00Z'), 't3': e(true, '2026-12-11T17:06:00Z')};
      final ab = mergeDoneEntries(a, b);
      final ba = mergeDoneEntries(b, a);
      expect(sameDoneEntries(ab, ba), isTrue);
      expect(ab['t1']!.v, isFalse); // untick at 17:05 beats tick at 17:00
      expect(ab['t2']!.v, isTrue);
      expect(ab['t3']!.v, isTrue);
    });

    test('old {"key": true} format reads as epoch and loses to any timestamped entry', () {
      final old = parseDoneEntries('{"t1":true,"t2":true}');
      expect(old['t1']!.at.millisecondsSinceEpoch, 0);
      final merged = mergeDoneEntries(old, {'t1': DoneEntry(false, DateTime.utc(2026, 12, 11, 18))});
      expect(merged['t1']!.v, isFalse);
      expect(merged['t2']!.v, isTrue);
      expect(doneFlags('{"t1":true,"t2":false}'), {'t1': true, 't2': false});
    });

    test('tie prefers the tick', () {
      final at = DateTime.utc(2026, 12, 11, 18);
      expect(mergeDoneEntries({'k': DoneEntry(false, at)}, {'k': DoneEntry(true, at)})['k']!.v, isTrue);
      expect(mergeDoneEntries({'k': DoneEntry(true, at)}, {'k': DoneEntry(false, at)})['k']!.v, isTrue);
    });
  });

  group('applyRemoteRows on prep_sessions', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> local(String done, DateTime at, {String kind = 'friday'}) => db.into(db.prepSessions).insert(
        PrepSessionsCompanion.insert(id: 's1', day: DateTime(2026, 12, 11), kind: kind, doneJson: Value(done), updatedAt: Value(at)));

    Map<String, dynamic> remote(String done, String at, {String kind = 'friday'}) =>
        {'id': 's1', 'day': '2026-12-11T00:00:00Z', 'kind': kind, 'done_json': done, 'updated_at': at, 'deleted': false};

    Future<PrepSession> row() => db.select(db.prepSessions).getSingle();

    test('remote newer: ticks from both sides are kept and the row is bumped for push', () async {
      await local(enc({'a': (true, '2026-12-11T17:30:00Z')}), DateTime.utc(2026, 12, 11, 17, 30));
      await applyRemoteRows(db, 'prep_sessions', [
        remote(enc({'b': (true, '2026-12-11T17:40:00Z')}), '2026-12-11T17:40:00Z', kind: 'saturday'),
      ]);
      final r = await row();
      expect(r.kind, 'saturday'); // other columns: normal last write wins
      expect(doneFlags(r.doneJson), {'a': true, 'b': true});
      expect(r.updatedAt.isAfter(DateTime.utc(2026, 12, 11, 17, 40)), isTrue);
    });

    test('remote older: local row stays, remote ticks are folded in and pushed', () async {
      await local(enc({'a': (true, '2026-12-11T17:50:00Z')}), DateTime.utc(2026, 12, 11, 17, 50));
      await applyRemoteRows(db, 'prep_sessions', [
        remote(enc({'b': (true, '2026-12-11T17:40:00Z'), 'a': (false, '2026-12-11T17:20:00Z')}), '2026-12-11T17:40:00Z', kind: 'saturday'),
      ]);
      final r = await row();
      expect(r.kind, 'friday');
      expect(doneFlags(r.doneJson), {'a': true, 'b': true}); // later local tick beats earlier remote untick
      expect(r.updatedAt.isAfter(DateTime.utc(2026, 12, 11, 17, 50)), isTrue);
    });

    test('nothing new in the merge: no bump, no ping-pong', () async {
      final done = enc({'a': (true, '2026-12-11T17:30:00Z')});
      await local(done, DateTime.utc(2026, 12, 11, 17, 30));
      await applyRemoteRows(db, 'prep_sessions', [remote(done, '2026-12-11T17:40:00Z')]);
      expect((await row()).updatedAt.toUtc(), DateTime.utc(2026, 12, 11, 17, 40)); // plain remote row
      // same ticks again, remote older: untouched
      await applyRemoteRows(db, 'prep_sessions', [remote(done, '2026-12-11T17:35:00Z')]);
      expect((await row()).updatedAt.toUtc(), DateTime.utc(2026, 12, 11, 17, 40));
    });

    test('old format on one side', () async {
      await local('{"a":true}', DateTime.utc(2026, 12, 11, 17, 30));
      await applyRemoteRows(db, 'prep_sessions', [remote(enc({'a': (false, '2026-12-11T17:45:00Z')}), '2026-12-11T17:45:00Z')]);
      expect(doneFlags((await row()).doneJson), {'a': false});
    });
  });

  test('sync round trip: two devices tick offline, both end with both ticks', () async {
    final remote = _Remote();
    final a = AppDatabase.forTesting(NativeDatabase.memory());
    final b = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(a.close);
    addTearDown(b.close);
    SyncService svc(AppDatabase d) => SyncService(db: d, remote: remote, householdId: 'hh');

    // Device A creates the session and both sync it.
    await a.into(a.prepSessions).insert(PrepSessionsCompanion.insert(
        id: 's1', day: DateTime(2026, 12, 11), kind: 'friday', updatedAt: Value(DateTime.now().subtract(const Duration(hours: 1)))));
    await svc(a).syncAll();
    await svc(b).syncAll();
    expect(await b.select(b.prepSessions).get(), hasLength(1));

    // Both tick different tasks while offline, B a moment later than A.
    final sa = await a.select(a.prepSessions).getSingle();
    final sb = await b.select(b.prepSessions).getSingle();
    await PrepRepository(a).setDone(sa, 'dish:one', true);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await PrepRepository(b).setDone(sb, 'dish:two', true);

    // A syncs first (pushes), then B (pulls the older row, merges, pushes), then A again.
    await svc(a).syncAll();
    await svc(b).syncAll();
    await svc(a).syncAll();
    await svc(b).syncAll();

    final want = {'dish:one': true, 'dish:two': true};
    expect(doneFlags((await a.select(a.prepSessions).getSingle()).doneJson), want);
    expect(doneFlags((await b.select(b.prepSessions).getSingle()).doneJson), want);
    expect(doneFlags(remote.rows['s1']!['done_json'] as String), want);

    // Converged: another round pushes nothing.
    final r = await svc(a).syncAll();
    expect(r.pushed, 0);
    final r2 = await svc(b).syncAll();
    expect(r2.pushed, 0);
  });

  test('a rebuild drops older ticks from the other device', () {
    final t1 = DateTime.utc(2026, 12, 11, 17);
    final t2 = DateTime.utc(2026, 12, 11, 18);
    final stale = {'task-a': DoneEntry(true, t1)}; // device B, before the rebuild
    final rebuilt = parseDoneEntries(freshDoneJson(t2)); // device A rebuilt the session
    final merged = mergeDoneEntries(rebuilt, stale);
    expect(merged.containsKey('task-a'), isFalse);
    expect(mergeDoneEntries(stale, rebuilt).containsKey('task-a'), isFalse);
    // a tick made after the rebuild survives, and the marker never shows as a task
    final fresh = mergeDoneEntries(rebuilt, {'task-b': DoneEntry(true, t2.add(const Duration(minutes: 5)))});
    expect(doneFlags(encodeDoneEntries(fresh)), {'task-b': true});
  });
}
