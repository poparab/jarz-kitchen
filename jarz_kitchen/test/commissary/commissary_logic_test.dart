import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/commissary/commissary_logic.dart';
import 'package:jarz_kitchen/features/commissary/commissary_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';

Ingredient _ing(
  String id,
  String name, {
  String? ar,
  String shop = 'grocery',
  String unit = 'g',
  String cat = 'produce',
  double? gpp,
  List<String> flags = const [],
}) =>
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
      flagsJson: encodeList(flags),
    );

Dish _dish(
  String id,
  String name, {
  String? nameAr,
  String? protein,
  String status = 'active',
  bool deleted = false,
  int? activeMin = 15,
  int? totalMin,
  String? splitNote,
  List<IngredientLine> lines = const [],
  List<DishComponentRef> comps = const [],
  List<PrepTask> tasks = const [],
  FreezerInfo freezer = const FreezerInfo(),
  List<String> tags = const [],
}) =>
    Dish(
      id: id,
      updatedAt: DateTime(2026),
      deleted: deleted,
      name: name,
      nameAr: nameAr,
      mealType: 'dinner',
      proteinType: protein,
      heat: 2,
      difficulty: 'easy',
      activeMin: activeMin,
      totalMin: totalMin,
      status: status,
      source: 'manual',
      componentsJson: encodeList(comps),
      ingredientsJson: encodeList(lines),
      stepsJson: '[]',
      prepTasksJson: encodeList(tasks),
      freezerJson: '{"freezable":${freezer.freezable},"acidAtThaw":${freezer.acidAtThaw}'
          '${freezer.labelNote != null ? ',"labelNote":"${freezer.labelNote}"' : ''}}',
      safetyJson: '{}',
      splitNote: splitNote,
      tagsJson: encodeList(tags),
    );

Component _comp(
  String id,
  String name, {
  String? nameAr,
  String role = 'marinade',
  bool deleted = false,
  bool freezable = false,
  int? keepsDays,
  int? freezerDays,
  double? yieldQty = 100,
  String? yieldUnit = 'g',
  List<IngredientLine> lines = const [],
  List<IngredientLine> finish = const [],
  ComponentPrep prep = const ComponentPrep(),
}) =>
    Component(
      id: id,
      updatedAt: DateTime(2026),
      deleted: deleted,
      name: name,
      nameAr: nameAr,
      role: role,
      ingredientsJson: encodeList(lines),
      stepsJson: '[]',
      keepsDays: keepsDays,
      freezable: freezable,
      heat: 1,
      freezerDays: freezerDays,
      yieldQty: yieldQty,
      yieldUnit: yieldUnit,
      finishJson: encodeList(finish),
      prepJson: '{"activeMin":${prep.activeMin},"passiveMin":${prep.passiveMin}}',
    );

PantryStock _pantry(String name, {String? ingId, double? qty, String? unit}) => PantryStock(
      id: 'ps-$name',
      updatedAt: DateTime(2026),
      deleted: false,
      ingredientId: ingId,
      name: name,
      location: 'pantry',
      qty: qty,
      unit: unit,
    );

