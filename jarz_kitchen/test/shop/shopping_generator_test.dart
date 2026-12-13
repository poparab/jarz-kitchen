import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/shop/shop_format.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

final fri = DateTime(2026, 12, 4);

Ingredient ing(String id, String name,
        {String shop = 'grocery', String unit = 'g', String cat = 'produce', double? gpp, String? ar}) =>
    Ingredient(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      nameEn: name,
      nameAr: ar,
      category: cat,
      defaultShop: shop,
      unit: unit,
      gramsPerPiece: gpp,
      approved: true,
      flagsJson: '[]',
    );

Dish dish(String id, String name, List<IngredientLine> lines,
        {String? protein, List<DishComponentRef> comps = const [], String tags = '[]'}) =>
    Dish(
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
      componentsJson: encodeList(comps),
      ingredientsJson: encodeList(lines),
      stepsJson: '[]',
      prepTasksJson: '[]',
      freezerJson: '{}',
      safetyJson: '{}',
      tagsJson: tags,
    );

PlanEntry entry(String id, DateTime day, String? dishId, {String status = 'planned'}) => PlanEntry(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      day: day,
      slot: 'dinner',
      dishId: dishId,
      carbDay: false,
      status: status,
    );

PantryStock stock(String name, {String? ingId, double? qty, String? unit}) => PantryStock(
      id: 'p-$name',
      updatedAt: DateTime(2026),
      deleted: false,
      ingredientId: ingId,
      name: name,
      location: 'pantry',
      qty: qty,
      unit: unit,
    );

