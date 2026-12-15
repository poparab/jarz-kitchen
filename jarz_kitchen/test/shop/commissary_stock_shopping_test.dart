import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

final _fri = DateTime(2026, 12, 11);

Ingredient _ing(String id, String name, {String shop = 'grocery', String unit = 'g', String cat = 'produce'}) =>
    Ingredient(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      nameEn: name,
      category: cat,
      defaultShop: shop,
      unit: unit,
      approved: true,
      flagsJson: '[]',
    );

Dish _dish(String id, String name, List<IngredientLine> lines, {String? protein}) => Dish(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      name: name,
      mealType: 'dinner',
      proteinType: protein,
      heat: 1,
      difficulty: 'easy',
      status: 'active',
      source: 'manual',
      componentsJson: '[]',
      ingredientsJson: encodeList(lines),
      stepsJson: '[]',
      prepTasksJson: '[]',
      freezerJson: '{}',
      safetyJson: '{}',
      tagsJson: '[]',
    );

PlanEntry _entry(String id, DateTime day, String dishId) => PlanEntry(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      day: day,
      slot: 'dinner',
      dishId: dishId,
      carbDay: false,
      status: 'planned',
    );

FreezerBag _bag({
  required String id,
  required String dishId,
  DateTime? cookDay,
  DateTime? packedOn,
  bool buffer = false,
  String status = 'frozen',
  String location = 'freezer',
  bool deleted = false,
}) =>
    FreezerBag(
      id: id,
      updatedAt: DateTime(2026),
      deleted: deleted,
      dishId: dishId,
      label: 'Bag $id',
      cookDay: cookDay,
      packedOn: packedOn ?? _fri,
      location: location,
      status: status,
      emergencyBuffer: buffer,
    );

