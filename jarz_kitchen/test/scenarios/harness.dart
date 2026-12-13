// Shared fixtures for the round-2 scenario tests (real seed, in-memory database, real prep/shop/freezer code).
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';

Future<String?> fileLoader(String f) async {
  final file = File('assets/seed/$f');
  return file.existsSync() ? file.readAsString() : null;
}

class World {
  late AppDatabase db;
  late Map<String, Dish> dishes;
  late Map<String, Component> compRows;
  late Map<String, MiseComponent> comps;
  late Map<String, Ingredient> ings;
  late List<Person> people;

  Future<void> init({DateTime? clock}) async {
    planClock = () => clock ?? DateTime(2026, 12, 12);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedIfEmpty(db, loader: fileLoader);
    dishes = {for (final d in await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get()) d.id: d};
    compRows = {for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: c};
    comps = {for (final c in compRows.values) c.id: MiseComponent.fromRow(c)};
    ings = {for (final i in await db.select(db.ingredients).get()) i.id: i};
    people = await db.select(db.people).get();
  }

  Future<void> close() async {
    planClock = today;
    await db.close();
  }

  Future<void> reset() async {
    await db.delete(db.planEntries).go();
    await db.delete(db.prepSessions).go();
    await db.delete(db.prepBatches).go();
    await db.delete(db.freezerBags).go();
    await db.delete(db.shoppingItems).go();
    await db.customStatement("DELETE FROM settings WHERE key LIKE 'prep.mise.%' OR key LIKE 'plan.house.%' OR key = 'prep.midweekDay'");
  }

  Future<void> entry(DateTime day, String slot, String dishId, {String status = 'planned'}) => db.into(db.planEntries).insert(
      PlanEntriesCompanion.insert(id: newId(), day: dateOnly(day), slot: slot, dishId: Value(dishId), status: Value(status)));

  /// An auto-plan week for [friday] (seed picks the dishes). Returns dinners by day index.
  Future<Map<int, String>> autoWeek(DateTime friday, int seed, {int? midweek, DateTime? today}) async {
    final draft = await draftWeek(db, friday, seed: seed, today: today ?? DateTime(2026, 12, 12));
    final out = <int, String>{};
    for (final c in draft) {
      if (c.dishId.value == null) continue;
      await db.into(db.planEntries).insert(c.copyWith(id: Value(newId())));
      if (c.slot.value == 'dinner') out[c.day.value.difference(friday).inDays] = c.dishId.value!;
    }
    if (midweek != null) await setSetting(db, midweekDaySettingKey, '$midweek');
    return out;
  }

  Future<Map<String, BuiltSession>> buildAll(DateTime friday, {DateTime? now}) async {
    final repo = PrepRepository(db);
    final out = <String, BuiltSession>{};
    for (final k in sessionKinds) {
      out[k] = await repo.buildAndSave(weekStart: friday, kind: k, reminders: false, now: now ?? friday.subtract(const Duration(days: 1)));
    }
    return out;
  }
}
