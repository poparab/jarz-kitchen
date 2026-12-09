import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/coach/weekly_review.dart';

final _t = DateTime(2026, 12, 1);
final week = DateTime(2026, 12, 4); // a Friday

WeighIn wi(String id, String p, DateTime day, double kg) =>
    WeighIn(id: id, updatedAt: _t, deleted: false, person: p, day: day, kg: kg, waistCm: null, source: 'manual');

PlanEntry pe(String id, int dayOffset, String dish, String status, {String slot = 'dinner'}) => PlanEntry(
    id: id, updatedAt: _t, deleted: false, day: week.add(Duration(days: dayOffset)), slot: slot, dishId: dish, freeText: null, carbDay: false, status: status, note: null);

Rating rt(String id, String dish, String verdict, int dayOffset) =>
    Rating(id: id, updatedAt: _t, deleted: false, dishId: dish, person: 'him', day: week.add(Duration(days: dayOffset)), verdict: verdict, stars: null, note: null);

Dish dish(String id, String protein, String status, {String tradition = 'Egyptian', int heat = 2}) => Dish(
      id: id, updatedAt: _t, deleted: false, name: 'Dish $id', nameAr: null, mealType: 'dinner', proteinType: protein, tradition: tradition,
      heat: heat, difficulty: 'easy', activeMin: 20, totalMin: 30, status: status, source: 'sprint01', sourceUrl: null, equipment: null,
      summary: null, componentsJson: '[]', ingredientsJson: '[]', stepsJson: '[]', prepTasksJson: '[]', freezerJson: '{}', safetyJson: '{}',
      splitNote: null, carbSide: null, kcalPerPortion: null, proteinPerPortion: null, carbsPerPortion: null, fiberPerPortion: null,
      costNote: null, photoUrl: null, tagsJson: '[]', tweakNotes: null,
    );

WorkoutSession ws(String id, String p, String mode, int dayOffset) => WorkoutSession(
    id: id, updatedAt: _t, deleted: false, person: p, startedAt: week.add(Duration(days: dayOffset, hours: 7)), endedAt: null, mode: mode, programId: null, dayIndex: null, rpe: null, note: null);

DailyMetric dm(String id, String p, int dayOffset, int steps) => DailyMetric(
    id: id, updatedAt: _t, deleted: false, person: p, day: week.add(Duration(days: dayOffset)), steps: steps, sleepHours: null, systolic: null, diastolic: null,
    fastingGlucose: null, waterL: null, source: 'manual');

void main() {
  test('weight change, dinners, protein rhythm, ratings, training, steps', () {
    final dishes = [
      dish('c1', 'chicken', 'keep'),
      dish('c2', 'chicken', 'active'),
      dish('c3', 'chicken', 'want_to_try', tradition: 'Korean', heat: 3),
      dish('b1', 'beef', 'keep'),
      dish('f1', 'fish', 'keep'),
    ];
    final r = buildWeeklyReview(
      weekStart: week,
      weighIns: [
        wi('a', 'him', week.subtract(const Duration(days: 7)), 141.0),
        wi('b', 'him', week.add(const Duration(days: 6)), 139.6),
        wi('c', 'her', week.add(const Duration(days: 1)), 72.0),
      ],
      plan: [
        pe('p1', 0, 'c1', 'cooked'),
        pe('p2', 1, 'c2', 'cooked'),
        pe('p3', 2, 'b1', 'cooked'),
        pe('p4', 3, 'f1', 'skipped'),
        pe('p5', 4, 'c1', 'planned'),
        pe('lunch', 4, 'c1', 'cooked', slot: 'lunch'),
      ],
      ratings: [rt('r1', 'c2', 'drop', 1), rt('r2', 'b1', 'tweak', 2), rt('r3', 'b1', 'tweak', 3), rt('r4', 'c1', 'keep', 0)],
      dishes: dishes,
      workouts: [ws('w1', 'him', 'home', 0), ws('w2', 'him', 'swim', 3), ws('w3', 'her', 'walk', 3)],
      metrics: [dm('m1', 'him', 0, 8000), dm('m2', 'him', 1, 10000)],
    );
    expect(r.weight['him']!.changeKg, -1.4);
    expect(r.weight['her']!.changeKg, isNull); // one weigh-in, no baseline
    expect(r.dinnersPlanned, 5);
    expect(r.dinnersCooked, 3);
    expect(r.dinnersSkipped, 1);
    expect(r.protein, {'chicken': 3, 'red_meat': 1, 'seafood': 0, 'other': 0});
    expect((r.keep, r.tweak, r.drop), (1, 2, 1));
    expect(r.problemDishIds.toSet(), {'c2', 'b1'});
    expect(r.workouts['him'], 2);
    expect(r.workouts['her'], 0); // walks do not count
    expect(r.swims['him'], 1);
    expect(r.stepsAvg['him'], 9000);
    expect(r.stepsAvg['her'], isNull);
    final swapC2 = r.swaps.firstWhere((s) => s.dropDishId == 'c2');
    expect(swapC2.replacementId, 'c3'); // want_to_try, same protein, different tradition
    final swapB1 = r.swaps.firstWhere((s) => s.dropDishId == 'b1');
    expect(swapB1.replacementId, isNull);
    expect(r.body, contains('Seafood is short'));
    expect(r.body, contains('Swap out Dish c2 for Dish c3'));
    expect(r.toSummaryJson()['dinners'], containsPair('cooked', 3));
  });

  test('empty week is gentle', () {
    final r = buildWeeklyReview(weekStart: week, weighIns: [], plan: [], ratings: [], dishes: [], workouts: [], metrics: []);
    expect(r.body, contains('No dinners were planned'));
    expect(r.swaps, isEmpty);
  });

  test('default review week', () {
    expect(defaultReviewWeek(DateTime(2026, 12, 8)), DateTime(2026, 12, 4)); // Tue -> running week
    expect(defaultReviewWeek(DateTime(2026, 12, 11)), DateTime(2026, 12, 4)); // Fri -> week just finished
    expect(defaultReviewWeek(DateTime(2026, 12, 13)), DateTime(2026, 12, 4)); // Sun
  });
}
