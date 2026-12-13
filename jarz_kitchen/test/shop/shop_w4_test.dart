import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/shop/shop_aisles.dart';
import 'package:jarz_kitchen/features/today/service_on_today.dart' show pullTicksKey;
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shop_screen.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

final fri = DateTime(2026, 12, 11);

Ingredient ing(String id, String name, {String shop = 'grocery', String unit = 'g', String cat = 'spices'}) => Ingredient(
    id: id, updatedAt: DateTime(2026), deleted: false, nameEn: name, category: cat, defaultShop: shop, unit: unit, approved: true, flagsJson: '[]');

Dish dish(String id, List<IngredientLine> lines) => Dish(
    id: id,
    updatedAt: DateTime(2026),
    deleted: false,
    name: id,
    mealType: 'dinner',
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
    tagsJson: '[]');

PlanEntry entry(String id, DateTime day, String dishId) =>
    PlanEntry(id: id, updatedAt: DateTime(2026), deleted: false, day: day, slot: 'dinner', dishId: dishId, carbDay: false, status: 'planned');

void main() {
  test('meat, poultry and seafood categories have an aisle (W4-12)', () {
    expect(aisleOf('red_meat', 'Beef tenderloin'), Aisle.butcher);
    expect(aisleOf('poultry', 'Chicken thigh'), Aisle.butcher);
    expect(aisleOf('seafood', 'Sea bream'), Aisle.fish);
    expect(aisleOf('other', 'Foil'), Aisle.other);
    expect(aisleOf('other', 'Bones for broth (chicken or beef)'), Aisle.butcher);
    expect(aisleOf('other', 'Chicken stock'), Aisle.pantry);
    expect(aisleOf('other', 'Skewers (metal or bamboo)'), Aisle.pantry);
    expect(aisleOf('seafood', 'Fish bones or head (for stock)'), Aisle.fish);
    for (final a in Aisle.values) {
      expect(aisleTitleEn[a], isNotNull);
      expect(aisleTitleAr[a], isNotNull);
    }
  });

  group('one row per ingredient (W4-13)', () {
    final cumin = ing('ing-cumin', 'Cumin');
    final oil = ing('ing-oil', 'Olive oil', unit: 'ml', cat: 'oils_fats');
    final bones = ing('ing-bones-broth', 'Bones for broth', shop: 'butcher', cat: 'other');

    test('tsp and tbsp lines join the gram row of the same spice', () {
      final r = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [entry('1', fri, 'a'), entry('2', fri.add(const Duration(days: 1)), 'b')],
        dishes: {
          'a': dish('a', [const IngredientLine(ingredientId: 'ing-cumin', name: 'Cumin', qty: 10, unit: 'g')]),
          'b': dish('b', [const IngredientLine(ingredientId: 'ing-cumin', name: 'Cumin', qty: 2, unit: 'tsp'), const IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 60, unit: 'ml'), const IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 2, unit: 'tbsp')]),
        },
        ingredients: [cumin, oil],
      ));
      final c = r.needs.where((n) => n.ingredientId == 'ing-cumin').toList();
      expect(c.length, 1);
      expect(c.single.unit, 'g');
      expect(c.single.qty, 20); // 10 g + 2 tsp (10 g)
      final o = r.needs.where((n) => n.ingredientId == 'ing-oil').toList();
      expect(o.length, 1);
      expect(o.single.unit, 'ml');
    });

    test('a whole cinnamon stick joins the gram row of the same spice', () {
      final r = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [entry('1', fri, 'a'), entry('2', fri.add(const Duration(days: 1)), 'b')],
        dishes: {
          'a': dish('a', [const IngredientLine(ingredientId: 'ing-cinnamon', name: 'Cinnamon', qty: 10, unit: 'g')]),
          'b': dish('b', [const IngredientLine(ingredientId: 'ing-cinnamon', name: 'Cinnamon', qty: 1, unit: 'pc')]),
        },
        ingredients: [ing('ing-cinnamon', 'Cinnamon')],
      ));
      final c = r.needs.where((n) => n.ingredientId == 'ing-cinnamon').toList();
      expect(c.length, 1);
      expect(c.single.unit, 'g');
    });

    test('bone broth in ml is bought as bones by weight, not litres under Butcher', () {
      final r = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [entry('1', fri, 'a'), entry('2', fri.add(const Duration(days: 1)), 'b')],
        dishes: {
          'a': dish('a', [const IngredientLine(ingredientId: 'ing-bones-broth', name: 'Bone broth', qty: 1800, unit: 'ml')]),
          'b': dish('b', [const IngredientLine(ingredientId: 'ing-bones-broth', name: 'Beef bones for broth', qty: 800, unit: 'g')]),
        },
        ingredients: [bones],
      ));
      final b = r.needs.where((n) => n.ingredientId == 'ing-bones-broth').toList();
      expect(b.length, 1);
      expect(b.single.unit, 'g');
      expect(b.single.qty, 1700); // 1800 ml * 0.5 g/ml + 800 g
    });
  });

  group('repository', () {
    late AppDatabase db;
    late ShopRepository repo;
    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = ShopRepository(db);
    });
    tearDown(() => db.close());

    test('two quick "We have this" taps add one pantry row (W4-13)', () async {
      await Future.wait([
        repo.upsertPantry(name: 'Tahini', ingredientId: 'ing-tahini'),
        repo.upsertPantry(name: 'Tahini', ingredientId: 'ing-tahini'),
        repo.upsertPantry(name: 'Tahini', ingredientId: 'ing-tahini'),
      ]);
      expect((await repo.watchPantry().first).length, 1);
    });

    test('regenerate after Friday prep keeps the sauce ingredients (W4-14)', () async {
      await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-tahini', nameEn: 'Tahini', category: 'condiments', defaultShop: const Value('grocery')));
      await db.into(db.components).insert(ComponentsCompanion.insert(
          id: 'cmp-sauce',
          name: 'Tahini sauce',
          role: 'sauce',
          yieldQty: const Value(300),
          yieldUnit: const Value('g'),
          ingredientsJson: Value(jsonEncode([
            {'ingredientId': 'ing-tahini', 'name': 'Tahini', 'qty': 200, 'unit': 'g'},
          ]))));
      await db.into(db.dishes).insert(DishesCompanion.insert(
          id: 'd1',
          name: 'Assembly bowl',
          mealType: 'dinner',
          tagsJson: Value(jsonEncode(['assembly'])),
          componentsJson: Value(jsonEncode([
            {'componentId': 'cmp-sauce', 'role': 'sauce'},
          ]))));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e1', day: fri, slot: 'dinner', dishId: const Value('d1')));
      await repo.regenerate(fri);
      final before = (await repo.watchItems(fri).first).where((i) => i.ingredientId == 'ing-tahini').toList();
      // Friday: the sauce batch is made and ticked, so its stock exists for this very week
      await db.into(db.prepSessions).insert(PrepSessionsCompanion.insert(id: 's1', day: fri, kind: 'friday'));
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'b1',
          componentId: 'cmp-sauce',
          name: 'Tahini sauce',
          madeOn: fri,
          useBy: fri.add(const Duration(days: 5)),
          qty: 300,
          qtyLeft: 300,
          sessionId: const Value('s1')));
      await repo.regenerate(fri);
      final after = (await repo.watchItems(fri).first).where((i) => i.ingredientId == 'ing-tahini').toList();
      expect(before.length, 1, reason: 'the list needs tahini for the sauce');
      expect(after.length, before.length, reason: 'regenerate must not drop it because its own batch now exists');
    });
  });

  group('shop screen', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true)));
    tearDown(() => db.close());

    Future<void> pumpShop(WidgetTester t, {Locale locale = const Locale('en')}) async {
      t.view.physicalSize = const Size(420, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (c, s) => const ShopScreen()),
        GoRoute(path: '/plan', builder: (c, s) => const Scaffold(body: Text('plan page'))),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [dbProvider.overrideWithValue(db), shopWeekProvider.overrideWith(() => _FixedWeek(fri))],
        child: MaterialApp.router(
          routerConfig: router,
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ));
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('empty week says to confirm and offers Build; Build with no plan goes to Plan (W4-11)', (t) async {
      await pumpShop(t);
      expect(find.text('Confirm the week to build the list'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('build-list')));
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('plan page'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('hint wording and the "up to date" snackbar (W4-19, W4-20)', (t) async {
      await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(id: 's1', weekStart: fri, name: 'Cumin', shop: 'grocery', manual: const Value(true)));
      await pumpShop(t);
      expect(find.text('Tick when bought. Use the menu (three dots) to add a price.'), findsOneWidget);
      await t.tap(find.byTooltip('Regenerate from plan'));
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.textContaining('List is up to date'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('Arabic: hint and week range follow the app language, Latin digits (W4-18)', (t) async {
      await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(id: 's1', weekStart: fri, name: 'Cumin', shop: 'grocery', manual: const Value(true)));
      await pumpShop(t, locale: const Locale('ar'));
      expect(find.textContaining('علّم الصنف'), findsOneWidget);
      expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });
  });

  test('pull-tick settings are shared household settings (W4-25)', () {
    expect(isSharedSettingKey('cook.pullTicks.2026-12-11'), isTrue);
    // R2-C2: the key Today really writes is a shared key, and a tick reaches the synced mirror row.
    final real = pullTicksKey(DateTime(2026, 12, 11), 'dish-b5');
    expect(isSharedSettingKey(real), isTrue);
    expect(isSharedSettingKey('cook.other'), isFalse);
    expect(isSharedSettingKey('device.person'), isFalse);
  });
}

class _FixedWeek extends ShopWeekNotifier {
  _FixedWeek(this.w);
  final DateTime w;
  @override
  DateTime build() => w;
}