void main() {
  final chicken = ing('ing-chicken', 'Chicken thigh', shop: 'chicken_shop', cat: 'meat');
  final onion = ing('ing-onion', 'Onion', gpp: 150);
  final oil = ing('ing-oil', 'Olive oil', unit: 'ml', cat: 'oil');
  final all = [chicken, onion, oil];

  test('merges across dishes, counts a dish planned twice twice, rounds to 50 g', () {
    final d1 = dish('d1', 'A', [
      const IngredientLine(ingredientId: 'ing-chicken', name: 'Chicken thigh', qty: 730, unit: 'g'),
      const IngredientLine(ingredientId: 'ing-onion', name: 'Onion', qty: 2, unit: 'pc'),
    ]);
    final d2 = dish('d2', 'B', [
      const IngredientLine(name: 'chicken thigh', qty: 0.5, unit: 'kg'),
      const IngredientLine(name: 'Onion', qty: 100, unit: 'g'),
      const IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 2, unit: 'tbsp'),
      const IngredientLine(name: 'Salt', unit: 'to_taste'),
    ]);
    final r = generateNeeds(ShoppingInputs(
      weekStart: fri,
      entries: [entry('1', fri, 'd1'), entry('2', fri.add(const Duration(days: 1)), 'd1'), entry('3', fri.add(const Duration(days: 2)), 'd2')],
      dishes: {'d1': d1, 'd2': d2},
      ingredients: all,
    ));
    final c = r.needs.firstWhere((n) => n.ingredientId == 'ing-chicken');
    expect(c.qty, 2000); // 730*2 + 500 = 1960 -> 2000
    expect(c.shop, 'chicken_shop');
    final o = r.needs.firstWhere((n) => n.ingredientId == 'ing-onion');
    expect(o.unit, 'g'); // pieces converted to grams, merged with the 100 g line
    expect(o.qty, 700); // 2*150*2 + 100 = 700
    expect(r.needs.any((n) => n.name == 'Salt'), isFalse);
    expect(r.needs.firstWhere((n) => n.ingredientId == 'ing-oil').unit, 'ml'); // spoons convert to the ingredient's own unit (W4-13)
  });

  test('skipped, eaten out, other weeks and free text are ignored', () {
    final d = dish('d1', 'A', [const IngredientLine(ingredientId: 'ing-chicken', name: 'Chicken thigh', qty: 500, unit: 'g')]);
    final r = generateNeeds(ShoppingInputs(
      weekStart: fri,
      entries: [
        entry('1', fri, 'd1', status: 'skipped'),
        entry('2', fri, 'd1', status: 'eaten_out'),
        entry('3', fri.add(const Duration(days: 7)), 'd1'),
        entry('4', fri, null),
        entry('5', fri.add(const Duration(days: 6)), 'd1', status: 'cooked'),
      ],
      dishes: {'d1': d},
      ingredients: all,
    ));
    expect(r.needs.single.qty, 500);
  });

  test('component lines are used only when the dish lists no ingredients itself', () {
    final comp = Component(
      id: 'c1',
      updatedAt: DateTime(2026),
      deleted: false,
      name: 'Toum',
      role: 'sauce',
      ingredientsJson: encodeList(const [
        IngredientLine(name: 'Garlic', qty: 40, unit: 'g'),
        IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 100, unit: 'ml'),
      ]),
      stepsJson: '[]',
      freezable: false,
      heat: 0,
    );
    final d = dish('d1', 'A', [const IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 30, unit: 'ml')],
        comps: [const DishComponentRef(role: 'sauce', componentId: 'c1')]);
    final r = generateNeeds(ShoppingInputs(
        weekStart: fri, entries: [entry('1', fri, 'd1')], dishes: {'d1': d}, components: {'c1': comp}, ingredients: all));
    // The dish lists its own ingredients, so the component is a link only (no double buying).
    expect(r.needs.where((n) => n.name == 'Garlic'), isEmpty);
    expect(r.needs.firstWhere((n) => n.ingredientId == 'ing-oil').qty, 30);

    // A dish built only from components gets the component's lines.
    final bare = dish('d2', 'B', const [], comps: [const DishComponentRef(role: 'sauce', componentId: 'c1')]);
    final r2 = generateNeeds(ShoppingInputs(
        weekStart: fri, entries: [entry('2', fri, 'd2')], dishes: {'d2': bare}, components: {'c1': comp}, ingredients: all));
    expect(r2.needs.firstWhere((n) => n.name == 'Garlic').qty, 40);
    expect(r2.needs.firstWhere((n) => n.ingredientId == 'ing-oil').qty, 100);
  });

  test('pantry stock is subtracted; no-quantity stock covers it fully', () {
    final d = dish('d1', 'A', [
      const IngredientLine(ingredientId: 'ing-chicken', name: 'Chicken thigh', qty: 1000, unit: 'g'),
      const IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 200, unit: 'ml'),
      const IngredientLine(name: 'Cumin', qty: 10, unit: 'g'),
    ]);
    final r = generateNeeds(ShoppingInputs(
      weekStart: fri,
      entries: [entry('1', fri, 'd1')],
      dishes: {'d1': d},
      ingredients: all,
      pantry: [stock('x', ingId: 'ing-chicken', qty: 0.4, unit: 'kg'), stock('Olive oil', ingId: 'ing-oil'), stock('cumin')],
    ));
    expect(r.needs.length, 1);
    expect(r.needs.single.qty, 600);
  });

  test('buffer adds one kebab and one chicken dish', () {
    final k = dish('k', 'Beef kofta', [const IngredientLine(name: 'Beef mince', qty: 750, unit: 'g')], protein: 'beef');
    final c = dish('c', 'Tandoori', [const IngredientLine(ingredientId: 'ing-chicken', name: 'Chicken thigh', qty: 750, unit: 'g')],
        protein: 'chicken');
    final inp = (bool b) => ShoppingInputs(
        weekStart: fri, entries: [entry('1', fri, 'k'), entry('2', fri, 'c')], dishes: {'k': k, 'c': c}, ingredients: all, includeBuffer: b);
    expect(generateNeeds(inp(false)).needs.firstWhere((n) => n.ingredientId == 'ing-chicken').qty, 750);
    final r = generateNeeds(inp(true));
    expect(r.needs.firstWhere((n) => n.ingredientId == 'ing-chicken').qty, 1500);
    expect(r.needs.firstWhere((n) => n.name == 'Beef mince').qty, 1500);
    expect(r.notes.length, 2);
  });

  test('roundNeed', () {
    expect(roundNeed(1, 'g', shop: 'butcher'), 50);
    expect(roundNeed(1210, 'g', shop: 'butcher'), 1250);
    expect(roundNeed(7, 'g', shop: 'grocery', category: 'spice'), 10);
    expect(roundNeed(2.2, 'pc', shop: 'grocery'), 3);
  });

  group('repository', () {
    late AppDatabase db;
    late ShopRepository repo;
    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = ShopRepository(db);
      await db.into(db.ingredients).insert(IngredientsCompanion.insert(
          id: 'ing-chicken', nameEn: 'Chicken thigh', category: 'meat', defaultShop: const Value('chicken_shop')));
      await db.into(db.dishes).insert(DishesCompanion.insert(
          id: 'd1',
          name: 'A',
          mealType: 'dinner',
          ingredientsJson: Value(jsonEncode([
            {'ingredientId': 'ing-chicken', 'name': 'Chicken thigh', 'qty': 750, 'unit': 'g'},
          ]))));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e1', day: fri, slot: 'dinner', dishId: const Value('d1')));
    });
    tearDown(() => db.close());

    test('regenerate keeps manual items and ticks, updates quantities, drops stale unticked', () async {
      final r1 = await repo.regenerate(fri);
      expect(r1.inserted, 1);
      await repo.addManual(fri, name: 'Biscuits', shop: 'grocery');
      var items = await repo.watchItems(fri).first;
      final gen = items.firstWhere((i) => !i.manual);
      await repo.setChecked(gen.id, true);
      await repo.update(gen.id, price: 120);
      // plan changes: second dinner of the same dish
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e2', day: fri.add(const Duration(days: 1)), slot: 'dinner', dishId: const Value('d1')));
      final r2 = await repo.regenerate(fri);
      // R3-U3: the chicken is already bought (ticked): it keeps what was bought and only the 750 g more is a new,
      // marked row, so the second dinner's chicken is not hidden inside a ticked row
      expect((r2.inserted, r2.updated), (1, 0));
      items = await repo.watchItems(fri).first;
      expect(items.length, 3);
      final g2 = items.firstWhere((i) => i.id == gen.id);
      expect(g2.qty, 750);
      expect(g2.checked, isTrue);
      expect(g2.priceEgp, 120);
      final more = items.singleWhere((i) => isAddedAfterShopping(i));
      expect((more.name, more.qty, more.checked), ('Chicken thigh', 750, false));
      expect(items.any((i) => i.name == 'Biscuits'), isTrue);
      // remove the plan: unticked generated items go, ticked + manual stay
      await (db.update(db.planEntries)).write(const PlanEntriesCompanion(deleted: Value(true)));
      await repo.regenerate(fri);
      items = await repo.watchItems(fri).first;
      expect(items.length, 2, reason: 'the unticked "added after shopping" row goes with the plan; the ticked row and the manual one stay');
    });

    test('markHave creates pantry stock and next regenerate leaves the item off', () async {
      await repo.regenerate(fri);
      final item = (await repo.watchItems(fri).first).single;
      await repo.markHave(item);
      final stocks = await repo.watchPantry().first;
      expect(stocks.single.ingredientId, 'ing-chicken');
      await repo.regenerate(fri);
      expect(await repo.watchItems(fri).first, isEmpty);
    });
  });

  group('format', () {
    test('formatQty', () {
      expect(formatQty(1500, 'g'), '1.5 kg');
      expect(formatQty(750, 'g', arabic: true), '750 ج');
      expect(formatQty(1500, 'g', arabic: true), '1.5 كجم');
      expect(formatQty(3, 'pc'), '3 pcs');
      expect(formatQty(null, 'g'), '');
    });

    ShoppingItem item(String name, double? qty, String unit, {bool checked = false, String shop = 'butcher', double? price, String? ingId}) =>
        ShoppingItem(
          id: name,
          updatedAt: DateTime(2026),
          deleted: false,
          weekStart: fri,
          ingredientId: ingId,
          name: name,
          qty: qty,
          unit: unit,
          shop: shop,
          checked: checked,
          manual: false,
          priceEgp: price,
        );

    test('share text English / Arabic, unchecked only', () {
      final items = [item('Beef tenderloin', 1500, 'g', ingId: 'i1'), item('Lamb chops', 1200, 'g', checked: true)];
      final en = buildShareText(shop: 'butcher', items: items, weekStart: fri);
      expect(en, contains('Butcher'));
      expect(en, contains('- Beef tenderloin: 1.5 kg'));
      expect(en, isNot(contains('Lamb')));
      final ar = buildShareText(shop: 'butcher', items: items, weekStart: fri, arabic: true, namesAr: {'i1': 'فيليه بقري'});
      expect(ar, contains('فيليه بقري - 1.5 كجم'));
      expect(ar, contains('الجزار'));
      expect(buildShareText(shop: 'butcher', items: [items[1]], weekStart: fri), '');
    });

    test('spend summary', () {
      final s = spendSummary([item('a', 1, 'g', price: 100), item('b', 1, 'g', shop: 'fish_shop', price: 50), item('c', 1, 'g')],
          [item('d', 1, 'g', price: 120)]);
      expect(s.thisWeek, 150);
      expect(s.lastWeek, 120);
      expect(s.delta, 30);
      expect(s.pricedCount, 2);
      expect(s.totalCount, 3);
      expect(s.perShop['fish_shop'], 50);
    });
  });
}
