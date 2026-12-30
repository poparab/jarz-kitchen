import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/household_rules.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = memDb();
    await addPeople(db);
  });
  tearDown(() => db.close());

  Future<List<RuleIssue>> check(String id) async {
    final people = await db.select(db.people).get();
    final ings = {for (final i in await db.select(db.ingredients).get()) i.id: i};
    final dish = await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingle();
    return checkDish(dish, people: people, ingredients: ings);
  }

  bool has(List<RuleIssue> l, String code, [Severity? s]) => l.any((i) => i.code == code && (s == null || i.severity == s));

  test('ground spices do not make a stew mince; mince and ground beef still do', () async {
    Future<String> temp(String id, List<String> names, {int? target}) async {
      await addDish(db, id, protein: 'beef', ingredients: [for (final x in names) {'name': x}]);
      await (db.update(db.dishes)..where((d) => d.id.equals(id)))
          .write(DishesCompanion(safetyJson: Value(target == null ? '{}' : '{"wholeCut":false,"herTargetTempC":$target}')));
      return (await check(id)).firstWhere((i) => i.code == 'ttc_temp').message;
    }

    expect(await temp('stew', ['Boneless beef cubes', 'Allspice (ground)', 'Cumin (ground)'], target: 74), allOf(contains('74'), contains('reheat')));
    expect(await temp('cubes', ['Beef cubes', 'Coriander (ground)']), contains('63'));
    expect(await temp('garlic', ['Beef cubes', 'Garlic, minced']), contains('63'));
    for (final m in ['Beef mince', 'Lean ground beef', 'Beef (ground)', 'لحمة مفرومة']) {
      expect(await temp('m${m.hashCode}', [m, 'Cumin (ground)']), contains('71'), reason: m);
    }
  });

  group('checkDish exclusions', () {
    test('allergen flag blocks', () async {
      await addIng(db, 'ing-oats', 'Rolled oats', flags: ['allergen:oats']);
      await addDish(db, 'd1', ingredients: [
        {'ingredientId': 'ing-oats', 'name': 'oats'}
      ]);
      expect(has(await check('d1'), 'allergen', Severity.block), isTrue);
    });
    test('her_excluded flag blocks for her', () async {
      await addIng(db, 'ing-x', 'Thing', flags: ['her_excluded']);
      await addDish(db, 'd2', ingredients: [
        {'ingredientId': 'ing-x', 'name': 'thing'}
      ]);
      final r = await check('d2');
      expect(r.firstWhere((i) => i.code == 'her_excluded').personId, 'her');
    });
    test('no_cabbage flag and keyword', () async {
      await addIng(db, 'ing-c', 'Green cabbage', flags: ['no_cabbage']);
      await addDish(db, 'd3', ingredients: [
        {'ingredientId': 'ing-c', 'name': 'x'}
      ]);
      expect(has(await check('d3'), 'no_cabbage', Severity.block), isTrue);
      await addDish(db, 'd4', ingredients: [
        {'name': 'red cabbage slaw'}
      ]);
      expect(has(await check('d4'), 'no_cabbage'), isTrue);
    });
    test('keyword fallbacks: pork, wine, bran, salmon, minced chicken, okra', () async {
      for (final n in ['pork belly', 'red wine', 'wheat bran', 'salmon fillet', 'minced chicken', 'okra']) {
        await addDish(db, 'k-$n', ingredients: [
          {'name': n}
        ]);
        expect(hasBlock(await check('k-$n')), isTrue, reason: n);
      }
    });
    test('does not false-positive: brandade/rump/ham in hamour', () async {
      await addDish(db, 'ok1', ingredients: [
        {'name': 'rump steak'},
        {'name': 'hamour fillet'},
        {'name': 'chicken thigh'}
      ]);
      expect(hasBlock(await check('ok1')), isFalse);
    });
    test('Arabic bran only as a whole word: mustard and "cold" are not bran', () async {
      await addDish(db, 'ar-ok', ingredients: [
        {'name': 'مسطردة ديجون'},
        {'name': 'سلطة باردة'},
      ]);
      expect(has(await check('ar-ok'), 'allergen'), isFalse);
      for (final n in ['ردة', 'الردة', 'نخالة القمح', 'بالنخالة']) {
        await addDish(db, 'ar-$n', ingredients: [
          {'name': n}
        ]);
        expect(has(await check('ar-$n'), 'allergen'), isTrue, reason: n);
      }
    });
    test('personal exclusion string', () async {
      await db.update(db.people).write(const PeopleCompanion(exclusionsJson: Value('["fennel"]')));
      await addDish(db, 'd5', ingredients: [
        {'name': 'fennel bulb'}
      ]);
      expect(has(await check('d5'), 'excluded', Severity.block), isTrue);
    });
  });

  group('checkDish TTC', () {
    test('temps by protein', () async {
      await addDish(db, 'c', protein: 'chicken');
      await addDish(db, 'b', protein: 'beef');
      await addDish(db, 'f', protein: 'fish');
      await addDish(db, 's', protein: 'shrimp');
      expect((await check('c')).firstWhere((i) => i.code == 'ttc_temp').message, contains('74'));
      expect((await check('b')).firstWhere((i) => i.code == 'ttc_temp').message, contains('63'));
      expect((await check('f')).firstWhere((i) => i.code == 'ttc_temp').message, contains('63'));
      expect((await check('s')).firstWhere((i) => i.code == 'ttc_temp').message, contains('opaque'));
    });
    test('low target temp warns', () async {
      await addDish(db, 'c2', protein: 'chicken', safety: {'herTargetTempC': 65});
      expect(has(await check('c2'), 'ttc_temp_low', Severity.warn), isTrue);
    });
    test('whole-cut lamb chops with ground spices at 63 C do not warn (not mince)', () async {
      await addDish(db, 'lc', name: 'Lamb chops kababgy-style', protein: 'lamb',
          safety: {'herTargetTempC': 63, 'wholeCut': true}, ingredients: [
        {'name': 'ground cumin'},
        {'name': 'kebab spice'}
      ]);
      final r = await check('lc');
      expect(has(r, 'ttc_temp_low'), isFalse);
      expect(r.firstWhere((i) => i.code == 'ttc_temp').message, contains('63'));
      // mince still needs 71
      await addDish(db, 'kf', name: 'Lamb kofta', protein: 'lamb', safety: {'herTargetTempC': 63});
      expect(has(await check('kf'), 'ttc_temp_low', Severity.warn), isTrue);
    });
    test('raw fish, high mercury, liver block', () async {
      await addDish(db, 'r1', name: 'Salmon-free ceviche', protein: 'fish');
      await addDish(db, 'r2', protein: 'fish', ingredients: [
        {'name': 'swordfish steak'}
      ]);
      await addDish(db, 'r3', ingredients: [
        {'name': 'beef liver'}
      ]);
      expect(has(await check('r1'), 'ttc_raw_fish', Severity.block), isTrue);
      expect(has(await check('r2'), 'ttc_mercury', Severity.block), isTrue);
      expect(has(await check('r3'), 'ttc_liver', Severity.block), isTrue);
    });
    test('cheese note, grouper note, cold chicken', () async {
      await addDish(db, 'h1', ingredients: [
        {'name': 'feta'}
      ]);
      await addDish(db, 'h2', name: 'Grouper tray', protein: 'fish');
      await addDish(db, 'h3', mealType: 'breakfast', protein: 'chicken');
      expect(has(await check('h1'), 'ttc_cheese', Severity.info), isTrue);
      expect(has(await check('h2'), 'ttc_limited_fish'), isTrue);
      expect(has(await check('h3'), 'ttc_cold_chicken'), isTrue);
    });
    test('no TTC notes when ttcSafety is off', () async {
      await db.update(db.people).write(const PeopleCompanion(ttcSafety: Value(false)));
      await addDish(db, 'n1', protein: 'chicken');
      expect((await check('n1')).where((i) => i.code.startsWith('ttc')), isEmpty);
    });
  });

  group('checkWeek', () {
    final fri = DateTime(2026, 12, 4); // a Friday
    Future<List<PlanEntry>> plan(Map<int, String> dinners, {Set<int> carb = const {}}) async {
      for (final e in dinners.entries) {
        await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), 
            day: fri.add(Duration(days: e.key)), slot: 'dinner', dishId: Value(e.value), carbDay: Value(carb.contains(e.key))));
      }
      return db.select(db.planEntries).get();
    }

    Future<List<Dish>> dishes() => db.select(db.dishes).get();

    test('full balanced week has no rhythm warnings; rhythm summary', () async {
      await seedPool(db);
      await addDish(db, 'fishP', protein: 'fish', tags: ['oven']);
      final entries = await plan({0: 'fishP', 1: 'red0', 2: 'chk0', 3: 'chk1', 4: 'redE0', 5: 'chk2', 6: 'shr0'}, carb: {2, 5});
      final issues = checkWeek(entries, await dishes());
      expect(issues.where((i) => i.code.startsWith('rhythm')), isEmpty, reason: '$issues');
      expect(weekRhythm(entries, await dishes()).summary, '3/3 chicken · 2/2 red meat · 2/2 seafood');
    });
    test('too much chicken warns, and a missing fish warns', () async {
      await seedPool(db);
      final entries = await plan({0: 'chk0', 1: 'chk1', 2: 'chk2', 3: 'chk3', 4: 'redE0', 5: 'redE1', 6: 'shr0'});
      final i = checkWeek(entries, await dishes());
      expect(has(i, 'rhythm_chicken', Severity.warn), isTrue);
      expect(has(i, 'rhythm_seafood'), isTrue);
    });
    test('weeknight dish that is not easy warns; Saturday does not', () async {
      await seedPool(db);
      // fri+1 = Saturday (red0 medium ok), fri+2 = Sunday weeknight
      final entries = await plan({1: 'red0', 2: 'red1'});
      final i = checkWeek(entries, await dishes());
      expect(i.where((x) => x.code == 'weeknight_hard').map((x) => x.dishId), ['red1']);
    });
    test('Friday dinner should cook itself', () async {
      await seedPool(db);
      var i = checkWeek(await plan({0: 'chk0'}), await dishes());
      expect(has(i, 'friday_passive'), isTrue);
      await db.delete(db.planEntries).go();
      i = checkWeek(await plan({0: 'fish0'}), await dishes());
      expect(has(i, 'friday_passive'), isFalse);
    });
    test('grouper twice and repeat', () async {
      await addDish(db, 'g1', name: 'Grouper tray', protein: 'fish');
      await addDish(db, 'g2', name: 'Emperor grill', protein: 'fish');
      final i = checkWeek(await plan({2: 'g1', 3: 'g2', 4: 'g1'}), await dishes());
      expect(has(i, 'limited_fish'), isTrue);
      expect(has(i, 'repeat'), isTrue);
    });
    test('carb days 2-3 and swim alignment', () async {
      await seedPool(db);
      final entries = await plan({0: 'fish0', 1: 'red0', 2: 'chk0', 3: 'chk1', 4: 'redE0', 5: 'chk2', 6: 'shr0'}, carb: {2});
      var i = checkWeek(entries, await dishes());
      expect(has(i, 'carb_days'), isTrue);
      // fri+2 = Sunday (7); swim on Saturday(6) -> day-after ok; swim Tuesday(2) -> not aligned
      i = checkWeek(entries, await dishes(), swimDays: [2]);
      expect(has(i, 'carb_not_swim', Severity.info), isTrue);
      i = checkWeek(entries, await dishes(), swimDays: [6]);
      expect(has(i, 'carb_not_swim'), isFalse);
    });
  });
}
