import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/sync/remote_store.dart';
import 'package:jarz_kitchen/core/sync/row_mapping.dart';
import 'package:jarz_kitchen/core/sync/settings_repo.dart';
import 'package:jarz_kitchen/core/sync/sync_service.dart';

class FakeRemote implements RemoteStore {
  final Map<String, Map<String, Map<String, dynamic>>> data = {};
  int upserts = 0;

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {
    upserts++;
    for (final r in rows) {
      (data[table] ??= {})[r['id'] as String] = Map<String, dynamic>.from(r);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetch(String table, {DateTime? since, required int offset, required int limit}) async {
    final all = (data[table] ?? {}).values.where((r) {
      if (since == null) return true;
      return !DateTime.parse(r['updated_at'] as String).isBefore(since);
    }).toList()
      ..sort((a, b) {
        final c = (a['updated_at'] as String).compareTo(b['updated_at'] as String);
        return c != 0 ? c : (a['id'] as String).compareTo(b['id'] as String);
      });
    return all.skip(offset).take(limit).toList();
  }
}

AppDatabase memDb() => AppDatabase.forTesting(NativeDatabase.memory());

Future<void> addWeigh(AppDatabase db, String id, double kg, DateTime at) => db.into(db.weighIns).insert(
    WeighInsCompanion.insert(id: id, person: 'him', day: DateTime(2026, 12, 1), kg: kg, updatedAt: Value(at)));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  test('row mapping uses snake_case, ISO UTC dates and household id', () async {
    final db = memDb();
    await addWeigh(db, 'w1', 140.5, DateTime.utc(2026, 12, 1, 8));
    final rows = await allRowsAsRemote(db, 'weigh_ins', householdId: 'hh');
    expect(rows.single['household_id'], 'hh');
    expect(rows.single['kg'], 140.5);
    expect(rows.single['updated_at'], '2026-12-01T08:00:00.000Z');
    expect(rows.single['deleted'], false);
    expect(rows.single.containsKey('waist_cm'), isTrue);
    await db.close();
  });

  test('last write wins on pull', () async {
    final db = memDb();
    await addWeigh(db, 'w1', 140, DateTime.utc(2026, 12, 2));
    // older remote does not overwrite
    var n = await applyRemoteRows(db, 'weigh_ins', [
      {'id': 'w1', 'person': 'him', 'day': '2026-12-01T00:00:00Z', 'kg': 150.0, 'updated_at': '2026-12-01T00:00:00Z', 'deleted': false, 'household_id': 'x'}
    ]);
    expect(n, 0);
    expect((await db.select(db.weighIns).getSingle()).kg, 140);
    // newer remote wins, and soft-deleted flag comes through
    n = await applyRemoteRows(db, 'weigh_ins', [
      {'id': 'w1', 'person': 'him', 'day': '2026-12-01T00:00:00Z', 'kg': 139.0, 'updated_at': '2026-12-03T00:00:00Z', 'deleted': true}
    ]);
    expect(n, 1);
    final row = await db.select(db.weighIns).getSingle();
    expect(row.kg, 139);
    expect(row.deleted, isTrue);
    await db.close();
  });

  test('sync pushes local rows, pulls remote rows, and is incremental', () async {
    final db = memDb();
    final remote = FakeRemote();
    await addWeigh(db, 'local1', 141, DateTime.utc(2026, 12, 1));
    remote.data['weigh_ins'] = {
      'remote1': {
        'id': 'remote1', 'household_id': 'hh', 'person': 'her', 'day': '2026-12-02T00:00:00Z',
        'kg': 70.0, 'source': 'manual', 'deleted': false, 'updated_at': '2026-12-02T10:00:00Z',
      }
    };
    final svc = SyncService(db: db, remote: remote, householdId: 'hh');
    final r1 = await svc.syncAll();
    expect(r1.ok, isTrue);
    expect(remote.data['weigh_ins']!.containsKey('local1'), isTrue);
    expect(remote.data['weigh_ins']!['local1']!['household_id'], 'hh');
    expect((await db.select(db.weighIns).get()).map((w) => w.id), containsAll(['local1', 'remote1']));
    // the row we just pulled is not pushed back
    expect(r1.pushed, 1);

    // nothing new: only boundary rows (same-second) may be re-sent
    final r2 = await svc.syncAll();
    expect(r2.ok, isTrue);
    expect(r2.pulled, 0);

    // new local edit gets pushed
    await addWeigh(db, 'local2', 140, DateTime.utc(2026, 12, 5));
    await svc.syncAll();
    expect(remote.data['weigh_ins']!.containsKey('local2'), isTrue);
    expect(await SettingsRepo(db).get(SyncService.lastSyncKey), isNotNull);
    await db.close();
  });

  test('newer remote beats stale local edit; newer local beats stale remote', () async {
    final db = memDb();
    final remote = FakeRemote();
    await addWeigh(db, 'a', 100, DateTime.utc(2026, 12, 1));
    await addWeigh(db, 'b', 100, DateTime.utc(2026, 12, 9));
    Map<String, dynamic> rem(String id, double kg, String at) => {
          'id': id, 'household_id': 'hh', 'person': 'him', 'day': '2026-12-01T00:00:00Z',
          'kg': kg, 'source': 'manual', 'deleted': false, 'updated_at': at,
        };
    remote.data['weigh_ins'] = {'a': rem('a', 90, '2026-12-05T00:00:00Z'), 'b': rem('b', 90, '2026-12-05T00:00:00Z')};
    await SyncService(db: db, remote: remote, householdId: 'hh').syncAll();
    final rows = {for (final w in await db.select(db.weighIns).get()) w.id: w.kg};
    expect(rows['a'], 90); // remote newer
    expect(rows['b'], 100); // local newer
    expect(remote.data['weigh_ins']!['b']!['kg'], 100);
    await db.close();
  });

  test('pull pages through more than one page', () async {
    final db = memDb();
    final remote = FakeRemote();
    remote.data['weigh_ins'] = {
      for (var i = 0; i < 7; i++)
        'r$i': {
          'id': 'r$i', 'household_id': 'hh', 'person': 'him', 'day': '2026-12-01T00:00:00Z', 'kg': 100.0 + i,
          'source': 'manual', 'deleted': false, 'updated_at': '2026-12-0${i + 1}T00:00:00Z',
        }
    };
    final r = await SyncService(db: db, remote: remote, householdId: 'hh', pageSize: 3).syncAll();
    expect(r.pulled, 7);
    expect((await db.select(db.weighIns).get()).length, 7);
    await db.close();
  });

  test('a failing table is reported, not thrown', () async {
    final db = memDb();
    final remote = _Boom();
    final r = await SyncService(db: db, remote: remote, householdId: 'hh').syncAll();
    expect(r.ok, isFalse);
    expect(r.errors.length, AppDatabase.syncedTables.length);
    await db.close();
  });
}

class _Boom implements RemoteStore {
  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async => throw Exception('offline');
  @override
  Future<List<Map<String, dynamic>>> fetch(String table, {DateTime? since, required int offset, required int limit}) async =>
      throw Exception('offline');
}
