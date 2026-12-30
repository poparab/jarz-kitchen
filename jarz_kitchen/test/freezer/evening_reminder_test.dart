import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/evening_reminder.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/track/reminders.dart';
import 'package:jarz_kitchen/features/track/reminders_config.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2026, 12, 14, 9);
  final tonight = DateTime(2026, 12, 14);
  final tomorrow = DateTime(2026, 12, 15);

  test('one reminder per evening: thaw first, then pack, then soak', () {
    final r = planEveningReminders(
      thaw: {tonight: const [EveningThaw('Shish tawook', 'Add the lemon.', 'b1')]},
      pack: {tonight: ['Pack the egg box'], tomorrow: ['Pack the yogurt jar']},
      soak: {tonight: ['fava beans']},
      now: now,
    );
    expect(r.map((x) => x.id), [thawReminderFirstId, thawReminderFirstId + 1]);
    expect(r.first.at, DateTime(2026, 12, 14, 21));
    expect(r.first.title, 'Tonight in 2 minutes');
    expect(r.first.body, 'Thaw: Shish tawook. Add the lemon.\nPack the egg box\nSoak: fava beans');
    expect(r.first.payload, 'freezer:b1');
    expect(r.last.payload, '/');
    expect(planEveningReminders(pack: {tonight: ['x']}, now: DateTime(2026, 12, 14, 22)), isEmpty);
    expect(planEveningReminders(pack: {tonight: ['x']}, now: now, arabic: true).single.title, 'الليلة في دقيقتين');
  });

  Future<AppDatabase> seeded() async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'd', name: 'Burrito', mealType: 'breakfast',
        serviceJson: const Value('{"nightBefore":[{"text":"Move 2 burritos from the freezer"},{"text":"Peel 2 boiled eggs"},{"text":"Pack the salad box","textAr":"جهّز علبة السلطة"}]}')));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e', day: tomorrow, slot: 'breakfast', dishId: const Value('d')));
    return db;
  }

  test('breakfast lines use the Today card filters', () async {
    final db = await seeded();
    expect((await breakfastStepsByNight(db, now: now))[tonight], ['Pack the salad box']);
    expect((await buildEveningReminders(db, now: now)).single.body, 'Pack the salad box');
    await setSetting(db, 'app.language', 'ar');
    expect((await buildEveningReminders(db, now: now)).single.body, 'جهّز علبة السلطة');
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'b', label: 'Burrito', packedOn: tonight, dishId: const Value('d')));
    await db.into(db.prepSessions).insert(PrepSessionsCompanion.insert(
        id: 's', day: tonight, kind: 'friday',
        timelineJson: const Value('[{"key":"k","title":"Boil the eggs"}]'), doneJson: const Value('{"k":true}')));
    expect((await breakfastStepsByNight(db, now: now))[tonight], hasLength(3));
    await (db.update(db.planEntries)).write(const PlanEntriesCompanion(status: Value('skipped')));
    expect(await breakfastStepsByNight(db, now: now), isEmpty);
    await db.close();
  });

  test('no rate reminder unless tonight\'s dinner was cooked and not rated', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const slot = ReminderSlot(hour: 21);
    await setSetting(db, 'device.person', 'him');
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e', day: tonight, slot: 'dinner', dishId: const Value('d')));
    expect(await planRateReminder(db, slot, now: now), isNull);
    await db.update(db.planEntries).write(const PlanEntriesCompanion(status: Value('cooked')));
    final r = await planRateReminder(db, slot, now: now);
    expect(r?.at, DateTime(2026, 12, 14, 21));
    expect(await planRateReminder(db, slot, now: DateTime(2026, 12, 14, 22)), isNull);
    expect(await planRateReminder(db, slot, now: DateTime(2026, 12, 15, 9)), isNull);
    await db.into(db.ratings).insert(RatingsCompanion.insert(id: 'r', dishId: 'd', person: 'him', day: tonight, verdict: 'keep'));
    expect(await planRateReminder(db, slot, now: now), isNull);
    await db.close();
  });
}
