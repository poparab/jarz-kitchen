import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/planner/starter_menu.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import '../planner/helpers.dart';

Future<void> pump(WidgetTester t, AppDatabase db) async {
  t.view.physicalSize = const Size(400, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [dbProvider.overrideWithValue(db), starterMenuProvider.overrideWith((ref) async => null)],
    child: MaterialApp(theme: AppTheme.light(), home: const TodayScreen()),
  ));
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> unmount(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('empty dinner card: one tap fills the rest of the week, confirms it and offers the shopping list', (t) async {
    final db = memDb();
    await addPeople(db);
    await seedPool(db);
    await pump(t, db);
    final button = find.widgetWithText(FilledButton, 'Fill and confirm this week');
    // on Wed-Fri the plan card above has its own button for next week
    await t.ensureVisible(button);
    await t.pump();
    await t.tap(button);
    await t.tap(button, warnIfMissed: false);
    for (var i = 0; i < 40 && find.byKey(const Key('quick-fill-result')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('quick-fill-result')), findsOneWidget);
    expect(find.text('Shopping list'), findsOneWidget);
    final es = await db.select(db.planEntries).get();
    final dinners = es.where((e) => e.slot == 'dinner' && !e.deleted).toList();
    expect(dinners.map((e) => e.day).toSet(), hasLength(dinners.length));
    expect(dinners.map((e) => e.day), contains(today()));
    expect(find.text('No dinner planned for tonight.'), findsNothing);
    await unmount(t);
    await db.close();
  });

  testWidgets('a rich dinner tonight says to box half a portion', (t) async {
    final db = memDb();
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'r', name: 'Lamb tray', mealType: 'dinner', kcalPerPortion: const Value(850)));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p', day: today(), slot: 'dinner', dishId: const Value('r')));
    await pump(t, db);
    expect(find.byKey(const Key('rich-dinner-note')), findsOneWidget);
    await unmount(t);
    await db.close();
  });

  testWidgets('oven is labelled like the other appliances', (t) async {
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => Text(serviceApplianceLabel(c, 'oven')))));
    expect(find.text('Oven'), findsOneWidget);
  });
}
