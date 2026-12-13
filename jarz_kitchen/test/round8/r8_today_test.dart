// Round 8 on the Today screen: R8-U1 (rating marks it cooked), R8-U5 (Tomorrow's bag respects use-by) and the R8-U6 lines.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  AppDatabase newDb() => AppDatabase.forTesting(NativeDatabase.memory());

  Future<void> dish(AppDatabase db, String id, String name) => db.into(db.dishes).insert(DishesCompanion.insert(
      id: id, name: name, mealType: 'dinner', prepTasksJson: const Value('[]'), freezerJson: Value(jsonEncode({})), proteinType: const Value('chicken')));

  Future<void> plan(AppDatabase db, String id, DateTime day, String dishId, {String status = 'planned'}) =>
      db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: id, day: day, slot: 'dinner', dishId: Value(dishId), status: Value(status)));

  testWidgets('R8-U1: Keep on "Rate tonight\'s dinner" marks the dinner cooked and uses its bag', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await plan(db, 'p1', DateTime(2026, 12, 18), 'a');
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'b1', label: 'x', packedOn: DateTime(2026, 12, 17), dishId: const Value('a'), cookDay: Value(DateTime(2026, 12, 18))));
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 18, 20, 40));
    expect(find.text('Rate tonight\'s dinner'), findsOneWidget);
    await t.tap(find.text('Keep'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect((await db.select(db.planEntries).get()).single.status, 'cooked', reason: 'before the fix it stayed planned');
    expect((await db.select(db.freezerBags).get()).single.status, 'used');
    await unmountAll(t);
    await db.close();
  });

  testWidgets('R8-U1: last night rated but never marked still asks "Did you cook it?" first', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await plan(db, 'p0', DateTime(2026, 12, 13), 'a');
    await db.into(db.ratings).insert(RatingsCompanion.insert(id: 'rt-a-him', dishId: 'a', person: 'him', day: DateTime(2026, 12, 13), verdict: 'keep'));
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 9));
    expect(find.text('Did you cook it?'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('R8-U5: Monday evening, the bag for Tuesday expires Monday: the red conflict line, never "Cook it tomorrow"', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Pollo');
    await plan(db, 'p2', DateTime(2026, 12, 22), 'a');
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'b1',
        label: 'Pollo',
        packedOn: DateTime(2026, 12, 19),
        dishId: const Value('a'),
        cookDay: Value(DateTime(2026, 12, 22)),
        useBy: Value(DateTime(2026, 12, 21)),
        location: const Value('fridge'),
        status: const Value('thawing')));
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 21, 17, 30));
    expect(find.textContaining('Use by Mon · dinner Tue: cook earlier or discard'), findsOneWidget);
    expect(find.textContaining('Cook it tomorrow'), findsNothing);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('R8-U6: Thursday with next week not planned still says tomorrow is shopping day', (t) async {
    final db = newDb();
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 24, 12));
    expect(find.text('Tomorrow is shopping day'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });
}
