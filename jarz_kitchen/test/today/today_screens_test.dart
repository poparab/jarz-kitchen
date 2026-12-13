import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';
import 'package:jarz_kitchen/features/track/track_screen.dart';

Future<void> pump(WidgetTester t, AppDatabase db, Widget screen, {Size size = const Size(400, 900)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [dbProvider.overrideWithValue(db)],
    child: MaterialApp(theme: AppTheme.light(), home: screen),
  ));
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> unmount(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  testWidgets('Today shows empty states on an empty database', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await pump(t, db, const TodayScreen());
    expect(find.text('Whose phone is this?'), findsOneWidget);
    expect(find.text('No dinner planned for tonight.'), findsOneWidget);
    // no dinner tomorrow, so no bag card either (W3-15)
    expect(find.textContaining('freezer'), findsNothing);
    await unmount(t);
    await db.close();
  });

  testWidgets('Today: tonight\'s dinner, Cook button, one-tap rating of last night', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'dish-a1', name: 'Kofta tray', mealType: 'dinner', activeMin: const Value(18)));
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'dish-b1', name: 'Peri-peri chicken', mealType: 'dinner'));
    final d = today();
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: d, slot: 'dinner', dishId: const Value('dish-a1'), status: const Value('eaten_out')));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p0', day: d.subtract(const Duration(days: 1)), slot: 'dinner', dishId: const Value('dish-b1'), status: const Value('cooked')));
    await pump(t, db, const TodayScreen());
    // R3-U5: an "Ate out" dinner is one compact row with Undo: no Cook button
    expect(find.text('Ate out: Kofta tray'), findsOneWidget);
    expect(find.text('Cook'), findsNothing);
    expect(find.byKey(const Key('dinner-undo-status')), findsOneWidget);
    expect(find.text('Rate last night'), findsOneWidget);
    final keep = find.widgetWithText(FilledButton, 'Keep');
    await t.ensureVisible(keep);
    await t.pump();
    await t.tap(keep);
    await t.pump(const Duration(milliseconds: 300));
    final rows = await db.select(db.ratings).get();
    expect(rows.single.dishId, 'dish-b1');
    expect(rows.single.verdict, 'keep');
    await unmount(t);
    await db.close();
  });

  testWidgets('R3-U5: a skipped dinner collapses to "Skipped" with Undo, and Undo brings the Cook card back', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'dish-a1', name: 'Kofta tray', mealType: 'dinner', activeMin: const Value(18)));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: today(), slot: 'dinner', dishId: const Value('dish-a1'), status: const Value('skipped')));
    await pump(t, db, const TodayScreen());
    expect(find.text('Skipped: Kofta tray'), findsOneWidget);
    expect(find.text('Cook'), findsNothing);
    expect(find.textContaining('min active'), findsNothing);
    await t.tap(find.byKey(const Key('dinner-undo-status')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect((await db.select(db.planEntries).getSingle()).status, 'planned');
    expect(find.text('Cook'), findsOneWidget);
    await unmount(t);
    await db.close();
  });

  testWidgets('Today on a tablet uses two columns without overflow', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await pump(t, db, const TodayScreen(), size: const Size(1200, 900));
    expect(tester(t), isNull);
    await unmount(t);
    await db.close();
  });

  testWidgets('Track renders the weight card and logs through the keypad', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.people).insert(PeopleCompanion.insert(id: 'him', name: 'Abdo', startKg: const Value(142), goalKg: const Value(100), heightCm: const Value(182)));
    await pump(t, db, const TrackScreen());
    expect(find.text('Log weigh-in'), findsOneWidget);
    await t.tap(find.text('Log weigh-in'));
    await t.pumpAndSettle();
    for (final k in ['1', '4', '0', '.', '2']) {
      await t.tap(find.text(k).last);
      await t.pump();
    }
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    final rows = await db.select(db.weighIns).get();
    expect(rows.single.kg, 140.2);
    expect(rows.single.person, 'him');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('kg trend'), findsOneWidget);
    await unmount(t);
    await db.close();
  });
}

Object? tester(WidgetTester t) => t.takeException();
