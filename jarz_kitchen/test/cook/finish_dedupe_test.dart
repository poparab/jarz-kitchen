// R3-A2: Cook's Finish shows each component's dressing line once. The dish's finish line states the real
// amount and carries the component id; the component's own generic step ("the dressing amount in your pull
// list") is not shown as well. Tested on the real ServiceTab widget.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/service_tab.dart';

import '../scenarios/harness.dart' show fileLoader;
import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  Future<AppDatabase> fixture({required bool withId}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.components).insert(ComponentsCompanion.insert(
        id: 'cmp-sal',
        name: 'Salata baladi',
        role: 'salad',
        prepJson: Value(jsonEncode({
          'finishSteps': [
            {'text': 'Dress it with the dressing amount in your pull list.', 'textAr': 'تبّلها بكمية الصوص اللي في قايمة السحب.'}
          ]
        }))));
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'd1',
        name: 'Dish',
        mealType: 'dinner',
        componentsJson: Value(jsonEncode([{'componentId': 'cmp-sal'}])),
        serviceJson: Value(jsonEncode({
          'pull': [{'componentId': 'cmp-sal', 'text': 'Salad'}],
          'finish': [
            {if (withId) 'componentId': 'cmp-sal', 'text': 'Dress the salad with the 40 g of dressing just before serving.', 'textAr': 'تبّل السلطة بـ 40 جم من الصوص قبل التقديم.'},
          ],
        }))));
    return db;
  }

  for (final ar in [false, true]) {
    testWidgets('component finish step is not repeated when the dish line carries its id (${ar ? 'AR' : 'EN'})', (t) async {
      final db = await fixture(withId: true);
      final cd = (await CookRepository(db).load('d1'))!;
      await pumpScreen(t, db, Scaffold(body: ServiceTab(cd: cd)), arabic: ar);
      expect(find.textContaining(ar ? '40 جم' : '40 g of dressing'), findsOneWidget);
      expect(find.textContaining(ar ? 'قايمة السحب' : 'pull list'), findsNothing);
      await unmountAll(t);
      await db.close();
    });
  }

  testWidgets('a component step the dish does not state is still shown', (t) async {
    final db = await fixture(withId: false);
    final cd = (await CookRepository(db).load('d1'))!;
    await pumpScreen(t, db, Scaffold(body: ServiceTab(cd: cd)));
    expect(find.textContaining('pull list'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('real seed: no dish shows the generic pull-list step on the Finish list', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
    final dishes = (await t.runAsync(() => db.select(db.dishes).get()))!;
    var shown = 0;
    for (final d in dishes) {
      if (d.mealType != 'dinner') continue;
      final cd = (await t.runAsync(() => CookRepository(db).load(d.id)))!;
      if (cd.finishes.every((f) => f.steps.isEmpty)) continue;
      for (final ar in [false, true]) {
        await pumpScreen(t, db, Scaffold(body: ServiceTab(cd: cd)), arabic: ar, size: const Size(400, 6000));
        shown++;
        expect(find.textContaining(RegExp('pull list|قايمة السحب')), findsNothing, reason: '${d.id} ${ar ? 'AR' : 'EN'}');
        await unmountAll(t);
      }
    }
    expect(shown, greaterThan(20));
    await db.close();
  });
}
