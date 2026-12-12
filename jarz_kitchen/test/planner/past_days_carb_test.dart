// Planning a week that has already started (past days stay untouched, the deck's needs shrink)
// and the 2-3 carb days a week rule.
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_deck.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';

import 'helpers.dart';
import 'swipe_deck_test.dart' show breakfastPool, dinnerPool, mk;

void main() {
  // Saturday 12 Dec 2026: Friday 11 Dec is already over.
  final fri = DateTime(2026, 12, 11);
  final sat = DateTime(2026, 12, 12);
  DateTime day(int i) => DateTime(2026, 12, 11 + i);

  group('trimNeeds', () {
    test('keeps the rhythm when everything is open', () {
      expect(trimNeeds(rhythmNeeds, 7), rhythmNeeds);
    });
    test('6 open days: one chicken goes first', () {
      final t = trimNeeds(rhythmNeeds, 6);
      expect(t.length, 6);
      expect(t.where((n) => n == ProteinNeed.chicken).length, 2);
      expect(t.where((n) => n == ProteinNeed.red).length, 2);
      expect(t, containsAll([ProteinNeed.fish, ProteinNeed.shrimp]));
    });
    test('fish and shrimp are the last to go', () {
      final t = trimNeeds(rhythmNeeds, 2);
      expect(t, [ProteinNeed.fish, ProteinNeed.shrimp]);
    });
  });

  test('pastDaysOf lists the days before today only', () {
    expect(pastDaysOf(fri, sat), {fri});
    expect(pastDaysOf(fri, fri), isEmpty);
    expect(pastDaysOf(fri, DateTime(2026, 12, 25)).length, 7);
  });

  group('draft on a started week', () {
    late AppDatabase db;
    setUp(() async {
      db = memDb();
      await addPeople(db);
      await seedPool(db);
      planClock = () => sat;
    });
    tearDown(() {
      planClock = today;
      return db.close();
    });

    test('draftWeek does not fill the past day and plans the 6 days left', () async {
      final draft = await draftWeek(db, fri, seed: 3);
      final dinners = draft.where((c) => c.slot.value == 'dinner').toList();
      expect(dinners.length, 6);
      expect(dinners.any((c) => c.day.value == fri), isFalse);
      expect(draft.any((c) => c.day.value == fri), isFalse, reason: 'no breakfast for the past day either');
      final dm = {for (final d in await db.select(db.dishes).get()) d.id: d};
      int n(bool Function(Dish) t) => dinners.where((c) => t(dm[c.dishId.value]!)).length;
      expect(n((d) => d.proteinType == 'chicken'), 2);
      expect(n((d) => d.proteinType == 'beef' || d.proteinType == 'lamb'), 2);
      expect(n((d) => d.proteinType == 'fish'), 1);
      expect(n((d) => d.proteinType == 'shrimp'), 1);
    });

    test('what the past day already had counts toward the rhythm', () async {
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'past-fish', day: fri, slot: 'dinner', dishId: const Value('fish0')));
      final draft = await draftWeek(db, fri, seed: 3);
      final dm = {for (final d in await db.select(db.dishes).get()) d.id: d};
      final ds = draft.where((c) => c.slot.value == 'dinner').toList();
      expect(ds.length, 6);
      expect(ds.where((c) => dm[c.dishId.value]!.proteinType == 'fish').length, 0, reason: 'the week already had its fish on Friday');
      expect(ds.where((c) => dm[c.dishId.value]!.proteinType == 'chicken').length, 3);
    });

    test('the past day keeps its carb flag and counts toward the 3-day cap', () async {
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'past-c', day: fri, slot: 'dinner', dishId: const Value('chk0'), carbDay: const Value(true)));
      for (var seed = 0; seed < 6; seed++) {
        final draft = await draftWeek(db, fri, seed: seed);
        final carb = draft.where((c) => c.slot.value == 'dinner' && c.carbDay.value).length;
        expect(carb + 1, inInclusiveRange(2, 3), reason: 'seed $seed');
      }
    });

    test('confirm never rewrites or fills the past day', () async {
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'past-d', day: fri, slot: 'dinner', dishId: const Value('chk0')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'past-b', day: fri, slot: 'breakfast', dishId: const Value('bfH')));
      final repo = SwipeRepository(db);
      await repo.writeWeek(fri,
          dinners: {for (var i = 0; i < 7; i++) day(i): ['chk1', 'chk2', 'chk3', 'red0', 'redE0', 'shr0', 'fish0'][i]},
          breakfasts: {for (var i = 0; i < 7; i++) day(i): 'bfO'},
          carbDays: {fri, day(2)});
      final es = await repo.weekEntries(fri);
      final onFri = es.where((e) => e.day == fri).toList();
      expect(onFri.map((e) => '${e.slot}:${e.dishId}').toSet(), {'dinner:chk0', 'breakfast:bfH'});
      expect(onFri.every((e) => !e.carbDay), isTrue);
      expect(es.where((e) => e.slot == 'dinner').length, 7);
    });
  });

  group('the deck on a started week', () {
    test('a past day is a closed slot: 6 dinners to pick, needs shrink to fit', () {
      final d = SwipeDeck(
        DraftInput(
          friday: fri,
          dinners: dinnerPool(),
          breakfasts: breakfastPool(),
          lockedDinnerDish: {fri: ''},
          lockedBreakfastDays: {fri},
          triedBreakfastIds: {'b0', 'b1'},
        ),
        triedDishIds: {for (final x in dinnerPool()) x.id},
        seed: 1,
      );
      expect(d.dinnersToPick, 6);
      final t = {for (final p in d.progress) p.need.name: p.target};
      expect(t.values.fold<int>(0, (a, b) => a + b), 6);
      expect(t['chicken'], 2);
    });

    test('assignWeek puts nothing on the past day', () {
      final d = SwipeDeck(
        DraftInput(
          friday: fri,
          dinners: dinnerPool(),
          breakfasts: breakfastPool(),
          lockedDinnerDish: {fri: ''},
          lockedBreakfastDays: {fri},
          triedBreakfastIds: {'b0', 'b1'},
        ),
        triedDishIds: {for (final x in dinnerPool()) x.id},
        seed: 1,
      );
      d.autoFill();
      final r = d.assignWeek();
      expect(r.dinners.containsKey(fri), isFalse);
      expect(r.breakfasts.containsKey(fri), isFalse);
      expect(r.dinners.length, 6);
      expect(r.carbDays.contains(fri), isFalse);
    });
  });

  group('carb days: 2-3 a week', () {
    List<Dish> pool() => [
          for (var i = 0; i < 7; i++) mk('d$i', protein: ['chicken', 'chicken', 'chicken', 'beef', 'beef', 'fish', 'shrimp'][i]),
        ];
    DraftResult run({List<int> swim = const [], Set<DateTime> lockedCarb = const {}, Map<DateTime, String> locked = const {}, int seed = 0}) => chooseWeek(
        DraftInput(friday: fri, dinners: pool(), breakfasts: const [], swimDays: swim, lockedCarbDays: lockedCarb, lockedDinnerDish: locked),
        seed: seed);

    test('no swim days: exactly 2', () {
      for (var s = 0; s < 8; s++) {
        expect(run(seed: s).carbDays.length, 2, reason: 'seed $s');
      }
    });

    test('with swim days: tied to them, 2-3', () {
      for (var s = 0; s < 8; s++) {
        final r = run(swim: [1, 3, 6], seed: s);
        expect(r.carbDays.length, inInclusiveRange(2, 3));
        for (final d in r.carbDays) {
          final prev = d.weekday == 1 ? 7 : d.weekday - 1;
          expect([1, 3, 6].contains(d.weekday) || [1, 3, 6].contains(prev), isTrue);
        }
      }
    });

    test('locked carb days count toward the cap: never 4', () {
      for (var s = 0; s < 8; s++) {
        final r = run(swim: [1, 2, 3, 4, 5, 6, 7], lockedCarb: {day(1), day(3)}, locked: {day(1): 'x1', day(3): 'x2'}, seed: s);
        expect(r.carbDays.length + 2, lessThanOrEqualTo(3), reason: 'seed $s');
      }
      final full = run(swim: [1, 3, 6], lockedCarb: {day(1), day(2), day(3)}, locked: {day(1): 'x1', day(2): 'x2', day(3): 'x3'});
      expect(full.carbDays, isEmpty);
    });

    test('one locked carb day and no swim days tops up to 2 in total', () {
      final r = run(lockedCarb: {day(1)}, locked: {day(1): 'x1'});
      expect(r.carbDays.length, 1);
    });
  });

  test('carbDayCountOf counts chosen + locked carb dinners once per day, 4th is over the cap', () {
    PlanEntry locked(DateTime d, bool carb) => PlanEntry(id: 'l${d.day}', updatedAt: DateTime(2026), deleted: false, day: d, slot: 'dinner', dishId: 'x', carbDay: carb, status: 'cooked');
    final s = SwipeState(
      locked: [locked(fri, true)],
      dinners: {day(1): 'a', day(2): 'b', day(3): 'c'},
      carbDays: {day(1), day(3), day(5)}, // day(5) has no dinner: not counted
    );
    expect(carbDayCountOf(s), 3);
    expect(carbDayCountOf(s) >= maxCarbDays, isTrue);
  });
}
