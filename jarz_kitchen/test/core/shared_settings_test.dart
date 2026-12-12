import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';

void main() {
  test('isSharedSettingKey: household keys shared, per-device keys never', () {
    for (final k in [
      'plan.house.2026-12-11',
      'plan.confirmed.2026-12-11',
      'prep.mise.abc',
      'prep.midweekDay',
      'kitchen.appliances',
      'breakfast.newPerWeek',
      'her.eggs',
      'train.schedule',
      'sprint.list',
    ]) {
      expect(isSharedSettingKey(k), isTrue, reason: k);
    }
    for (final k in [
      'device.person',
      'reminders',
      'notifications.asked',
      'sync.lastAt',
      'sync.sharedSettingsBackfilled',
      'supabase.url',
      'security.biometric',
      'app.language',
      'seed.hash.v2.dishes.json',
      'train.equipment',
      'train.swaps',
      'train.safetyAck',
    ]) {
      expect(isSharedSettingKey(k), isFalse, reason: k);
    }
  });

  group('mirror in coach_notes', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<List<CoachNote>> rows() => (db.select(db.coachNotes)..where((t) => t.kind.equals(sharedSettingKind))).get();

    test('shared writes create a stamped row, local keys do not', () async {
      final before = DateTime.now().subtract(const Duration(seconds: 1));
      await setSetting(db, 'prep.midweekDay', '3');
      await setSetting(db, 'device.person', 'him');
      final r = await rows();
      expect(r.single.id, 'setting:prep.midweekDay');
      expect(r.single.title, 'prep.midweekDay');
      expect(r.single.body, '3');
      expect(r.single.deleted, isFalse);
      expect(r.single.updatedAt.isAfter(before), isTrue);
      await setSetting(db, 'prep.midweekDay', '5');
      expect((await rows()).single.body, '5');
      await removeSetting(db, 'prep.midweekDay');
      expect((await rows()).single.deleted, isTrue);
      expect(await getSetting(db, 'prep.midweekDay'), isNull);
    });

    test('applySharedSettings writes locally without re-mirroring and honours deletes', () async {
      Future<void> row(String key, String body, {bool deleted = false}) =>
          db.into(db.coachNotes).insertOnConflictUpdate(CoachNotesCompanion.insert(
                id: 'setting:$key',
                weekStart: DateTime(2000),
                kind: sharedSettingKind,
                title: key,
                body: body,
                updatedAt: Value(DateTime(2026, 1, 1)),
                deleted: Value(deleted),
              ));
      await row('kitchen.appliances', '["microwave"]');
      await row('device.person', 'her'); // never applied
      await setSetting(db, 'her.eggs', 'allow');
      await row('her.eggs', '', deleted: true);
      expect(await applySharedSettings(db), 2);
      expect(await getSetting(db, 'kitchen.appliances'), '["microwave"]');
      expect(await getSetting(db, 'device.person'), isNull);
      expect(await getSetting(db, 'her.eggs'), isNull);
      // raw apply left the row's stamp untouched
      final r = await (db.select(db.coachNotes)..where((t) => t.id.equals('setting:kitchen.appliances'))).getSingle();
      expect(r.updatedAt, DateTime(2026, 1, 1));
      expect(await applySharedSettings(db), 0);
    });

    test('backfill creates missing rows once, only for shared keys', () async {
      await db.into(db.settings).insert(SettingsCompanion.insert(key: 'breakfast.newPerWeek', value: '2'));
      await db.into(db.settings).insert(SettingsCompanion.insert(key: 'reminders', value: '{}'));
      await backfillSharedSettings(db);
      expect((await rows()).map((r) => r.title), ['breakfast.newPerWeek']);
      await removeSetting(db, 'breakfast.newPerWeek');
      await backfillSharedSettings(db); // flag set: no resurrection
      expect((await rows()).single.deleted, isTrue);
    });
  });
}
