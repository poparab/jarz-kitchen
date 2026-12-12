import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/track/reminders.dart';
import 'package:jarz_kitchen/features/track/track_repository.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('weigh-in on the same day replaces, keeps waist, soft delete hides', () async {
    final day = DateTime(2026, 12, 4);
    await saveWeighIn(db, 'him', 140.2, waistCm: 130, day: day);
    await saveWeighIn(db, 'him', 139.8, day: day);
    var rows = await (db.select(db.weighIns)..where((t) => t.deleted.equals(false))).get();
    expect(rows.length, 1);
    expect(rows.single.kg, 139.8);
    expect(rows.single.waistCm, 130);
    expect(rows.single.source, 'manual');
    await deleteWeighIn(db, rows.single.id);
    rows = await (db.select(db.weighIns)..where((t) => t.deleted.equals(false))).get();
    expect(rows, isEmpty);
  });

  test('metrics merge fields into one row per day', () async {
    final day = DateTime(2026, 12, 4);
    await saveMetric(db, 'her', day, steps: 5000);
    await saveMetric(db, 'her', day, waterL: 1.5);
    await saveMetric(db, 'her', day, systolic: 120, diastolic: 80);
    final rows = await db.select(db.dailyMetrics).get();
    expect(rows.length, 1);
    expect(rows.single.steps, 5000);
    expect(rows.single.waterL, 1.5);
    expect(rows.single.systolic, 120);
  });

  test('W3-04: three quick water taps add up to 0.75 L, and a steps write keeps the water', () async {
    final day = DateTime(2026, 12, 4);
    await Future.wait([
      saveMetric(db, 'him', day, addWaterL: 0.25),
      saveMetric(db, 'him', day, addWaterL: 0.25),
      saveMetric(db, 'him', day, addWaterL: 0.25),
      saveMetric(db, 'him', day, steps: 4000, source: 'health_connect'),
    ]);
    final row = (await db.select(db.dailyMetrics).get()).single;
    expect(row.waterL, 0.75);
    expect(row.steps, 4000);
  });

  test('W3-17: a verdict tap without a note keeps the tweak note', () async {
    final day = DateTime(2026, 12, 7);
    await saveRating(db, 'dish-a1', 'him', 'tweak', day: day, note: 'less salt');
    await saveRating(db, 'dish-a1', 'him', 'keep', day: day);
    final r = (await db.select(db.ratings).get()).single;
    expect(r.verdict, 'keep');
    expect(r.note, 'less salt');
  });

  test('re-rating the same dish and day changes the verdict', () async {
    await saveRating(db, 'dish-a1', 'him', 'keep', day: DateTime(2026, 12, 7));
    await saveRating(db, 'dish-a1', 'him', 'tweak', day: DateTime(2026, 12, 7));
    await saveRating(db, 'dish-a1', 'her', 'keep', day: DateTime(2026, 12, 7));
    final rows = await db.select(db.ratings).get();
    expect(rows.length, 2);
    expect(rows.firstWhere((r) => r.person == 'him').verdict, 'tweak');
  });

  test('settings round trip and reminders defaults are stored as JSON', () async {
    expect(await readSetting(db, 'device.person'), isNull);
    await setDevicePerson(db, 'her');
    expect(await readSetting(db, 'device.person'), 'her');
    final c = await loadReminders(db);
    expect(c.weighIn.hour, 8);
    // applyReminders is a no-op off Android (tests run on the host), and must not throw.
    await applyReminders(db);
  });
}
