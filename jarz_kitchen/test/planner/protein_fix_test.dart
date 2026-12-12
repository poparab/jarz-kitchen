import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/planner/rules/plates.dart';
import 'package:jarz_kitchen/features/planner/rules/protein_fix.dart';

import 'swipe_deck_test.dart' show mk;

Dish withNums(Dish d, double kcal, double protein) => d.copyWith(kcalPerPortion: Value(kcal), proteinPerPortion: Value(protein));

PlanEntry entry(DateTime day, String slot, String dishId) =>
    PlanEntry(id: '$slot-${day.day}-$dishId', updatedAt: DateTime(2026), deleted: false, day: day, slot: slot, dishId: dishId, carbDay: false, status: 'planned');

Person person(String id, int minG) => Person(
    id: id, updatedAt: DateTime(2026), deleted: false, name: id, portionFactor: id == 'him' ? 2 : 1, exclusionsJson: '[]', ttcSafety: id == 'her', proteinMinG: minG);

void main() {
  final mon = DateTime(2026, 12, 14);
  final people = [person('him', 170), person('her', 90)];
  final dishes = [
    withNums(mk('bf', mealType: 'breakfast', protein: 'eggs'), 400, 30),
    withNums(mk('d0', protein: 'chicken'), 450, 35),
    withNums(mk('d1', protein: 'chicken'), 500, 50), // same protein, more protein
    withNums(mk('dFish', protein: 'fish'), 450, 60), // other protein type: not a swap
    withNums(mk('d2', protein: 'chicken', difficulty: 'hard', active: 60), 500, 70), // too long for a weeknight
    withNums(mk('snNuts', mealType: 'snack'), 75, 2.5),
    withNums(mk('snRolls', mealType: 'snack'), 72, 12.7),
    withNums(mk('snYog', mealType: 'snack'), 84, 7.7),
    withNums(mk('snDrop', mealType: 'snack', status: 'drop'), 50, 20),
  ];
  final base = [entry(mon, 'breakfast', 'bf'), entry(mon, 'dinner', 'd0')];

  test('best snack = most protein per kcal, allowed statuses only', () {
    expect(rankProteinSnacks(dishes).map((d) => d.id).first, 'snRolls');
    expect(rankProteinSnacks(dishes).any((d) => d.id == 'snDrop'), isFalse);
    expect(rankProteinSnacks(dishes, allowed: (d) => d.id != 'snRolls').first.id, 'snYog');
  });

  test('the day is short and no snack closes the gap: a same-protein dinner swap does', () {
    final byId = {for (final d in dishes) d.id: d};
    final before = proteinShortfall(base, byId, people.first)!;
    expect(before, closeTo(15, 0.01)); // 60 + 70 + the assumed 25 g snack = 155 of 170
    final fix = planProteinFix(day: mon, personId: 'him', weekEntries: base, dishes: dishes, people: people)!;
    expect(fix.isSnack, isFalse);
    expect(fix.swapTo!.id, 'd1');
    expect(fix.remainingShortG, 0);
  });

  group('snack fix closes the person\'s own gap (her 1x, him 2x)', () {
    final lib = [
      withNums(mk('bfH', mealType: 'breakfast', protein: 'eggs'), 400, 25),
      withNums(mk('dnH', protein: 'chicken'), 450, 28),
      withNums(mk('snRolls', mealType: 'snack'), 72, 12.7),
      withNums(mk('snBig', mealType: 'snack'), 180, 40),
    ];
    final byId = {for (final d in lib) d.id: d};
    final day = [entry(mon, 'breakfast', 'bfH'), entry(mon, 'dinner', 'dnH')];

    for (final who in ['her', 'him']) {
      test(who, () {
        final p = people.firstWhere((x) => x.id == who);
        final short = proteinShortfall(day, byId, p)!;
        expect(short, greaterThan(10)); // her ~22 g, him ~39 g
        final fix = planProteinFix(day: mon, personId: who, weekEntries: day, dishes: lib, people: people)!;
        expect(fix.isSnack, isTrue);
        expect(fix.snack!.id, 'snBig'); // the 12.7 g roll-ups cannot cover her gap
        expect(fix.remainingShortG, 0);
        expect(proteinShortfall([...day, entry(mon, 'snack', fix.snack!.id)], byId, p), isNull);
      });
    }

    test('weak snacks only: the fix reports the honest remaining gap', () {
      final weak = [lib[0], lib[1], lib[2]];
      final p = people.firstWhere((x) => x.id == 'her');
      final fix = planProteinFix(day: mon, personId: 'her', weekEntries: day, dishes: weak, people: people)!;
      expect(fix.snack!.id, 'snRolls');
      expect(fix.remainingShortG, closeTo(90 - (25 + 28) - 12.7, 0.01));
      expect(fix.remainingShortG, greaterThan(0));
      expect(p.id, 'her');
    });
  });

  test('second fix (snack already there) swaps the dinner for a higher-protein same-protein dish', () {
    final withSnack = [...base, entry(mon, 'snack', 'snRolls')];
    final fix = planProteinFix(day: mon, personId: 'him', weekEntries: withSnack, dishes: dishes, people: people)!;
    expect(fix.isSnack, isFalse);
    expect(fix.swapFrom!.id, 'd0');
    expect(fix.swapTo!.id, 'd1'); // not the fish, not the 60-minute dish on a weeknight
    expect(fix.remainingShortG, 0);
  });

  test('applying both fixes clears the warning (re-computed)', () {
    final byId = {for (final d in dishes) d.id: d};
    var entries = [...base];
    for (var i = 0; i < 2; i++) {
      final fix = planProteinFix(day: mon, personId: 'him', weekEntries: entries, dishes: dishes, people: people);
      if (fix == null) break;
      entries = fix.isSnack
          ? [...entries, entry(mon, 'snack', fix.snack!.id)]
          : [for (final e in entries) if (e.slot != 'dinner') e, entry(mon, 'dinner', fix.swapTo!.id)];
    }
    expect(proteinShortfall(entries, byId, people.first), isNull);
    expect(planProteinFix(day: mon, personId: 'him', weekEntries: entries, dishes: dishes, people: people), isNull);
  });

  test('a dinner already used this week is not offered as the swap', () {
    final withSnack = [...base, entry(mon, 'snack', 'snRolls'), entry(DateTime(2026, 12, 15), 'dinner', 'd1')];
    expect(planProteinFix(day: mon, personId: 'him', weekEntries: withSnack, dishes: dishes, people: people, sameTypeOnly: true), isNull);
  });

  test('same-type swaps exhausted: falls back to any protein and says it changes the type (W4-07)', () {
    final withSnack = [...base, entry(mon, 'snack', 'snRolls'), entry(DateTime(2026, 12, 15), 'dinner', 'd1')];
    final fix = planProteinFix(day: mon, personId: 'him', weekEntries: withSnack, dishes: dishes, people: people)!;
    expect(fix.swapTo!.id, 'dFish');
    expect(fix.changesType, isTrue);
  });

  test('nothing left to try gives null (the screens say "No fix left")', () {
    final tiny = [dishes[0], dishes[1]]; // breakfast + the dinner already planned, no snack, no swap
    expect(planProteinFix(day: mon, personId: 'him', weekEntries: base, dishes: tiny, people: people), isNull);
  });

  test('every tap changes the plan: the loop never repeats the same fix', () {
    final byId = {for (final d in dishes) d.id: d};
    var entries = [...base];
    final seen = <String>{};
    for (var tap = 0; tap < 5; tap++) {
      final fix = planProteinFix(day: mon, personId: 'him', weekEntries: entries, dishes: dishes, people: people);
      if (fix == null) break;
      final key = fix.isSnack ? 'snack:${fix.snack!.id}' : 'swap:${fix.swapTo!.id}';
      expect(seen.add(key), isTrue, reason: 'fix $key offered twice');
      entries = fix.isSnack
          ? [...entries.where((e) => e.slot != 'snack'), entry(mon, 'snack', fix.snack!.id)]
          : [for (final e in entries) if (e.slot != 'dinner') e, entry(mon, 'dinner', fix.swapTo!.id)];
    }
    expect(proteinShortfall(entries, byId, people.first), isNull);
  });

  test('proteinIssues skips days before today', () {
    final byId = {for (final d in dishes) d.id: d};
    expect(proteinIssues(base, byId, people).any((i) => i.day == mon), isTrue);
    expect(proteinIssues(base, byId, people, today: DateTime(2026, 12, 15)), isEmpty);
  });
}
