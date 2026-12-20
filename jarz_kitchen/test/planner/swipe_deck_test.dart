import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_deck.dart';

final fri = DateTime(2026, 12, 4);

Dish mk(String id,
        {String? protein,
        String mealType = 'dinner',
        String difficulty = 'easy',
        int active = 15,
        String status = 'active',
        List<String> tags = const [],
        String? name}) =>
    Dish(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      name: name ?? id,
      mealType: mealType,
      proteinType: protein,
      heat: 1,
      difficulty: difficulty,
      activeMin: active,
      status: status,
      source: 'seed',
      componentsJson: '[]',
      ingredientsJson: '[]',
      stepsJson: '[]',
      prepTasksJson: '[]',
      freezerJson: '{}',
      safetyJson: '{}',
      tagsJson: jsonEncode(tags),
    );

/// 6 chicken (4 assembly), 4 red (assembly), 3 fish (1 assembly), 3 shrimp (3 assembly), 4 breakfasts.
List<Dish> dinnerPool() => [
      for (var i = 0; i < 6; i++) mk('c$i', protein: 'chicken', tags: i < 4 ? ['assembly'] : []),
      for (var i = 0; i < 4; i++) mk('r$i', protein: i.isEven ? 'beef' : 'lamb', difficulty: i < 2 ? 'medium' : 'easy', active: i < 2 ? 30 : 15, tags: ['assembly']),
      for (var i = 0; i < 3; i++) mk('f$i', protein: 'fish', tags: i == 0 ? ['assembly'] : []),
      for (var i = 0; i < 3; i++) mk('s$i', protein: 'shrimp', tags: ['assembly']),
    ];

List<Dish> breakfastPool() => [for (var i = 0; i < 4; i++) mk('b$i', mealType: 'breakfast', protein: 'eggs', tags: ['breakfast_v2'])];

SwipeDeck deck({
  List<Dish>? dinners,
  Set<String>? tried,
  Set<String> recent = const {},
  Map<DateTime, String> lockedDinner = const {},
  Set<String> triedBf = const {'b0'},
  int bfBudget = 1,
  int seed = 1,
}) {
  final d = dinners ?? dinnerPool();
  return SwipeDeck(
    DraftInput(
      friday: fri,
      dinners: d,
      breakfasts: breakfastPool(),
      recentIds: recent,
      lockedDinnerDish: lockedDinner,
      triedBreakfastIds: triedBf,
      newBreakfastBudget: bfBudget,
    ),
    triedDishIds: tried ?? {for (final x in d) x.id},
    seed: seed,
  );
}

String needName(SwipeDeck d, Dish x) => needOfDish(x).name;

