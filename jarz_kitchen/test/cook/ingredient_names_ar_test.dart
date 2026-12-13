// Loose end 2: ingredient lines show the Arabic ingredient name in Arabic mode (Cook, Library), from the line's
// own nameAr or from ingredients.json by ingredientId; English mode is unchanged.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/rules/portions.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/service_tab.dart';
import 'package:jarz_kitchen/features/library/components_tab.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  test('nameIn: own Arabic name, then the ingredient\'s, then English; JSON and scaling keep it', () {
    const own = IngredientLine(ingredientId: 'ing-a', name: 'Lemon', nameAr: 'ليمون بنزهير');
    const byId = IngredientLine(ingredientId: 'ing-a', name: 'Lemon');
    const none = IngredientLine(name: 'Salt');
    const names = {'ing-a': 'ليمون'};
    expect(own.nameIn(true, names), 'ليمون بنزهير');
    expect(byId.nameIn(true, names), 'ليمون');
    expect(none.nameIn(true, names), 'Salt');
    expect(byId.nameIn(false, names), 'Lemon');
    expect(IngredientLine.fromJson(own.toJson()).nameAr, 'ليمون بنزهير');
    expect(scaleTable([own], 2).single.nameAr, 'ليمون بنزهير');
  });

  testWidgets('Cook service tab: a component finish line reads in Arabic', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-lime', nameEn: 'Lime', nameAr: const Value('ليمون أخضر'), category: 'produce'));
    await db.into(db.components).insert(ComponentsCompanion.insert(
        id: 'cmp-s', name: 'Salad dressing', role: 'sauce',
        finishJson: Value(jsonEncode([{'ingredientId': 'ing-lime', 'name': 'Lime', 'qty': 30, 'unit': 'ml'}]))));
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'd1', name: 'Dish', mealType: 'dinner',
        componentsJson: Value(jsonEncode([{'componentId': 'cmp-s'}])),
        serviceJson: Value(jsonEncode({'pull': [{'componentId': 'cmp-s', 'text': 'Sauce'}], 'finish': [{'text': 'Herbs'}]}))));
    final cd = (await CookRepository(db).load('d1'))!;
    for (final ar in [true, false]) {
      await pumpScreen(t, db, Scaffold(body: ServiceTab(cd: cd, namesAr: const {'ing-lime': 'ليمون أخضر'})), arabic: ar);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.textContaining(ar ? 'ليمون أخضر' : 'Lime'), findsOneWidget);
      expect(find.textContaining(ar ? 'Lime' : 'ليمون أخضر'), findsNothing);
      await unmountAll(t);
    }
    await db.close();
  });

  testWidgets('Library component sheet: ingredient lines in Arabic', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-lime', nameEn: 'Lime', nameAr: const Value('ليمون أخضر'), category: 'produce'));
    await db.into(db.components).insert(ComponentsCompanion.insert(
        id: 'cmp-s', name: 'Salad dressing', nameAr: const Value('تتبيلة السلطة'), role: 'sauce',
        ingredientsJson: Value(jsonEncode([{'ingredientId': 'ing-lime', 'name': 'Lime', 'qty': 30, 'unit': 'ml'}]))));
    await pumpScreen(t, db, const Scaffold(body: ComponentsTab()), arabic: true);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('تتبيلة السلطة'));
    await t.pumpAndSettle();
    expect(find.text('ليمون أخضر'), findsOneWidget);
    expect(find.text('Lime'), findsNothing);
    await unmountAll(t);
    await db.close();
  });
}
