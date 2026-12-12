import 'dart:convert';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/today/service_on_today.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import 'today_screens_test.dart' show pump, unmount;

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final service = jsonEncode({
    'activeMin': 15,
    'pull': [
      {'text': 'Chicken tray', 'textAr': 'صينية الفراخ'},
      {'text': 'Toum jar'},
    ],
    'fire': [
      {'atMin': 0, 'text': 'Preheat the grill', 'tempC': 220},
      {'atMin': 5, 'text': 'Grill the chicken', 'minutes': 12},
    ],
    'finish': [
      {'text': 'Squeeze lemon over it'},
    ],
    'herNote': 'Rest 3 minutes before slicing',
  });

  Future<void> seedDinner(AppDatabase db, {String? svc, String safety = '{"herTargetTempC":74}'}) async {
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'dish-d1', name: 'Grilled chicken', mealType: 'dinner', safetyJson: Value(safety), serviceJson: Value(svc)));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: today(), slot: 'dinner', dishId: const Value('dish-d1')));
  }

  testWidgets('dinner card shows her plate, ticks persist, finish and collapsed steps', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedDinner(db, svc: service);
    await pump(t, db, const TodayScreen());
    expect(find.textContaining('Rest 3 minutes before slicing'), findsOneWidget);
    expect(find.textContaining('74 °C'), findsOneWidget);
    expect(find.text('From the fridge'), findsOneWidget);
    expect(find.text('Chicken tray'), findsOneWidget);
    expect(find.text('Squeeze lemon over it'), findsOneWidget);
    expect(find.text('Steps (2)'), findsOneWidget);
    expect(find.text('Preheat the grill'), findsNothing);
    expect(find.text('Cook'), findsOneWidget);

    final box = find.widgetWithText(CheckboxListTile, 'Chicken tray');
    await t.ensureVisible(box);
    await t.pump();
    await t.tap(box);
    await t.pump(const Duration(milliseconds: 300));
    final row = await (db.select(db.settings)..where((s) => s.key.equals(pullTicksKey(today(), 'dish-d1')))).getSingle();
    expect(jsonDecode(row.value), [0]);
    expect(t.widget<CheckboxListTile>(box).value, isTrue);

    await t.ensureVisible(find.text('Steps (2)'));
    await t.tap(find.text('Steps (2)'));
    await t.pumpAndSettle();
    expect(find.text('Preheat the grill'), findsOneWidget);
    await unmount(t);
    await db.close();
  });

  testWidgets('dish without a service card shows only the her-plate line', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedDinner(db);
    await pump(t, db, const TodayScreen());
    expect(find.textContaining('74 °C'), findsOneWidget);
    expect(find.text('From the fridge'), findsNothing);
    expect(find.text('Finish'), findsNothing);
    expect(find.textContaining('Steps ('), findsNothing);
    await unmount(t);
    await db.close();
  });

  testWidgets('dish with no temperature and no card shows no her-plate card', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedDinner(db, safety: '{}');
    await pump(t, db, const TodayScreen());
    expect(find.textContaining('Reem\'s plate'), findsNothing);
    await unmount(t);
    await db.close();
  });

  testWidgets('breakfast row shows appliance and minutes and opens the sheet', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(
          id: 'dish-b1',
          name: 'Egg muffins',
          mealType: 'breakfast',
          tagsJson: const Value('["him_only"]'),
          serviceJson: Value(jsonEncode({
            'mode': 'set_and_forget',
            'appliance': 'air_fryer',
            'waitMin': 9,
            'activeMin': 2,
            'fire': [
              {'atMin': 0, 'text': 'Air fry the muffins', 'tempC': 180, 'minutes': 9}
            ],
            'finish': [
              {'text': 'Add hot sauce'}
            ],
            'himPlate': {'portions': 1, 'extra': '+ 2 boiled eggs, double salad'},
          })),
        ));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'pb', day: today(), slot: 'breakfast', dishId: const Value('dish-b1')));
    await pump(t, db, const TodayScreen());
    expect(find.text('Air fryer · 9 min'), findsOneWidget);
    final row = find.descendant(of: find.byType(BreakfastRow), matching: find.text('Egg muffins'));
    await t.dragUntilVisible(row, find.byType(Scrollable).first, const Offset(0, -300));
    await t.pump();
    await t.tap(row);
    await t.pumpAndSettle();
    expect(find.text('Air fry the muffins'), findsOneWidget);
    expect(find.text('Add hot sauce'), findsOneWidget);
    expect(find.text('Him only'), findsOneWidget);
    expect(find.text('+ 2 boiled eggs, double salad'), findsOneWidget);
    expect(find.text('Open recipe'), findsOneWidget);
    await unmount(t);
    await db.close();
  });
}