void main() {
  group('v2 breakfasts respect office/home tags', () {
    Dish bf(String id, List<String> tags) => mk(id, mealType: 'breakfast', protein: 'eggs', tags: ['breakfast_v2', ...tags]);
    bool isWork(DateTime d) => d.weekday != DateTime.friday && d.weekday != DateTime.saturday;

    test('workdays get office dishes (alternating), Fri/Sat get home dishes', () {
      final pool = [bf('o1', ['office']), bf('o2', ['office']), bf('o3', ['office']), bf('h1', ['home']), bf('h2', ['home'])];
      for (var seed = 0; seed < 12; seed++) {
        final r = chooseWeek(DraftInput(friday: fri, dinners: dinnerPool(), breakfasts: pool, triedBreakfastIds: {for (final d in pool) d.id}), seed: seed);
        final days = r.breakfasts.keys.toList()..sort();
        expect(days.length, 7);
        String? prev;
        for (final day in days) {
          final id = r.breakfasts[day]!;
          if (isWork(day)) {
            expect(id, startsWith('o'), reason: 'seed $seed $day');
            expect(id == prev, isFalse, reason: 'seed $seed consecutive office $day');
            prev = id;
          } else {
            expect(id, startsWith('h'), reason: 'seed $seed $day');
          }
        }
        expect(r.breakfasts[DateTime(2026, 12, 4)] != r.breakfasts[DateTime(2026, 12, 5)], isTrue);
      }
    });

    test('home pool falls back to office dishes when none are home dishes', () {
      final pool = [bf('o1', ['office']), bf('o2', ['office'])];
      final r = chooseWeek(DraftInput(friday: fri, dinners: dinnerPool(), breakfasts: pool, triedBreakfastIds: {'o1', 'o2'}), seed: 1);
      expect(r.breakfasts.length, 7);
      expect(r.breakfasts.values.every((id) => id.startsWith('o')), isTrue);
    });

    test('without office tags the two picks alternate over all seven days as before', () {
      final r = chooseWeek(DraftInput(friday: fri, dinners: dinnerPool(), breakfasts: breakfastPool(), triedBreakfastIds: {'b0', 'b1', 'b2', 'b3'}), seed: 1);
      final days = r.breakfasts.keys.toList()..sort();
      expect(r.breakfasts.values.toSet().length, 2);
      for (var i = 1; i < days.length; i++) {
        expect(r.breakfasts[days[i]], isNot(r.breakfasts[days[i - 1]]));
      }
    });
  });

  test('needs and progress start from the rhythm', () {
    final d = deck();
    expect({for (final p in d.progress) p.need.name: p.target}, {'chicken': 3, 'red': 2, 'fish': 1, 'shrimp': 1});
    expect(d.progress.every((p) => p.filled == 0), isTrue);
    expect(d.phase, DeckPhase.dinners);
    expect(needOfDish(d.currentDinner!), ProteinNeed.chicken); // most open slots first
    d.yes(d.currentDinner!.id);
    expect(needOfDish(d.currentDinner!), isNot(ProteinNeed.chicken)); // interleaves
    expect(d.progress.first.filled, 1);
  });

  test('locked dinners reduce the needs', () {
    final d = deck(lockedDinner: {DateTime(2026, 12, 5): 'r0', DateTime(2026, 12, 4): 'f0'});
    final t = {for (final p in d.progress) p.need.name: p.target};
    expect(t['red'], 1);
    expect(t.containsKey('fish'), isFalse); // target 0 is left out
    expect(d.dinnersToPick, 5);
    // locked dishes are never offered again
    expect(d.queueFor(ProteinNeed.red).any((x) => x.id == 'r0'), isFalse);
  });

  test('full needs are skipped and the deck ends with exactly the rhythm', () {
    final d = deck();
    var guard = 0;
    while (!d.isDinnerDone && guard++ < 40) {
      final c = d.currentDinner;
      expect(c, isNotNull);
      expect(d.remaining(needOfDish(c!)), greaterThan(0), reason: 'never a card of a full need');
      d.yes(c.id);
    }
    expect(d.isDinnerDone, isTrue);
    final byNeed = <String, int>{};
    for (final x in d.acceptedDinners) {
      byNeed[needName(d, x)] = (byNeed[needName(d, x)] ?? 0) + 1;
    }
    expect(byNeed, {'chicken': 3, 'red': 2, 'fish': 1, 'shrimp': 1});
    expect(d.phase, DeckPhase.breakfasts);
  });

  test('"no" is never shown again; "never" is reported for dropping', () {
    final d = deck();
    final a = d.currentDinner!;
    d.no(a.id);
    expect(d.queueFor(needOfDish(a)).any((x) => x.id == a.id), isFalse);
    final b = d.currentDinner!;
    d.never(b.id);
    expect(d.neverIds, {b.id});
    expect(d.currentDinner!.id, isNot(b.id));
  });

  test('undo reverts yes, no and never', () {
    final d = deck();
    final a = d.currentDinner!;
    d.never(a.id);
    expect(d.neverIds, isNotEmpty);
    expect(d.canUndo, isTrue);
    d.undo();
    expect(d.neverIds, isEmpty);
    expect(d.currentDinner!.id, a.id);
    d.yes(a.id);
    d.undo();
    expect(d.acceptedDinnerIds, isEmpty);
    expect(d.undo(), isNull);
  });

  /// The standard pool with every chicken dish marked `want_to_try` (never cooked = "new").
  List<Dish> wantChicken() => [
        for (final x in dinnerPool())
          x.proteinType == 'chicken' ? x.copyWith(status: 'want_to_try') : x,
      ];

  test('swiping new dishes away does not use the new-dish budget', () {
    final pool = wantChicken();
    final d = deck(dinners: pool, tried: {for (final x in pool) if (x.proteinType != 'chicken') x.id});
    final before = d.queueFor(ProteinNeed.chicken).length;
    d.no(d.queueFor(ProteinNeed.chicken).first.id);
    d.no(d.queueFor(ProteinNeed.chicken).first.id);
    expect(d.queueFor(ProteinNeed.chicken).length, before - 2);
  });

  test('established (active) dishes are never "new", whatever was cooked', () {
    final d = deck(tried: {});
    expect(dinnerPool().any(d.isNewDinner), isFalse);
  });

  test('at most newDinnerBudget new dishes can be accepted; relax lifts the cap', () {
    final pool = wantChicken();
    final d = deck(dinners: pool, tried: {for (final x in pool) if (x.proteinType != 'chicken') x.id});
    d.yes('c0');
    d.yes('c1');
    expect(d.queueFor(ProteinNeed.chicken), isEmpty); // the third chicken is not offered
    expect(d.relax(ProteinNeed.chicken), isTrue);
    expect(d.queueFor(ProteinNeed.chicken), isNotEmpty);
    d.undo(); // takes the relax back
    expect(d.queueFor(ProteinNeed.chicken), isEmpty);
  });

  test('two accepted new dinners both get a day in assignWeek', () {
    final pool = wantChicken();
    final d = deck(dinners: pool, tried: {for (final x in pool) if (x.proteinType != 'chicken') x.id});
    d.yes('c0');
    d.yes('c1');
    d.autoFill();
    final res = d.assignWeek();
    expect(res.dinners.values, containsAll(['c0', 'c1']));
    expect(res.dinners.length, 7);
  });

  test('assembly dishes first; non-assembly only as a fallback when fewer than 3', () {
    final d = deck();
    expect(d.queueFor(ProteinNeed.chicken).every((x) => x.tagsJson.contains('assembly')), isTrue); // 4 assembly
    final fish = d.queueFor(ProteinNeed.fish);
    expect(fish.first.id, 'f0'); // the only assembly fish first
    expect(fish.map((x) => x.id).toSet(), {'f0', 'f1', 'f2'}); // fallback keeps the others
  });

  test('recent dishes go to the end of the queue', () {
    final d = deck(recent: {'c0', 'c1'});
    final q = d.queueFor(ProteinNeed.chicken).map((x) => x.id).toList();
    expect(q.sublist(q.length - 2).toSet(), {'c0', 'c1'});
  });

  test('relax re-admits non-assembly dishes when assembly ones run out', () {
    final d = deck();
    for (final x in d.queueFor(ProteinNeed.chicken)) {
      d.no(x.id);
    }
    expect(d.queueFor(ProteinNeed.chicken), isEmpty);
    expect(d.relax(ProteinNeed.chicken), isTrue);
    expect(d.queueFor(ProteinNeed.chicken).map((x) => x.id).toSet(), {'c4', 'c5'});
  });

  test('grouper: at most one; want_to_try: at most newDinnerBudget (2)', () {
    final pool = [
      ...dinnerPool().where((x) => x.proteinType != 'fish'),
      mk('g0', protein: 'fish', name: 'Grilled grouper A', tags: ['assembly']),
      mk('g1', protein: 'fish', name: 'Grouper B', tags: ['assembly']),
    ];
    final d = deck(dinners: pool, tried: {for (final x in pool) x.id});
    d.yes('g0');
    expect(d.queueFor(ProteinNeed.fish).isEmpty, isTrue); // fish need is full anyway
    final w = [for (final x in dinnerPool()) x.id.startsWith('c') && x.id != 'c5' ? mk(x.id, protein: 'chicken', status: 'want_to_try', tags: ['assembly']) : x];
    final d2 = deck(dinners: w, tried: {for (final x in w) x.id});
    d2.yes('c0');
    expect(d2.queueFor(ProteinNeed.chicken).any((x) => x.status == 'want_to_try'), isTrue);
    d2.yes(d2.queueFor(ProteinNeed.chicken).firstWhere((x) => x.status == 'want_to_try').id);
    expect(d2.queueFor(ProteinNeed.chicken).any((x) => x.status == 'want_to_try'), isFalse);
  });

  test('breakfasts: pick 2, never-tried limited by the novelty budget, 3rd on request', () {
    final d = deck();
    while (!d.isDinnerDone) {
      d.yes(d.currentDinner!.id);
    }
    expect(d.phase, DeckPhase.breakfasts);
    var guard = 0;
    while (d.phase == DeckPhase.breakfasts && guard++ < 10) {
      final b = d.currentBreakfast!;
      d.yes(b.id);
    }
    expect(d.phase, DeckPhase.done);
    final bf = d.acceptedBreakfasts;
    expect(bf.length, 2);
    expect(bf.where((x) => !{'b0'}.contains(x.id)).length, lessThanOrEqualTo(1)); // tried {b0}, budget 1
    expect(d.canAddBreakfastSlot, isTrue);
    d.addBreakfastSlot();
    expect(d.phase, DeckPhase.breakfasts);
    d.yes(d.currentBreakfast!.id);
    expect(d.acceptedBreakfasts.length, 3);
    expect(d.phase, DeckPhase.done);
  });

  test('breakfast never undo + no', () {
    final d = deck();
    while (!d.isDinnerDone) {
      d.yes(d.currentDinner!.id);
    }
    final b = d.currentBreakfast!;
    d.never(b.id);
    expect(d.neverIds, contains(b.id));
    expect(d.breakfastQueue.any((x) => x.id == b.id), isFalse);
    d.undo();
    expect(d.neverIds, isEmpty);
  });

  test('autoFill completes dinners and breakfasts; missing proteins are filled from others', () {
    final noShrimp = dinnerPool().where((x) => x.proteinType != 'shrimp').toList();
    final d = deck(dinners: noShrimp);
    d.autoFill();
    expect(d.isDinnerDone, isTrue);
    expect(d.acceptedDinnerIds.length, 7);
    expect(d.acceptedDinnerIds.toSet().length, 7);
    expect(d.phase, DeckPhase.done);
    expect(d.acceptedBreakfastIds.length, 2);
  });

  test('assignWeek places all 7 accepted dinners on 7 days with breakfasts', () {
    final d = deck();
    d.autoFill();
    final r = d.assignWeek();
    expect(r.dinners.length, 7);
    expect(r.dinners.values.toSet(), d.acceptedDinnerIds.toSet());
    expect(r.breakfasts.length, 7);
    expect(r.breakfasts.values.toSet().difference(d.acceptedBreakfastIds.toSet()), isEmpty);
    // existing day rules still apply: Friday and Saturday may be harder, weeknights are easy
    final byId = {for (final x in dinnerPool()) x.id: x};
    for (final e in r.dinners.entries) {
      if (e.key.weekday != DateTime.friday && e.key.weekday != DateTime.saturday) {
        expect(byId[e.value]!.difficulty, 'easy', reason: '${e.key}');
      }
    }
    expect(r.carbDays.length, inInclusiveRange(2, 3));
  });

  test('assignWeek respects locked days and a third breakfast', () {
    final sat = DateTime(2026, 12, 5);
    final d = deck(lockedDinner: {sat: 'r0'});
    d.addBreakfastSlot();
    d.autoFill();
    final r = d.assignWeek();
    expect(r.dinners.containsKey(sat), isFalse);
    expect(r.dinners.length, 6);
    expect(r.dinners.values.contains('r0'), isFalse);
    expect(r.dinners.values.toSet(), d.acceptedDinnerIds.toSet());
    expect(r.breakfasts.values.toSet().length, 3);
  });

  test('assignWeek places dishes the day rules would leave out', () {
    // every dinner is hard (not allowed on weeknights): the last fallback of chooseWeek still places them
    final hard = [for (final x in dinnerPool()) mk(x.id, protein: x.proteinType, difficulty: 'hard', active: 60, tags: ['assembly'])];
    final d = deck(dinners: hard, tried: {for (final x in hard) x.id});
    d.autoFill();
    expect(d.assignWeek().dinners.length, 7);
  });

  test('stocked dishes come first in their queue, whatever the noise', () {
    for (final seed in [1, 2, 3, 4, 5]) {
      final pool = dinnerPool();
      final d = SwipeDeck(
        DraftInput(
          friday: fri,
          dinners: pool,
          breakfasts: breakfastPool(),
          triedBreakfastIds: const {'b0'},
          newBreakfastBudget: 1,
          stockedBags: const {'c2': 2},
        ),
        triedDishIds: {for (final x in pool) x.id},
        seed: seed,
      );
      expect(d.queueFor(ProteinNeed.chicken).first.id, 'c2', reason: 'seed $seed');
      expect(d.stockOf('c2'), 2);
      expect(d.stockOf('c0'), 0);
    }
  });
}
