// The written method of cook-ahead tasks: prep session, commissary, dish page and editor round trip.
import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/commissary/commissary_logic.dart';
import 'package:jarz_kitchen/features/commissary/commissary_repository.dart';
import 'package:jarz_kitchen/features/commissary/commissary_screen.dart';
import 'package:jarz_kitchen/features/library/dish_detail_screen.dart';
import 'package:jarz_kitchen/features/library/dish_edit_screen.dart';
import 'package:jarz_kitchen/features/prep/method_view.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart';

import '../mise/fixtures.dart';
import 'w2_screen_test.dart' show pumpApp, settle, testW, unmountAll;

const _steps = [
  CookStep(text: 'Sear the lamb hard', textAr: 'حمّر الضاني جامد', minutes: 8, tempC: 220),
  CookStep(text: 'Cover and braise low', textAr: 'غطّي وسيبها على نار هادية', minutes: 180, tempC: 160),
];

Future<void> _addDish(AppDatabase db, {bool withSteps = true}) async {
  await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'braise',
        name: 'Lamb braise',
        nameAr: const Value('طاجن ضاني'),
        mealType: 'dinner',
        proteinType: const Value('lamb'),
        tagsJson: const Value('["braise"]'),
        ingredientsJson: Value(jsonEncode([
          {'name': 'Lamb shoulder', 'nameAr': 'كتف ضاني', 'qty': 1500, 'unit': 'g'}
        ])),
        prepTasksJson: Value(jsonEncode([
          PrepTask(id: 'braise', title: 'Slow-braise the lamb', titleAr: 'سوّي الضاني على الهادي', who: 'him', kind: 'burner', minutes: 90, steps: withSteps ? _steps : const []).toJson(),
        ])),
      ));
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<AppDatabase> week({bool withSteps = true}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _addDish(db, withSteps: withSteps);
    await addEntry(db, 'e1', dayAt(2), 'braise');
    await addEntry(db, 'e2', dayAt(5), 'braise');
    await PrepRepository(db).buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: fri);
    return db;
  }

  Future<void> openSheet(WidgetTester t) async {
    await t.tap(find.byType(MethodButton).first);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
  }

  testW('prep session: How to make it opens the method with amounts for both meals', (t) async {
    final db = await week();
    addTearDown(db.close);
    await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18), size: const Size(360, 1600));
    await openSheet(t);
    expect(find.text('Lamb shoulder'), findsOneWidget);
    expect(find.text('3000 g'), findsOneWidget);
    expect(find.text('Sear the lamb hard'), findsOneWidget);
    expect(find.textContaining('180 min'), findsOneWidget);
    expect(find.textContaining('160 °C'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Done'));
    await settle(t);
    final s = await t.runAsync(() => db.select(db.prepSessions).getSingle());
    expect(s!.doneJson, contains('braise:'));
    await unmountAll(t);
  });

  testW('prep session in Arabic, 360 dp, large text: Arabic method, no overflow', (t) async {
    final db = await week();
    addTearDown(db.close);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18), arabic: true, size: const Size(360, 3000));
    t.takeException(); // only the method is under test here
    await openSheet(t);
    expect(find.text('حمّر الضاني جامد'), findsOneWidget);
    expect(find.text('كتف ضاني'), findsOneWidget);
    expect(find.text('Sear the lamb hard'), findsNothing);
    expect(t.takeException(), isNull);
    await unmountAll(t);
  });

  testW('a task without steps has no control', (t) async {
    final db = await week(withSteps: false);
    addTearDown(db.close);
    await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18));
    expect(find.textContaining('Slow-braise'), findsWidgets);
    expect(find.byType(MethodButton), findsNothing);
    await unmountAll(t);
  });

  testW('commissary: the dish card opens the method, scaled by the planned bags', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _addDish(db);
    await CommissaryRepository(db).saveWaveSelection(CommissaryWave.braise, const WaveSelection(dishes: {'braise': 4}));
    await pumpApp(t, db, const CommissaryScreen(), size: const Size(360, 3000));
    t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Braises')).onSelected!(true);
    await settle(t);
    await openSheet(t);
    expect(find.text('6000 g'), findsOneWidget);
    expect(find.text('Cover and braise low'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 10));
  });

  testW('steps note: shown for 2 meals, absent for 1', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    for (final meals in [2, 1]) {
      await pumpApp(
          t,
          db,
          Scaffold(
            body: Builder(
              builder: (c) => MethodButton(
                onPressed: () => showMethodSheet(c,
                    title: 'x',
                    tasks: const [PrepTask(id: 'b', title: 'Braise', steps: _steps)],
                    lines: const [],
                    namesAr: const {},
                    meals: meals),
              ),
            ),
          ),
          size: const Size(360, 1600));
      await openSheet(t);
      expect(find.byKey(const Key('one-dinner-note')), meals > 1 ? findsOneWidget : findsNothing);
      await unmountAll(t);
    }
  });

  testW('dish page: steps are collapsed under the task and open on tap', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _addDish(db);
    await pumpApp(t, db, const DishDetailScreen(id: 'braise'), size: const Size(360, 4000));
    expect(find.text('Sear the lamb hard'), findsNothing);
    await t.tap(find.text('How to make it'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Sear the lamb hard'), findsOneWidget);
    await unmountAll(t);
  });

  testW('dish editor keeps the steps when a prep task is edited and saved', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _addDish(db);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (c, s) => const DishEditScreen(id: 'braise')),
      GoRoute(path: '/library', builder: (c, s) => const Scaffold()),
      GoRoute(path: '/library/dish/:id', builder: (c, s) => const Scaffold()),
    ]);
    await pumpApp(t, db, Router.withConfig(config: router), size: const Size(800, 3000));
    await t.enterText(find.widgetWithText(TextField, 'Slow-braise the lamb'), 'Braise the lamb gently');
    await t.pump();
    await t.tap(find.text('Save'));
    await settle(t);
    final d = (await t.runAsync(() => db.select(db.dishes).getSingle()))!;
    final task = decodeList(d.prepTasksJson, PrepTask.fromJson).single;
    expect(task.title, 'Braise the lamb gently');
    expect([for (final s in task.steps) s.toJson()], [for (final s in _steps) s.toJson()]);
    await unmountAll(t);
  });
}
