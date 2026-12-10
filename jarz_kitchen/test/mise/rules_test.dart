import 'dart:math';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/plates.dart';
import 'package:jarz_kitchen/features/planner/rules/breakfast_rules.dart';
import 'package:jarz_kitchen/features/planner/rules/house_sauces.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

import 'fixtures.dart';

Ingredient ing(String id, String name, {String shop = 'grocery', String cat = 'produce'}) => Ingredient(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      nameEn: name,
      category: cat,
      defaultShop: shop,
      unit: 'g',
      approved: true,
      flagsJson: '[]',
    );

void main() {
  group('models', () {
    test('component ref keeps qty, unit, notes and flags; old refs stay valid', () {
      final r = DishComponentRef.fromJson({'role': 'sauce', 'componentId': 'c', 'qty': 80, 'unit': 'g', 'note': 'n', 'noteAr': 'ن', 'himOnly': true, 'optional': true});
      expect(r.qty, 80);
      expect(r.himOnly && r.optional, isTrue);
      final back = DishComponentRef.fromJson(r.toJson());
      expect(back.noteAr, 'ن');
      final old = DishComponentRef.fromJson({'role': 'side', 'componentId': 'x'});
      expect(old.qty, isNull);
      expect(old.toJson(), {'role': 'side', 'componentId': 'x'});
    });

    test('service card parses pull / fire / finish and breakfast keys', () {
      final c = ServiceCard.parse(jsonEncode({
        'activeMin': 3,
        'mode': 'set_and_forget',
        'appliance': 'air_fryer',
        'waitMin': 9,
        'nightBefore': [
          {'text': 'Move burritos to the fridge', 'textAr': 'انقل'}
        ],
        'pull': [
          {'componentId': 'c1', 'text': 'Sauce', 'textAr': 'صوص'}
        ],
        'fire': [
          {'atMin': 4, 'text': 'b', 'minutes': 10, 'timerLabel': 'Chicken', 'tempC': 74},
          {'atMin': 0, 'text': 'a'}
        ],
        'finish': [
          {'text': 'Herbs'}
        ],
        'herNote': 'x',
      }));
      expect(c.isEmpty, isFalse);
      expect(c.fire.first.text, 'a'); // sorted by atMin
      expect(c.fire.last.tempC, 74);
      expect(c.pull.single.componentId, 'c1');
      expect(c.nightBefore.single.of(true), 'انقل');
      expect(c.appliance, 'air_fryer');
      expect(c.waitMin, 9);
      expect(ServiceCard.parse(null).isEmpty, isTrue);
      expect(ServiceCard.parse('{}').isEmpty, isTrue);
      expect(ServiceCard.parse('garbage').isEmpty, isTrue);
    });

    test('steps may be strings or objects', () {
      expect(decodeStrings('["a",{"text":"b","textAr":"ب"}]'), ['a', 'b']);
      final bi = decodeBiTexts('["a",{"text":"b","textAr":"ب"}]');
      expect(bi.first.of(true), 'a'); // no Arabic -> English
      expect(bi.last.of(true), 'ب');
    });

    test('component prep defaults', () {
      final p = ComponentPrep.parse('{}');
      expect(p.activeMin, 10);
      expect(p.resource, 'hands');
      expect(ComponentPrep.parse(null).who, 'either');
    });
  });

  group('shopping for assemblies', () {
    final chicken = ing('ing-chk', 'Chicken thigh', shop: 'chicken_shop', cat: 'poultry');
    final garlic = ing('ing-garlic', 'Garlic');

    test('own lines + component lines once; component refs are not expanded', () {
      final d = dishFx('asm', tags: ['assembly'], protein: 'chicken', lines: const [
        IngredientLine(ingredientId: 'ing-chk', name: 'Chicken thigh', qty: 750, unit: 'g'),
      ], comps: const [
        DishComponentRef(role: 'sauce', componentId: 'cmp-a', qty: 100, unit: 'g'),
      ]);
      final comp = Component(
        id: 'cmp-a',
        updatedAt: DateTime(2026),
        deleted: false,
        name: 'a',
        role: 'sauce',
        ingredientsJson: encodeList(const [IngredientLine(ingredientId: 'ing-garlic', name: 'Garlic', qty: 40, unit: 'g')]),
        stepsJson: '[]',
        freezable: false,
        heat: 0,
      );
      final r = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [entryFx('e1', dayAt(0), 'asm')],
        dishes: {'asm': d},
        components: {'cmp-a': comp},
        ingredients: [chicken, garlic],
        componentLines: const [IngredientLine(ingredientId: 'ing-garlic', name: 'Garlic', qty: 46, unit: 'g')],
      ));
      final byName = {for (final n in r.needs) n.name: n};
      expect(byName['Chicken thigh']!.qty, 750);
      expect(byName['Garlic']!.qty, 50); // 46 g once (not 46 + 40), rounded to the 50 g step
    });

    test('an assembly dish with no own lines adds nothing from its refs', () {
      final d = dishFx('asm', tags: ['assembly'], comps: const [DishComponentRef(role: 'sauce', componentId: 'cmp-a')]);
      expect(expandDishLines(d, const {}), isEmpty);
    });

    test('pantry stock is subtracted from component lines too', () {
      final d = dishFx('asm', tags: ['assembly']);
      final r = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [entryFx('e1', dayAt(0), 'asm')],
        dishes: {'asm': d},
        ingredients: [garlic],
        componentLines: const [IngredientLine(ingredientId: 'ing-garlic', name: 'Garlic', qty: 40, unit: 'g')],
        pantry: [
          PantryStock(id: 'p', updatedAt: DateTime(2026), deleted: false, ingredientId: 'ing-garlic', name: 'Garlic', location: 'pantry', qty: 100, unit: 'g')
        ],
      ));
      expect(r.needs, isEmpty);
    });

    test('reheat lunch adds a third of the dish, in the week of the cook day', () {
      final d = dishFx('soup', tags: ['assembly', 'reheat_ok'], lines: const [
        IngredientLine(ingredientId: 'ing-chk', name: 'Chicken thigh', qty: 750, unit: 'g'),
      ]);
      final r = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [
          entryFx('e1', dayAt(1), 'soup'),
          entryFx('e2', dayAt(2), 'soup', slot: 'lunch', note: 'reheat'),
        ],
        dishes: {'soup': d},
        ingredients: [chicken],
      ));
      expect(r.needs.single.qty, 1000); // 750 x 4/3
      // a Thursday dinner's reheat lunch lands on next Friday but counts for this week
      final r2 = generateNeeds(ShoppingInputs(
        weekStart: fri,
        entries: [
          entryFx('e1', dayAt(6), 'soup'),
          entryFx('e2', dayAt(7), 'soup', slot: 'lunch', note: 'reheat'),
        ],
        dishes: {'soup': d},
        ingredients: [chicken],
      ));
      expect(r2.needs.single.qty, 1000);
    });

    test('non-assembly dish keeps the old path (components only when no own lines)', () {
      final d = dishFx('old', comps: const [DishComponentRef(role: 'sauce', componentId: 'cmp-a')]);
      final comp = Component(
        id: 'cmp-a',
        updatedAt: DateTime(2026),
        deleted: false,
        name: 'a',
        role: 'sauce',
        ingredientsJson: encodeList(const [IngredientLine(name: 'Garlic', qty: 40, unit: 'g')]),
        stepsJson: '[]',
        freezable: false,
        heat: 0,
      );
      expect(expandDishLines(d, {'cmp-a': comp}).single.name, 'Garlic');
    });
  });

  group('house sauces', () {
    test('picker covers the most dinners first, then fills; deterministic', () {
      final dishes = [
        const HouseDish('d1', ['s1', 's4']),
        const HouseDish('d2', ['s1']),
        const HouseDish('d3', ['s1', 's2']),
        const HouseDish('d4', ['s2', 's3']),
        const HouseDish('d5', ['s5', 'p1']),
        const HouseDish('d6', ['p1', 'p2']),
        const HouseDish('d7', ['p2']),
      ];
      final sauces = {'s1', 's2', 's3', 's4', 's5'};
      final extras = {'p1', 'p2'};
      final set = pickHouseSet(dishes: dishes, sauceIds: sauces, extraIds: extras, sauces: 3, extras: 1);
      expect(set, ['s1', 's2', 's5', 'p2']);
      expect(pickHouseSet(dishes: dishes, sauceIds: sauces, extraIds: extras, sauces: 3, extras: 1), set);
      expect(pickHouseSet(dishes: const [], sauceIds: sauces, extraIds: extras), isEmpty);
    });

    test('bonus is 0.35 per matching component, max three', () {
      expect(houseBonus(['a', 'b'], {'a'}), closeTo(0.35, 1e-9));
      expect(houseBonus(['a', 'b', 'c', 'd'], {'a', 'b', 'c', 'd'}), closeTo(1.05, 1e-9));
      expect(houseBonus(['a'], {}), 0);
    });

    test('settings key per week', () {
      expect(houseKey(DateTime(2026, 12, 4)), 'plan.house.2026-12-04');
    });
  });

  group('breakfast rules', () {
    test('egg detection by ids, names and tags; optional him-only egg does not count', () {
      expect(hasEggs(dishFx('a', mealType: 'breakfast', lines: const [IngredientLine(ingredientId: 'ing-egg', name: 'Egg', qty: 2, unit: 'pc')])), isTrue);
      expect(hasEggs(dishFx('a', mealType: 'breakfast', tags: ['eggs'])), isTrue);
      expect(hasEggs(dishFx('a', mealType: 'breakfast', lines: const [IngredientLine(name: 'Eggplant', qty: 100, unit: 'g')])), isFalse);
      expect(hasEggs(dishFx('a', mealType: 'breakfast', lines: const [IngredientLine(name: 'Boiled egg', note: 'optional, him only', qty: 2, unit: 'pc')])), isFalse);
    });

    test('appliances: a missing one rules the dish out', () {
      final card = ServiceCard.parse('{"appliance":"air_fryer","pull":[{"text":"x"}]}');
      expect(applianceAvailable(card, {'microwave'}), isFalse);
      expect(applianceAvailable(card, allAppliances.toSet()), isTrue);
      expect(applianceAvailable(ServiceCard.parse('{"appliance":"none"}'), <String>{}), isTrue);
      expect(parseAppliances(null), allAppliances.toSet());
      expect(parseAppliances('["toaster"]'), {'toaster'});
    });

    test('allowedBreakfasts drops eggs, him-only and missing-appliance dishes', () {
      final all = [
        dishFx('ok', mealType: 'breakfast', tags: ['breakfast_v2']),
        dishFx('egg', mealType: 'breakfast', tags: ['eggs']),
        dishFx('him', mealType: 'breakfast', tags: ['him_only']),
        dishFx('air', mealType: 'breakfast', service: '{"appliance":"air_fryer"}'),
      ];
      final r = allowedBreakfasts(all, appliances: {'microwave'}, limitEggs: true);
      expect(r.map((d) => d.id), ['ok']);
      expect(allowedBreakfasts(all, appliances: {'microwave'}, limitEggs: false).map((d) => d.id), ['ok', 'egg']);
      expect(breakfastFlags([all[1], all[2]], limitEggs: true).length, 2);
    });

    test('novelty budget: weird lowers it, two "again" in a row restore it', () {
      expect(noveltyBudget(1, const []), 1);
      expect(noveltyBudget(1, const ['again', 'weird']), 0);
      expect(noveltyBudget(1, const ['weird', 'again']), 0);
      expect(noveltyBudget(1, const ['weird', 'again', 'again']), 1);
      expect(noveltyBudget(1, const ['weird', 'again', 'ok', 'again']), 0);
      expect(noveltyBudget(2, const ['weird', 'weird', 'weird']), 0);
    });

    test('v2 breakfasts alternate two batches and never repeat on consecutive days', () {
      final bfs = [
        for (final id in ['a', 'b', 'c']) dishFx(id, mealType: 'breakfast', tags: ['breakfast_v2']),
      ];
      final r = chooseWeek(DraftInput(friday: fri, dinners: const [], breakfasts: bfs, triedBreakfastIds: {'a', 'b', 'c'}), seed: 3);
      expect(r.breakfasts.length, 7);
      final ordered = [for (var i = 0; i < 7; i++) r.breakfasts[dayAt(i)]!];
      for (var i = 1; i < 7; i++) {
        expect(ordered[i], isNot(ordered[i - 1]));
      }
      expect(ordered.toSet().length, 2);
    });

    test('first weeks: with fewer than two tried, new breakfasts fill the second batch', () {
      final bfs = [
        for (final id in ['a', 'b', 'c', 'd']) dishFx(id, mealType: 'breakfast', tags: ['breakfast_v2']),
      ];
      for (var seed = 0; seed < 8; seed++) {
        final none = chooseWeek(DraftInput(friday: fri, dinners: const [], breakfasts: bfs), seed: seed);
        expect(none.breakfasts.values.toSet().length, 2);
        final one = chooseWeek(DraftInput(friday: fri, dinners: const [], breakfasts: bfs, triedBreakfastIds: {'a'}, newBreakfastBudget: 0), seed: seed);
        expect(one.breakfasts.values.toSet(), hasLength(2));
        expect(one.breakfasts.values.toSet(), contains('a'));
      }
    });

    group('daily calorie cap', () {
      Person person(String id, int max) => Person(
          id: id, updatedAt: DateTime(2026), deleted: false, name: id, kcalMax: max,
          portionFactor: id == 'him' ? 2 : 1, exclusionsJson: '[]', ttcSafety: id == 'her');

      test('meal caps: each daily max minus the snack reserve; no max, no limit', () {
        final c = mealCaps([person('him', 2200), person('her', 1750)])!;
        expect(c.him, 2000);
        expect(c.her, 1600);
        expect(mealCaps([person('her', 1000)])!.him, double.infinity);
        expect(mealCaps(const []), isNull);
      });

      test('his plate: two portions by default, the service card plate for breakfasts', () {
        final dinner = dishFx('d', kcal: 500);
        expect(himPlate(dinner).kcal, 1000);
        expect(herPlate(dinner).kcal, 500);
        final bf = dishFx('b', mealType: 'breakfast', kcal: 560,
            service: '{"himPlate":{"portions":1,"extraKcal":235,"extraProteinG":15.1}}');
        expect(himPlate(bf).kcal, 795);
        expect(herPlate(bf).kcal, 560);
      });

      List<Dish> menu({bool lightRed = true}) => [
            for (final p in ['chicken', 'fish', 'shrimp']) ...[
              dishFx('$p-heavy', protein: p, kcal: 900),
              dishFx('$p-light1', protein: p, kcal: 420),
              dishFx('$p-light2', protein: p, kcal: 380),
              dishFx('$p-light3', protein: p, kcal: 400),
            ],
            dishFx('red-heavy1', protein: 'lamb', kcal: 1100),
            dishFx('red-heavy2', protein: 'beef', kcal: 950),
            if (lightRed) ...[
              dishFx('red-light1', protein: 'beef', kcal: 410),
              dishFx('red-light2', protein: 'beef', kcal: 400),
            ],
          ];
      const caps = MealCaps(him: 2000, her: 1600); // his plate is two portions here: 1000 per portion
      final bfs = [
        dishFx('bf-burrito', mealType: 'breakfast', tags: ['breakfast_v2'], kcal: 560),
        dishFx('bf-ful', mealType: 'breakfast', tags: ['breakfast_v2'], kcal: 380),
      ];

      test('every day stays within the cap when light dishes exist, rhythm kept', () {
        for (var seed = 0; seed < 12; seed++) {
          final all = menu();
          final kcal = {for (final d in [...all, ...bfs]) d.id: d.kcalPerPortion!};
          final r = chooseWeek(
              DraftInput(friday: fri, dinners: all, breakfasts: bfs, triedBreakfastIds: {'bf-burrito', 'bf-ful'}, caps: caps),
              seed: seed);
          expect(r.dinners.length, 7);
          for (final day in r.dinners.keys) {
            expect(kcal[r.dinners[day]]! + kcal[r.breakfasts[day]]!, lessThanOrEqualTo(1000), reason: 'seed $seed $day');
          }
          expect(r.dinners.values.where((id) => id.startsWith('red')).length, 2);
          expect(r.dinners.values.where((id) => id.startsWith('chicken')).length, 3);
        }
      });

      test('his one-portion breakfast plate leaves more room for dinner than two portions', () {
        final light = [
          dishFx('bf-a', mealType: 'breakfast', tags: ['breakfast_v2'], kcal: 560, service: '{"himPlate":{"portions":1,"extraKcal":235}}'),
          dishFx('bf-b', mealType: 'breakfast', tags: ['breakfast_v2'], kcal: 560, service: '{"himPlate":{"portions":1,"extraKcal":235}}'),
        ];
        final all = [
          ...menu(),
          for (final p in ['chicken', 'fish', 'shrimp']) dishFx('$p-mid', protein: p, kcal: 600),
          dishFx('red-mid', protein: 'beef', kcal: 600),
        ];
        for (var seed = 0; seed < 8; seed++) {
          final r = chooseWeek(DraftInput(friday: fri, dinners: all, breakfasts: light, triedBreakfastIds: {'bf-a', 'bf-b'}, caps: caps), seed: seed);
          final k = {for (final d in all) d.id: d.kcalPerPortion!};
          for (final day in r.dinners.keys) {
            // his 2000 - 795 leaves 602 per portion; hers 1600 - 560 leaves 1040
            expect(k[r.dinners[day]]!, lessThanOrEqualTo(602), reason: 'seed $seed $day');
          }
        }
      });

      test('protein floors: dinners reach both floors when a fitting dish exists', () {
        final bf = [
          dishFx('bf-a', mealType: 'breakfast', tags: ['breakfast_v2'], kcal: 500, service: '{"himPlate":{"portions":1,"extraKcal":200,"extraProteinG":15}}')
            .copyWith(proteinPerPortion: const Value(30)),
        ];
        // his floor 145: 145 - 45 = 100 for dinner = 50 per portion; hers 75 - 30 = 45 -> need 50
        final all = [
          for (final p in ['chicken', 'fish', 'shrimp']) ...[
            dishFx('$p-low', protein: p, kcal: 450).copyWith(proteinPerPortion: const Value(30)),
            dishFx('$p-low2', protein: p, kcal: 440).copyWith(proteinPerPortion: const Value(32)),
            dishFx('$p-low3', protein: p, kcal: 430).copyWith(proteinPerPortion: const Value(34)),
            dishFx('$p-high', protein: p, kcal: 520).copyWith(proteinPerPortion: const Value(55)),
            dishFx('$p-high2', protein: p, kcal: 530).copyWith(proteinPerPortion: const Value(58)),
            dishFx('$p-high3', protein: p, kcal: 540).copyWith(proteinPerPortion: const Value(60)),
          ],
          dishFx('red-low', protein: 'beef', kcal: 450).copyWith(proteinPerPortion: const Value(30)),
          dishFx('red-high', protein: 'beef', kcal: 520).copyWith(proteinPerPortion: const Value(55)),
          dishFx('red-high2', protein: 'beef', kcal: 530).copyWith(proteinPerPortion: const Value(57)),
        ];
        for (var seed = 0; seed < 8; seed++) {
          final r = chooseWeek(
              DraftInput(friday: fri, dinners: all, breakfasts: bf, triedBreakfastIds: {'bf-a'}, caps: caps, proteinFloors: const MealCaps(him: 145, her: 75)),
              seed: seed);
          expect(r.dinners.length, 7);
          expect(r.dinners.values.every((id) => id.contains('high')), isTrue, reason: 'seed $seed ${r.dinners.values}');
        }
      });

      test('protein shortfall: judged on complete days, a snack assumed when none is planned', () {
        final him = person('him', 2200).copyWith(proteinMinG: const Value(170));
        final dishes = {
          'b': dishFx('b', mealType: 'breakfast', kcal: 500).copyWith(proteinPerPortion: const Value(30)),
          'd': dishFx('d', kcal: 500).copyWith(proteinPerPortion: const Value(40)),
        };
        final day = dayAt(0);
        // breakfast 60 + dinner 80 + assumed snack 25 = 165 -> 5 short
        expect(proteinShortfall([entryFx('1', day, 'b', slot: 'breakfast'), entryFx('2', day, 'd')], dishes, him), closeTo(5, 0.01));
        expect(proteinShortfall([entryFx('2', day, 'd')], dishes, him), isNull); // no breakfast yet
        final rich = {...dishes, 'd': dishes['d']!.copyWith(proteinPerPortion: const Value(50))};
        expect(proteinShortfall([entryFx('1', day, 'b', slot: 'breakfast'), entryFx('2', day, 'd')], rich, him), isNull);
        final issues = proteinIssues([entryFx('1', day, 'b', slot: 'breakfast'), entryFx('2', day, 'd')], dishes, [him]);
        expect(issues.single.code, 'protein_short');
        expect(issues.single.personId, 'him');
      });

      test('when no dish of the needed protein fits, the cap gives way instead of the rhythm', () {
        final r = chooseWeek(
            DraftInput(friday: fri, dinners: menu(lightRed: false), breakfasts: bfs, triedBreakfastIds: {'bf-burrito', 'bf-ful'}, caps: caps),
            seed: 1);
        expect(r.dinners.values.where((id) => id.startsWith('red')).toSet(), {'red-heavy1', 'red-heavy2'});
      });

      test('a locked heavy breakfast shrinks that day\'s dinner', () {
        final r = chooseWeek(
            DraftInput(
              friday: fri,
              dinners: menu(),
              breakfasts: bfs,
              triedBreakfastIds: {'bf-burrito', 'bf-ful'},
              caps: caps,
              lockedBreakfastDays: {dayAt(2)},
              lockedBreakfasts: {dayAt(2): dishFx('locked', mealType: 'breakfast', kcal: 600)},
            ),
            seed: 2);
        final kcal = {for (final d in menu()) d.id: d.kcalPerPortion!};
        // his 2000 - 1200 leaves 400 per portion: a dish of that day's protein at or under 400, or the lightest one.
        final d = r.dinners[dayAt(2)]!;
        final cls = d.split('-').first;
        final lightestOfClass = menu().where((x) => x.id.startsWith(cls)).map((x) => x.kcalPerPortion!).reduce(min);
        expect(kcal[d]!, lessThanOrEqualTo(max(400.0, lightestOfClass)));
      });
    });

    test('novelty budget 0 keeps never-tried breakfasts out', () {
      final bfs = [
        for (final id in ['a', 'b', 'c']) dishFx(id, mealType: 'breakfast', tags: ['breakfast_v2']),
      ];
      for (var seed = 0; seed < 8; seed++) {
        final r = chooseWeek(DraftInput(friday: fri, dinners: const [], breakfasts: bfs, triedBreakfastIds: {'a', 'b'}, newBreakfastBudget: 0), seed: seed);
        expect(r.breakfasts.values.toSet(), {'a', 'b'});
      }
    });
  });
}