void main() {
  final chicken = _ing('ing-chk', 'Chicken thigh', shop: 'chicken_shop', cat: 'poultry');
  final beef = _ing('ing-beef', 'Beef tenderloin', shop: 'butcher', cat: 'red_meat');
  final shrimp = _ing('ing-shrimp', 'Shrimp', shop: 'fish_shop', cat: 'seafood');
  final cucumber = _ing('ing-cuc', 'Cucumber', shop: 'grocery', cat: 'produce');
  final parsley = _ing('ing-parsley', 'Parsley', shop: 'grocery', cat: 'herbs');
  final yogurt = _ing('ing-yogurt', 'Yogurt', shop: 'grocery', cat: 'dairy');
  final rice = _ing('ing-rice', 'Basmati rice', shop: 'grocery', cat: 'carbs');
  final allIngs = [chicken, beef, shrimp, cucumber, parsley, yogurt, rice];

  test('commissary stock bag skips raw protein but keeps produce, herbs, dairy, carbs, and componentLines', () {
    final d1 = _dish(
      'd1',
      'Shish tawook',
      const [
        IngredientLine(ingredientId: 'ing-chk', name: 'Chicken thigh', qty: 750, unit: 'g'),
        IngredientLine(ingredientId: 'ing-cuc', name: 'Cucumber', qty: 300, unit: 'g'),
        IngredientLine(ingredientId: 'ing-parsley', name: 'Parsley', qty: 50, unit: 'g'),
        IngredientLine(ingredientId: 'ing-yogurt', name: 'Yogurt', qty: 150, unit: 'g'),
        IngredientLine(ingredientId: 'ing-rice', name: 'Basmati rice', qty: 150, unit: 'g'),
      ],
      protein: 'chicken',
    );

    final res = generateNeeds(ShoppingInputs(
      weekStart: _fri,
      entries: [_entry('e1', _fri, 'd1')],
      dishes: {'d1': d1},
      ingredients: allIngs,
      componentLines: const [IngredientLine(ingredientId: 'ing-yogurt', name: 'Yogurt', qty: 100, unit: 'g')],
      freezerBags: [_bag(id: 's1', dishId: 'd1')],
    ));

    expect(res.needs.any((n) => n.ingredientId == 'ing-chk'), isFalse);
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-cuc').qty, 300);
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-parsley').qty, 50);
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-yogurt').qty, 250);
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-rice').qty, 150);
    expect(res.notes, contains('From freezer stock: Shish tawook (protein skipped)'));
  });

  test('consumes 1 stock bag per planned dinner and buys protein for remaining dinners', () {
    final d1 = _dish(
      'd1',
      'Shish tawook',
      const [
        IngredientLine(ingredientId: 'ing-chk', name: 'Chicken thigh', qty: 750, unit: 'g'),
        IngredientLine(ingredientId: 'ing-cuc', name: 'Cucumber', qty: 200, unit: 'g'),
      ],
      protein: 'chicken',
    );

    final res = generateNeeds(ShoppingInputs(
      weekStart: _fri,
      entries: [
        _entry('e1', _fri, 'd1'),
        _entry('e2', _fri.add(const Duration(days: 2)), 'd1'),
      ],
      dishes: {'d1': d1},
      ingredients: allIngs,
      freezerBags: [_bag(id: 's1', dishId: 'd1')],
    ));

    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-chk').qty, 750);
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-cuc').qty, 400);
    expect(res.notes.where((n) => n == 'From freezer stock: Shish tawook (protein skipped)').length, 1);
  });

  test('ignores emergency buffers and this-week dated bags; accepts pre-existing dated bags', () {
    final dBeef = _dish(
      'd-beef',
      'Beef tenderloin',
      const [IngredientLine(ingredientId: 'ing-beef', name: 'Beef tenderloin', qty: 750, unit: 'g')],
      protein: 'beef',
    );
    final dShrimp = _dish(
      'd-shrimp',
      'Garlic shrimp',
      const [IngredientLine(ingredientId: 'ing-shrimp', name: 'Shrimp', qty: 750, unit: 'g')],
      protein: 'shrimp',
    );
    final dChk = _dish(
      'd-chk',
      'Chicken tikka',
      const [IngredientLine(ingredientId: 'ing-chk', name: 'Chicken thigh', qty: 750, unit: 'g')],
      protein: 'chicken',
    );

    final res = generateNeeds(ShoppingInputs(
      weekStart: _fri,
      entries: [
        _entry('e1', _fri, 'd-beef'),
        _entry('e2', _fri.add(const Duration(days: 1)), 'd-shrimp'),
        _entry('e3', _fri.add(const Duration(days: 2)), 'd-chk'),
      ],
      dishes: {'d-beef': dBeef, 'd-shrimp': dShrimp, 'd-chk': dChk},
      ingredients: allIngs,
      freezerBags: [
        // Emergency buffer: never consumed by shopping
        _bag(id: 'buf', dishId: 'd-beef', buffer: true),
        // This week's dated bag (packed on weekStart): does not skip this week's shopping
        _bag(id: 'this-week', dishId: 'd-shrimp', cookDay: _fri.add(const Duration(days: 1)), packedOn: _fri),
        // Pre-existing dated bag (packed before weekStart): skips protein
        _bag(id: 'prev-week', dishId: 'd-chk', cookDay: _fri.add(const Duration(days: 2)), packedOn: _fri.subtract(const Duration(days: 7))),
      ],
    ));

    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-beef').qty, 750);
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-shrimp').qty, 750);
    expect(res.needs.any((n) => n.ingredientId == 'ing-chk'), isFalse);
  });

  test('includeBuffer still buys extra buffer protein when planned dinner is covered by stock', () {
    final dChk = _dish(
      'd-chk',
      'Chicken tikka',
      const [IngredientLine(ingredientId: 'ing-chk', name: 'Chicken thigh', qty: 750, unit: 'g')],
      protein: 'chicken',
    );
    final res = generateNeeds(ShoppingInputs(
      weekStart: _fri,
      entries: [_entry('e1', _fri, 'd-chk')],
      dishes: {'d-chk': dChk},
      ingredients: allIngs,
      includeBuffer: true,
      freezerBags: [
        _bag(id: 's1', dishId: 'd-chk'),
        _bag(id: 's2', dishId: 'd-chk'),
      ],
    ));
    expect(res.needs.firstWhere((n) => n.ingredientId == 'ing-chk').qty, 750);
    expect(res.notes, contains('From freezer stock: Chicken tikka (protein skipped)'));
    expect(res.notes, contains('Buffer: +1 marinated chicken (Chicken tikka)'));
  });

  test('ShopRepository.regenerate loads freezerBags and skips stocked raw protein', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.ingredients).insert(IngredientsCompanion.insert(
          id: 'ing-chk',
          nameEn: 'Chicken thigh',
          category: 'poultry',
          defaultShop: const Value('chicken_shop'),
        ));
    await db.into(db.ingredients).insert(IngredientsCompanion.insert(
          id: 'ing-cuc',
          nameEn: 'Cucumber',
          category: 'produce',
          defaultShop: const Value('grocery'),
        ));
    await db.into(db.dishes).insert(DishesCompanion.insert(
          id: 'd1',
          name: 'Shish tawook',
          mealType: 'dinner',
          proteinType: const Value('chicken'),
          ingredientsJson: Value(jsonEncode([
            {'ingredientId': 'ing-chk', 'name': 'Chicken thigh', 'qty': 750, 'unit': 'g'},
            {'ingredientId': 'ing-cuc', 'name': 'Cucumber', 'qty': 300, 'unit': 'g'},
          ])),
        ));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
          id: 'e1',
          day: _fri,
          slot: 'dinner',
          dishId: const Value('d1'),
        ));
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: 'stock-1',
          dishId: const Value('d1'),
          label: 'Chicken · Shish tawook',
          protein: const Value('Chicken'),
          packedOn: _fri,
          cookDay: const Value(null),
          emergencyBuffer: const Value(false),
        ));

    final repo = ShopRepository(db);
    final res = await repo.regenerate(_fri);
    expect(res.notes, contains('From freezer stock: Shish tawook (protein skipped)'));

    final items = await repo.watchItems(_fri).first;
    expect(items.any((i) => i.ingredientId == 'ing-chk'), isFalse);
    expect(items.singleWhere((i) => i.ingredientId == 'ing-cuc').qty, 300);
  });
}
