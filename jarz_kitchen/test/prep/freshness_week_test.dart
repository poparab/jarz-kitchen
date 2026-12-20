import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart' show planClock;
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';
import 'package:jarz_kitchen/features/prep/freshness.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart' show overrunMinOf, PrepSummary;
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/core/providers.dart' show today;

import '../planner/helpers.dart';

FreezerBag _bag(String id, String dish,
        {DateTime? cookDay, DateTime? packedOn, String protein = 'Chicken', String label = 'x', String? treatment, String location = 'freezer', String status = 'frozen'}) =>
    FreezerBag(
      id: id,
      updatedAt: DateTime(2026, 12, 1),
      deleted: false,
      dishId: dish,
      label: label,
      protein: protein,
      treatment: treatment ?? dish,
      cookDay: cookDay,
      packedOn: packedOn ?? DateTime(2026, 11, 20),
      useBy: DateTime(2027, 3, 1),
      location: location,
      status: status,
      emergencyBuffer: false,
    );

PlannedDish _pd(String id, DateTime day) => PlannedDish(dishId: id, name: id, slot: 'dinner', day: day);

void main() {
  final fri = DateTime(2026, 12, 18);
  DateTime day(int i) => DateTime(2026, 12, 18 + i);
  late AppDatabase db;

  setUp(() async {
    db = memDb();
    planClock = () => DateTime(2026, 12, 17);
    await addPeople(db);
    await seedPool(db);
  });
  tearDown(() {
    planClock = today;
    return db.close();
  });

  Future<void> dinner(String id, DateTime d, String dish) =>
      db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: id, day: d, slot: 'dinner', dishId: Value(dish)));

  Future<void> bag(String id, String dish, {DateTime? cookDay, DateTime? packedOn}) => db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: id,
        label: 'bag $dish',
        packedOn: packedOn ?? DateTime(2026, 11, 20),
        dishId: Value(dish),
        protein: const Value('chicken'),
        cookDay: Value(cookDay),
        location: const Value('freezer'),
        status: const Value('frozen'),
      ));

  group('stocked dishes (per bag, claim-proof)', () {
    test('a dish stays stocked after its bag is claimed by the plan (claim then rebuild)', () async {
      await dinner('e1', day(2), 'chk1');
      await bag('b1', 'chk1');
      final prep = PrepRepository(db);
      expect(await prep.stockedDishIdsForWeek(fri), {'chk1'});
      final changed = await FreezerRepository(db).reconcileWithPlan(today: DateTime(2026, 12, 17));
      expect(changed, 1);
      final claimed = await (db.select(db.freezerBags)..where((b) => b.id.equals('b1'))).getSingle();
      expect(claimed.cookDay, isNotNull);
      expect(await prep.stockedDishIdsForWeek(fri), {'chk1'}, reason: 'claiming must not unstock the dish');
    });

    test('one bag covers one planned dinner: a dish planned twice with one bag is not stocked', () async {
      await dinner('e1', day(2), 'chk1');
      await dinner('e2', day(4), 'chk1');
      await bag('b1', 'chk1');
      final prep = PrepRepository(db);
      expect(await prep.stockedDishIdsForWeek(fri), isEmpty);
      await bag('b2', 'chk1');
      expect(await prep.stockedDishIdsForWeek(fri), {'chk1'});
    });

    test('a bag packed in the week itself, or claimed for another week, is not stock', () async {
      await dinner('e1', day(2), 'chk1');
      await bag('own', 'chk1', cookDay: day(2), packedOn: fri);
      expect(await PrepRepository(db).stockedDishIdsForWeek(fri), isEmpty);
      await bag('other', 'chk1', cookDay: day(9));
      expect(await PrepRepository(db).stockedDishIdsForWeek(fri), isEmpty);
    });
  });

  test('confirm claims the bags BEFORE shopping and prep read them, even with reminders off', () async {
    final dinners = {for (var i = 0; i < 7; i++) day(i): ['chk1', 'chk2', 'chk3', 'red0', 'redE0', 'shr0', 'fish0'][i]};
    for (final e in dinners.values.toSet()) {
      await bag('b-$e', e);
    }
    await SwipeRepository(db).confirm(fri, dinners: dinners, breakfasts: {}, carbDays: {}, reminders: false, now: DateTime(2026, 12, 17, 12));
    final bags = await db.select(db.freezerBags).get();
    expect(bags.every((b) => b.cookDay != null), isTrue, reason: 'every stock bag is claimed by its dinner');
    // the week is a freshness week: all dinners stocked -> no protein prep or pack task of any dish on Friday
    final fridaySession = await PrepRepository(db).sessionFor(day(0), 'friday');
    expect(fridaySession, isNotNull);
    final tl = fridaySession!.timelineJson;
    expect(tl.contains('"thaw-wave"') || tl.contains('thaw-wave'), isTrue, reason: 'the freshness Friday carries the thaw wave');
    expect(tl.contains('shop'), isFalse, reason: 'no shop walk when everything is stocked');
  });

  group('freshness week', () {
    test('only when every planned dinner is stocked', () {
      final planned = [_pd('a', day(1)), _pd('b', day(2))];
      expect(isFreshnessWeek(planned, {'a', 'b'}), isTrue);
      expect(isFreshnessWeek(planned, {'a'}), isFalse);
      expect(isFreshnessWeek(const [], {'a'}), isFalse);
    });

    test('windows: Friday 90 min and mid-week 60 min when fresh, the old ones otherwise', () {
      expect(sessionWindowMin('friday'), fridayWindowMin);
      expect(sessionWindowMin('friday', freshness: true), 240);
      expect(sessionWindowMin('midweek', freshness: true), 60);
      expect(sessionWindowMin('midweek'), midweekHandsCapMin);
      const s = PrepSummary(taskCount: 3, handsMin: 70, makespanMin: 100);
      expect(overrunMinOf('friday', s), 0);
      // a freshness week has no hard window: never an "over the window" warning, even far past the guide
      const big = PrepSummary(taskCount: 9, handsMin: 400, makespanMin: 400);
      expect(overrunMinOf('friday', big), greaterThan(0));
      expect(overrunMinOf('friday', big, freshness: true), 0);
      expect(overrunMinOf('midweek', big, freshness: true), 0);
    });

    test('the thaw wave task lists the bags and what waits for the night before', () {
      final wave = planThawWave([
        _bag('c', 'chk1', cookDay: day(2), treatment: 'Shish'),
        _bag('f', 'fish0', cookDay: day(3), protein: 'Fish', treatment: 'Sea bream'),
      ], fri);
      final t = thawWaveTask(wave)!;
      expect(t.task.title, contains('Shish'));
      expect(t.task.title, contains('Sea bream'));
      expect(t.task.title, contains('night before'));
      expect(thawWaveTask(const ThawWavePlan()), isNull);
    });
  });

  test('a braise bag (dish tag) is cooked: 3 days thawed, not the raw 2', () {
    final b = _bag('br', 'braise1', protein: 'Beef', label: 'Beef · Short rib braise');
    expect(thawedUseBy(b, DateTime(2026, 12, 18)), DateTime(2026, 12, 20));
    expect(thawedUseBy(b, DateTime(2026, 12, 18), cookedDishIds: {'braise1'}), DateTime(2026, 12, 21));
    final cooked = _bag('br2', 'braise1', protein: 'Beef', cookDay: DateTime(2026, 12, 21));
    expect(planThawWave([cooked], DateTime(2026, 12, 18), cookedDishIds: {'braise1'}).moveNow, isNotEmpty);
    expect(planThawWave([cooked], DateTime(2026, 12, 18)).moveNow, isEmpty);
  });

  test('cookedDishIds reads the braise tag from the dishes', () async {
    await addDish(db, 'brz', protein: 'beef', tags: ['braise']);
    expect(await FreezerRepository(db).cookedDishIds(), {'brz'});
  });
}
