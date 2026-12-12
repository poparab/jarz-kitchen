import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/coach/sprint_review.dart';
import 'package:jarz_kitchen/features/coach/weekly_review.dart';

import '../planner/swipe_deck_test.dart' show mk;

PlanEntry dinner(DateTime day, String dishId, {String status = 'planned'}) =>
    PlanEntry(id: 'd-${day.day}', updatedAt: DateTime(2026), deleted: false, day: day, slot: 'dinner', dishId: dishId, carbDay: false, status: status);

void main() {
  final dishes = [mk('c', protein: 'chicken'), mk('l', protein: 'lamb'), mk('s', protein: 'shrimp')];
  final s01 = defaultSprintList.single; // 15 Sep - 15 Dec
  final fri = DateTime(2026, 12, 11);

  SprintReview sprint(List<PlanEntry> plan) => buildSprintReview(
        sprint: s01, allSprints: [s01], today: DateTime(2026, 12, 12), weighIns: const [], people: const [], plan: plan, ratings: const [], dishes: dishes, workouts: const [], metrics: const []);
  WeeklyReview week(List<PlanEntry> plan) =>
      buildWeeklyReview(weekStart: fri, weighIns: const [], plan: plan, ratings: const [], dishes: dishes, workouts: const [], metrics: const []);

  test('sprint review and Coach week use one classification for the same dates', () {
    final plan = [dinner(DateTime(2026, 12, 12), 'c'), dinner(DateTime(2026, 12, 13), 'l'), dinner(DateTime(2026, 12, 14), 's'), dinner(DateTime(2026, 12, 15), 'c', status: 'cooked')];
    expect(sprint(plan).protein, week(plan).protein);
    expect(week(plan).protein, {'chicken': 2, 'red_meat': 1, 'seafood': 1, 'other': 0});
  });

  test('dinners dated after the sprint end are in the Coach week but not the sprint (different windows, same function)', () {
    final plan = [dinner(DateTime(2026, 12, 14), 'l'), dinner(DateTime(2026, 12, 16), 'c'), dinner(DateTime(2026, 12, 17), 'c')];
    expect(week(plan).protein['chicken'], 2);
    expect(sprint(plan).protein['chicken'], 0);
  });
}