void main() {
  group('wave filtering', () {
    test('labels and subtitles are populated in EN and AR for all 4 waves', () {
      for (final w in CommissaryWave.values) {
        expect(w.label(false), isNotEmpty);
        expect(w.label(true), isNotEmpty);
        expect(w.subtitle(false), isNotEmpty);
        expect(w.subtitle(true), isNotEmpty);
      }
    });

    test('dishMatchesWave filters protein types, deleted, and dropped dishes', () {
      final beef = _dish('d-beef', 'Kofta', protein: 'beef');
      final lamb = _dish('d-lamb', 'Lamb chops', protein: 'lamb');
      final chicken = _dish('d-chk', 'Shish tawook', protein: 'chicken');
      final fish = _dish('d-fish', 'Sea bream', protein: 'fish');
      final shrimp = _dish('d-shrimp', 'Grilled shrimp', protein: 'shrimp');
      final seafood = _dish('d-sea', 'Seafood soup', protein: 'seafood');
      final dropped = _dish('d-drop', 'Dropped beef', protein: 'beef', status: 'drop');
      final deleted = _dish('d-del', 'Deleted chicken', protein: 'chicken', deleted: true);

      expect(dishMatchesWave(beef, CommissaryWave.redMeat), isTrue);
      expect(dishMatchesWave(lamb, CommissaryWave.redMeat), isTrue);
      expect(dishMatchesWave(chicken, CommissaryWave.redMeat), isFalse);
      expect(dishMatchesWave(dropped, CommissaryWave.redMeat), isFalse);

      expect(dishMatchesWave(chicken, CommissaryWave.chicken), isTrue);
      expect(dishMatchesWave(deleted, CommissaryWave.chicken), isFalse);
      expect(dishMatchesWave(beef, CommissaryWave.chicken), isFalse);

      expect(dishMatchesWave(fish, CommissaryWave.seafood), isTrue);
      expect(dishMatchesWave(shrimp, CommissaryWave.seafood), isTrue);
      expect(dishMatchesWave(seafood, CommissaryWave.seafood), isTrue);
      expect(dishMatchesWave(chicken, CommissaryWave.seafood), isFalse);

      for (final d in [beef, lamb, chicken, fish, shrimp, seafood]) {
        expect(dishMatchesWave(d, CommissaryWave.basesAndButters), isFalse);
      }
    });

    test('componentMatchesWave selects Bases & Butters components only', () {
      final rub = _comp('c-rub', 'Shawarma spice rub', role: 'rub');
      final base = _comp('c-base', 'Bone broth', role: 'base', freezable: true);
      final longSauce = _comp('c-long', 'Chili oil', role: 'sauce', keepsDays: 30);
      final freezableSauce = _comp('c-fz-sauce', 'Herb compound butter', role: 'sauce', freezable: true);
      final shortSalad = _comp('c-salad', 'Salata baladi', role: 'salad', keepsDays: 2, freezable: false);
      final deletedRub = _comp('c-del', 'Old rub', role: 'rub', deleted: true);

      for (final c in [rub, base, longSauce, freezableSauce]) {
        expect(componentMatchesWave(c, CommissaryWave.basesAndButters), isTrue);
        expect(componentMatchesWave(c, CommissaryWave.redMeat), isFalse);
        expect(componentMatchesWave(c, CommissaryWave.chicken), isFalse);
        expect(componentMatchesWave(c, CommissaryWave.seafood), isFalse);
      }
      expect(componentMatchesWave(shortSalad, CommissaryWave.basesAndButters), isFalse);
      expect(componentMatchesWave(deletedRub, CommissaryWave.basesAndButters), isFalse);
    });
  });

  group('classifyMarinadeBatching', () {
    test('dry rub -> dryRubPantry (60 days, pantry)', () {
      final c = _comp('c1', 'Tandoori dry rub', role: 'rub');
      final info = classifyMarinadeBatching(c);
      expect(info.mode, MarinadeBatchMode.dryRubPantry);
      expect(info.location, 'pantry');
      expect(info.shelfDays, 60);
    });

    test('freezable marinade -> freezerBatch (60-90 days, freezer)', () {
      final c = _comp(
        'c2',
        'Shish marinade',
        role: 'marinade',
        freezable: true,
        freezerDays: 90,
        lines: const [
          IngredientLine(name: 'Olive oil', qty: 30, unit: 'ml'),
          IngredientLine(name: 'Lemon juice', qty: 40, unit: 'ml'),
        ],
      );
      final info = classifyMarinadeBatching(c);
      expect(info.mode, MarinadeBatchMode.freezerBatch);
      expect(info.location, 'freezer');
      expect(info.shelfDays, 90);
    });

    test('non-freezable marinade with acid -> atThawAcid', () {
      final c = _comp(
        'c3',
        'Citrus herb marinade',
        role: 'marinade',
        freezable: false,
        keepsDays: 2,
        lines: const [
          IngredientLine(name: 'Lime juice', qty: 45, unit: 'ml'),
          IngredientLine(name: 'Cumin', qty: 5, unit: 'g'),
        ],
      );
      final info = classifyMarinadeBatching(c);
      expect(info.mode, MarinadeBatchMode.atThawAcid);
      expect(info.location, 'fridge');
    });

    test('other pastes cap garlic/oil fridge shelf life at 4 days', () {
      final garlicOil = _comp(
        'c4',
        'Garlic chili paste',
        role: 'sauce',
        freezable: false,
        keepsDays: 10,
        lines: const [
          IngredientLine(name: 'Garlic', qty: 30, unit: 'g'),
          IngredientLine(name: 'Olive oil', qty: 60, unit: 'ml'),
        ],
      );
      final infoGarlic = classifyMarinadeBatching(garlicOil);
      expect(infoGarlic.mode, MarinadeBatchMode.beforeBuyingFridge);
      expect(infoGarlic.location, 'fridge');
      expect(infoGarlic.shelfDays, 4);

      final plainPaste = _comp(
        'c5',
        'Yogurt herb sauce',
        role: 'sauce',
        freezable: false,
        keepsDays: 5,
        lines: const [
          IngredientLine(name: 'Greek yogurt', qty: 200, unit: 'g'),
        ],
      );
      final infoPlain = classifyMarinadeBatching(plainPaste);
      expect(infoPlain.mode, MarinadeBatchMode.beforeBuyingFridge);
      expect(infoPlain.shelfDays, 5);
    });
  });

  group('buildCommissaryPlan & formatting', () {
    final ings = [
      _ing('ing-beef', 'Beef tenderloin', ar: 'فلتو بقري', shop: 'butcher', cat: 'red_meat'),
      _ing('ing-chicken', 'Chicken thigh', ar: 'وراك فراخ', shop: 'chicken_shop', cat: 'poultry'),
      _ing('ing-oil', 'Olive oil', ar: 'زيت زيتون', shop: 'grocery', unit: 'ml', cat: 'oils_fats'),
      _ing('ing-cumin', 'Cumin', ar: 'كمون', shop: 'grocery', unit: 'g', cat: 'spices'),
      _ing('ing-onion', 'Onion', ar: 'بصل', shop: 'grocery', unit: 'g', cat: 'produce', gpp: 150),
      _ing('ing-lemon-juice', 'Lemon juice', ar: 'عصير ليمون', shop: 'grocery', unit: 'ml', cat: 'produce'),
      _ing('ing-lemongrass', 'Lemongrass', ar: 'عشب الليمون', shop: 'grocery', unit: 'g', cat: 'herbs'),
      _ing('ing-water', 'Water', ar: 'مية', shop: 'grocery', unit: 'ml', flags: ['always_there']),
    ];

    test('scales dish bags, expands assembly marinade/rub without salad, holds back acid, subtracts pantry', () {
      final marinade = _comp(
        'cmp-mar',
        'Bulgogi marinade',
        role: 'marinade',
        freezable: true,
        yieldQty: 200,
        yieldUnit: 'g',
        lines: const [
          IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 2, unit: 'tbsp'), // 30 ml
          IngredientLine(ingredientId: 'ing-lemon-juice', name: 'Lemon juice', qty: 40, unit: 'ml'),
          IngredientLine(ingredientId: 'ing-lemongrass', name: 'Lemongrass', qty: 20, unit: 'g'),
          IngredientLine(ingredientId: 'ing-water', name: 'Water', qty: 100, unit: 'ml'),
        ],
      );
      final salad = _comp(
        'cmp-salad',
        'Salata baladi',
        role: 'salad',
        yieldQty: 300,
        yieldUnit: 'g',
        lines: const [
          IngredientLine(ingredientId: 'ing-onion', name: 'Onion', qty: 100, unit: 'g'),
        ],
      );

      final assemblyBeef = _dish(
        'd-bulgogi',
        'Bulgogi beef',
        nameAr: 'لحمة بولجوجي',
        protein: 'beef',
        activeMin: 20,
        totalMin: 35,
        splitNote: '500 g him / 250 g her',
        tags: const ['assembly'],
        freezer: const FreezerInfo(freezable: true, acidAtThaw: true, labelNote: 'Add lemon at thaw'),
        lines: const [
          IngredientLine(ingredientId: 'ing-beef', name: 'Beef tenderloin', qty: 750, unit: 'g'),
          IngredientLine(ingredientId: 'ing-onion', name: 'Onion', qty: 1, unit: 'pc'), // 150 g
        ],
        comps: const [
          DishComponentRef(role: 'marinade', componentId: 'cmp-mar', qty: 100, unit: 'g'), // 0.5x yield
          DishComponentRef(role: 'salad', componentId: 'cmp-salad', qty: 300, unit: 'g'),
        ],
      );

      final packedOn = DateTime(2026, 12, 11);
      final plan = buildCommissaryPlan(
        wave: CommissaryWave.redMeat,
        dishBagCounts: {'d-bulgogi': 2},
        componentBatchCounts: const {},
        dishes: {'d-bulgogi': assemblyBeef},
        components: {'cmp-mar': marinade, 'cmp-salad': salad},
        ingredients: ings,
        pantry: [
          _pantry('Beef tenderloin', ingId: 'ing-beef', qty: 0.5, unit: 'kg'), // 500 g in pantry
        ],
        packedOn: packedOn,
      );

      expect(plan.totalBags, 2);
      expect(plan.prepItems.length, 1);
      final item = plan.prepItems.single;
      expect(item.bagSpec, isNotNull);
      expect(item.bagSpec!.cookDay, isNull);
      expect(item.bagSpec!.location, 'freezer');
      expect(item.bagSpec!.status, 'frozen');
      expect(item.bagSpec!.useBy, DateTime(2026, 12, 11 + freezerShelfDays));
      expect(item.activeMin, 26); // 20 * (1 + 0.3 * (2 - 1)) = 26
      expect(item.passiveMin, 15);

      // Beef: 2 * 750 = 1500 g - 500 g pantry = 1000 g
      final beefNeed = plan.needs.firstWhere((n) => n.ingredientId == 'ing-beef');
      expect(beefNeed.qty, 1000);
      expect(beefNeed.shop, 'butcher');

      // Onion: only dish's own 2 * 1 pc = 300 g (salad component NOT pulled)
      final onionNeed = plan.needs.firstWhere((n) => n.ingredientId == 'ing-onion');
      expect(onionNeed.qty, 300);

      // Olive oil: 2 tbsp (30 ml) * 0.5 scale * 2 bags = 30 ml
      final oilNeed = plan.needs.firstWhere((n) => n.ingredientId == 'ing-oil');
      expect(oilNeed.qty, 30);

      // Lemongrass is NOT acid, so it stays in needs: 20 g * 0.5 * 2 = 20 g -> rounded to 50 g by roundNeed (herbs)
      final lgNeed = plan.needs.firstWhere((n) => n.ingredientId == 'ing-lemongrass');
      expect(lgNeed.qty, 50);

      // Water is always_there -> excluded
      expect(plan.needs.any((n) => n.ingredientId == 'ing-water'), isFalse);

      // Lemon juice held back into atThawChecklist: 40 ml * 0.5 * 2 = 40 ml
      expect(plan.needs.any((n) => n.ingredientId == 'ing-lemon-juice'), isFalse);
      expect(plan.atThawChecklist.length, 1);
      expect(plan.atThawChecklist.single.ingredientId, 'ing-lemon-juice');
      expect(plan.atThawChecklist.single.qty, 40);

      // Sorted by shopKeys: butcher before grocery
      expect(plan.needs.first.shop, 'butcher');

      // Formatting EN & AR
      final enText = formatCommissaryShopText(plan, arabic: false);
      expect(enText, contains('Monthly Commissary — Red Meat'));
      expect(enText, contains('Butcher'));
      expect(enText, contains('Add at thaw'));
      expect(enText, contains('Lemon juice'));

      final arText = formatCommissaryShopText(plan, arabic: true);
      expect(arText, contains('التجهيز الشهري — اللحوم الحمراء'));
      expect(arText, contains('الجزار'));
      expect(arText, contains('يُضاف عند فك التجميد'));
    });

    test('componentBatchCounts builds Bases & Butters plan and subtracts pantry', () {
      final rub = _comp(
        'cmp-rub',
        'Shawarma rub',
        nameAr: 'بهارات شاورما',
        role: 'rub',
        yieldQty: 80,
        yieldUnit: 'g',
        lines: const [
          IngredientLine(ingredientId: 'ing-cumin', name: 'Cumin', qty: 30, unit: 'g'),
        ],
        prep: const ComponentPrep(activeMin: 8, passiveMin: 0),
      );
      final mar = _comp(
        'cmp-mar2',
        'Lemon garlic marinade',
        role: 'marinade',
        freezable: true,
        yieldQty: 150,
        yieldUnit: 'ml',
        lines: const [
          IngredientLine(ingredientId: 'ing-oil', name: 'Olive oil', qty: 50, unit: 'ml'),
          IngredientLine(ingredientId: 'ing-lemon-juice', name: 'Lemon juice', qty: 50, unit: 'ml'),
        ],
        prep: const ComponentPrep(activeMin: 5, passiveMin: 10),
      );

      final plan = buildCommissaryPlan(
        wave: CommissaryWave.basesAndButters,
        dishBagCounts: const {},
        componentBatchCounts: {'cmp-rub': 2, 'cmp-mar2': 1},
        dishes: const {},
        components: {'cmp-rub': rub, 'cmp-mar2': mar},
        ingredients: ings,
        pantry: [_pantry('Cumin', ingId: 'ing-cumin', qty: 20, unit: 'g')],
      );

      expect(plan.totalComponentBatches, 3);
      expect(plan.prepItems.length, 2);
      expect(plan.needs.firstWhere((n) => n.ingredientId == 'ing-cumin').qty, 40); // 60 - 20
      expect(plan.needs.firstWhere((n) => n.ingredientId == 'ing-oil').qty, 50);
      expect(plan.atThawChecklist.single.qty, 50);
    });
  });

  group('database repository & providers', () {
    late AppDatabase db;
    late CommissaryRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = CommissaryRepository(db);
    });

    tearDown(() => db.close());

    test('wave selection persists per wave in Settings', () async {
      expect((await repo.loadWaveSelection(CommissaryWave.chicken)).dishes, isEmpty);
      await repo.saveWaveSelection(
        CommissaryWave.chicken,
        const WaveSelection(dishes: {'d1': 3, 'd2': 0}, components: {'c1': 2}),
      );
      final loaded = await repo.loadWaveSelection(CommissaryWave.chicken);
      expect(loaded.dishes, {'d1': 3});
      expect(loaded.components, {'c1': 2});
      final raw = await getSetting(db, 'commissary.wave.chicken');
      expect(raw, isNotNull);
    });

    test('packDishBag inserts unassigned frozen FreezerBag and updates stock providers', () async {
      final d = _dish(
        'd-shish',
        'Shish tawook',
        protein: 'chicken',
        splitNote: '500 g him / 250 g her',
        freezer: const FreezerInfo(freezable: true, acidAtThaw: true, labelNote: 'Add lemon juice at thaw'),
      );
      final packedOn = DateTime(2026, 12, 11);

      final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
      addTearDown(container.dispose);
      final countSub = container.listen(commissaryStockCountProvider, (_, _) {});
      final byDishSub = container.listen(commissaryStockByDishProvider, (_, _) {});

      final bagId = await repo.packDishBag(d, packedOn: packedOn);
      // Also insert a planned dinner bag (with cookDay) and an emergency buffer bag; neither should be counted.
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
            id: 'planned-bag',
            dishId: const Value('d-shish'),
            label: 'Planned bag',
            cookDay: Value(DateTime(2026, 12, 15)),
            packedOn: packedOn,
            location: const Value('freezer'),
            status: const Value('frozen'),
            emergencyBuffer: const Value(false),
          ));
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
            id: 'buffer-bag',
            dishId: const Value('d-shish'),
            label: 'Buffer bag',
            packedOn: packedOn,
            location: const Value('freezer'),
            status: const Value('frozen'),
            emergencyBuffer: const Value(true),
          ));

      await Future<void>.delayed(const Duration(milliseconds: 50));

      final rows = await db.select(db.freezerBags).get();
      final bag = rows.firstWhere((b) => b.id == bagId);
      expect(bag.dishId, 'd-shish');
      expect(bag.cookDay, isNull);
      expect(bag.emergencyBuffer, isFalse);
      expect(bag.location, 'freezer');
      expect(bag.status, 'frozen');
      expect(bag.useBy, DateTime(2026, 12, 11 + freezerShelfDays));
      expect(bag.atThaw, 'Add lemon juice at thaw');
      expect(bag.label, contains('Chicken'));
      expect(bag.label, contains('Shish tawook'));
      expect(bag.label, contains('500 g him / 250 g her'));

      expect(countSub.read().value, 1);
      expect(byDishSub.read().value, {'d-shish': 1});
    });

    test('packComponentBatch inserts active PrepBatch with correct location and useBy', () async {
      final frozenBase = _comp(
        'cmp-broth',
        'Chicken bone broth',
        role: 'base',
        freezable: true,
        freezerDays: 60,
        yieldQty: 500,
        yieldUnit: 'ml',
      );
      final pantryRub = _comp(
        'cmp-rub',
        'Kofta spice mix',
        role: 'rub',
        freezable: false,
        keepsDays: 45,
        yieldQty: 50,
        yieldUnit: 'g',
      );

      final madeOn = DateTime(2026, 12, 11);
      final brothId = await repo.packComponentBatch(frozenBase, batches: 3, madeOn: madeOn);
      final rubId = await repo.packComponentBatch(pantryRub, batches: 2, madeOn: madeOn);

      final rows = await db.select(db.prepBatches).get();
      final broth = rows.firstWhere((b) => b.id == brothId);
      expect(broth.componentId, 'cmp-broth');
      expect(broth.qty, 1500);
      expect(broth.qtyLeft, 1500);
      expect(broth.unit, 'ml');
      expect(broth.location, 'freezer');
      expect(broth.status, 'active');
      expect(broth.useBy, DateTime(2026, 12, 11 + 60));

      final rub = rows.firstWhere((b) => b.id == rubId);
      expect(rub.qty, 100);
      expect(rub.qtyLeft, 100);
      expect(rub.unit, 'g');
      expect(rub.location, 'fridge');
      expect(rub.useBy, DateTime(2026, 12, 11 + 45));
    });
  });

  group('session time, braise wave and month plan', () {
    PrepTask t(String id, String kind, int min, {String when = 'friday'}) =>
        PrepTask(id: id, title: id, kind: kind, minutes: min, when: when);

    test('time comes from prep tasks, not eat-day activeMin', () {
      final d = _dish('d1', 'Chicken shish', protein: 'chicken', activeMin: 12, tasks: [
        t('trim', 'hands', 6),
        t('rest', 'passive', 30),
        t('thaw', 'hands', 2, when: 'day_before'),
        t('cook', 'hands', 10, when: 'cook_day'),
      ]);
      expect(dishSessionMinutes(d, 1), (6, 30));
      final (a3, _) = dishSessionMinutes(d, 4);
      expect(a3, greaterThan(6));
      expect(a3, lessThan(24)); // sub-linear batching, not 4 x 6
    });

    test('braise gets hands-on floor and its pot time as passive; wave is separate from red meat', () {
      final b = _dish('b1', 'Beef braise', protein: 'beef', activeMin: 12, totalMin: 200, tags: const ['braise'], tasks: [
        t('pot', 'burner', 150),
      ]);
      expect(isBraiseDish(b), isTrue);
      expect(dishSessionMinutes(b, 1), (braiseHandsOnMin, 150));
      expect(dishMatchesWave(b, CommissaryWave.braise), isTrue);
      expect(dishMatchesWave(b, CommissaryWave.redMeat), isFalse);
      final raw = _dish('r1', 'Steak', protein: 'beef');
      expect(dishMatchesWave(raw, CommissaryWave.braise), isFalse);
    });

    test('dishes without prep tasks keep the legacy estimate', () {
      final d = _dish('d2', 'Plain', protein: 'chicken', activeMin: 20, totalMin: 35);
      expect(dishSessionMinutes(d, 1), (20, 15));
    });

    test('session budget overlaps braise passive time and flags over-budget', () {
      CommissaryPlan plan(CommissaryWave w, int active, {List<CommissaryPrepItem> items = const []}) => CommissaryPlan(
            wave: w,
            needs: const [],
            prepItems: items,
            atThawChecklist: const [],
            totalBags: 0,
            totalComponentBatches: 0,
            totalActiveMin: active,
            totalPassiveMin: items.fold(0, (a, i) => a + i.passiveMin),
          );
      final braiseItem = CommissaryPrepItem(
          id: 'b', isComponent: false, name: 'b', count: 2, storageLocation: 'freezer', shelfDays: 90, activeMin: 30, passiveMin: 150, braise: true);
      final ok = buildSessionBudget([
        plan(CommissaryWave.braise, 30, items: [braiseItem]),
        plan(CommissaryWave.redMeat, 50),
        plan(CommissaryWave.chicken, 60),
      ]);
      expect(ok.activeMin, 140);
      expect(ok.wallMin, 180); // 30 + 150 braise pot runs under the other work
      expect(ok.withinTarget, isTrue);
      expect(ok.order.map((e) => e.$1).toList(), [CommissaryWave.braise, CommissaryWave.redMeat, CommissaryWave.chicken]);
      final over = buildSessionBudget([plan(CommissaryWave.chicken, 200), plan(CommissaryWave.seafood, 60)]);
      expect(over.wallMin, 260);
      expect(over.withinTarget, isFalse);
    });

    test('month plan counts stocked vs planned per protein against the quota', () {
      final dishes = {
        'c1': _dish('c1', 'C', protein: 'chicken'),
        'b1': _dish('b1', 'B', protein: 'lamb', tags: const ['braise']),
        'f1': _dish('f1', 'F', protein: 'fish'),
        's1': _dish('s1', 'S', protein: 'shrimp'),
      };
      final m = buildMonthPlan(
        dishes: dishes,
        stockByDish: {'c1': 5, 'b1': 2},
        plannedByDish: {'c1': 4, 'b1': 1, 'f1': 2, 's1': 1},
      );
      expect(m.quota, monthDinnerQuota);
      final chicken = m.rows.firstWhere((r) => r.protein == MonthProtein.chicken);
      expect((chicken.stocked, chicken.planned, chicken.remaining), (5, 4, 3));
      final red = m.rows.firstWhere((r) => r.protein == MonthProtein.redMeat);
      expect((red.stocked, red.planned, red.braises, red.remaining), (2, 1, 3, 5));
      expect(m.rows.firstWhere((r) => r.protein == MonthProtein.fish).remaining, 2);
      expect(MonthProtein.fish.freshWeeklyOk, isTrue);
    });

    test('shakshouka base and butter coins are Bases & Butters staples', () {
      final shak = _comp('cmp-shakshuka-base', 'Shakshouka base', role: 'sauce', freezable: true);
      final coins = _comp('cmp-saffron-butter', 'Saffron butter', role: 'sauce', freezable: false);
      expect(componentMatchesWave(shak, CommissaryWave.basesAndButters), isTrue);
      expect(componentMatchesWave(coins, CommissaryWave.basesAndButters), isTrue);
    });
  });

  group('seafood toggle, split tip, stock totals', () {
    test('month plan without seafood drops the fish/shrimp rows and shows 8 weekly-fresh dinners', () {
      final m = buildMonthPlan(dishes: const {}, stockByDish: const {}, plannedByDish: const {}, includeSeafood: false);
      expect(m.rows.map((r) => r.protein), [MonthProtein.chicken, MonthProtein.redMeat]);
      expect(m.quota, 20);
      expect(m.seafoodWeeklyFresh, 8);
      final all = buildMonthPlan(dishes: const {}, stockByDish: const {}, plannedByDish: const {});
      expect(all.quota, 28);
      expect(all.seafoodWeeklyFresh, 0);
    });

    CommissaryPlan plan(CommissaryWave w, int active) => CommissaryPlan(
          wave: w, needs: const [], prepItems: const [], atThawChecklist: const [],
          totalBags: 0, totalComponentBatches: 0, totalActiveMin: active, totalPassiveMin: 0);

    test('split tip only past 4 h, braises + red meat first', () {
      expect(proposeSessionSplit([plan(CommissaryWave.chicken, 100), plan(CommissaryWave.redMeat, 100)]), isNull);
      final s = proposeSessionSplit([
        plan(CommissaryWave.braise, 60),
        plan(CommissaryWave.redMeat, 60),
        plan(CommissaryWave.seafood, 40),
        plan(CommissaryWave.chicken, 70),
        plan(CommissaryWave.basesAndButters, 50),
      ])!;
      expect(s[0].waves, [CommissaryWave.braise, CommissaryWave.redMeat]);
      expect(s[1].waves, [CommissaryWave.chicken, CommissaryWave.seafood, CommissaryWave.basesAndButters]);
      expect(s[0].budget.wallMin, 120);
      expect(s[1].budget.wallMin, 160);
    });

    test('one definition of dinners stocked: frozen dish bags only; jars are separate', () {
      FreezerBag bag(String id, {String? dish, String status = 'frozen', String loc = 'freezer'}) => FreezerBag(
            id: id, updatedAt: DateTime(2026), deleted: false, dishId: dish, label: id, packedOn: DateTime(2026),
            location: loc, status: status, emergencyBuffer: false);
      final t = stockTotals([bag('a', dish: 'd'), bag('b', dish: 'd'), bag('c', dish: 'd', status: 'thawing', loc: 'fridge'), bag('e'), bag('u', dish: 'd', status: 'used')], 3);
      expect(t.dinnerBags, 2);
      expect(t.thawing, 1);
      expect(t.otherBags, 1);
      expect(t.jars, 3);
      expect(t.total, 7);
    });

    test('post-prep state: weekly fridge jars are not freezer stock, only frozen bases count', () {
      FreezerBag bag(String id, {String? dish, String status = 'frozen', String loc = 'freezer'}) => FreezerBag(
            id: id, updatedAt: DateTime(2026), deleted: false, dishId: dish, label: id, packedOn: DateTime(2026),
            location: loc, status: status, emergencyBuffer: false);
      // 21 frozen dinners + 1 thawing; 3 frozen bases; the 16 weekly fridge jars are passed as zero (filtered by location).
      final bags = [for (var i = 0; i < 21; i++) bag('f$i', dish: 'd'), bag('t', dish: 'd', status: 'thawing', loc: 'fridge')];
      final t = stockTotals(bags, 3);
      expect([t.dinnerBags, t.thawing, t.otherBags, t.jars, t.total], [21, 1, 0, 3, 25]);
    });

    test('batching a wave saves hands-on time (shared setup), braises excluded', () {
      CommissaryPrepItem item(int a, {bool braise = false}) =>
          CommissaryPrepItem(id: 'i$a', isComponent: false, name: 'x', count: 1, storageLocation: 'freezer', shelfDays: 90, activeMin: a, passiveMin: 0, braise: braise);
      final p = CommissaryPlan(
          wave: CommissaryWave.chicken, needs: const [], prepItems: [item(40), item(20), item(20)], atThawChecklist: const [],
          totalBags: 3, totalComponentBatches: 0, totalActiveMin: 80, totalPassiveMin: 0);
      final b = buildSessionBudget([p]);
      expect(b.batchSavedMin, 6); // 15% of 40
      expect(b.activeMin, 74);
    });
  });
}
