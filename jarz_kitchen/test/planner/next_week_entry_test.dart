// R2-U16: the swipe planner's default week and Today's "Plan next week" card agree.
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';

import 'swipe_deck_test.dart' show dinnerPool;

void main() {
  final w18 = DateTime(2026, 12, 18), w25 = DateTime(2026, 12, 25), w1 = DateTime(2027, 1, 1);

  test('Wednesday 23 Dec with 18-24 Dec confirmed opens 25 Dec, not the confirmed week', () {
    expect(nextUnconfirmedWeek(DateTime(2026, 12, 23), (w) => w == w18), w25);
    expect(swipeRoute(nextUnconfirmedWeek(DateTime(2026, 12, 23), (w) => w == w18)), '/plan/week?week=2026-12-25');
  });

  test('nothing confirmed yet: the planning week; Thursday moves on; two confirmed weeks skip both', () {
    expect(nextUnconfirmedWeek(DateTime(2026, 12, 23), (w) => false), w18);
    expect(nextUnconfirmedWeek(DateTime(2026, 12, 24), (w) => false), w25);
    expect(nextUnconfirmedWeek(DateTime(2026, 12, 23), (w) => w == w18 || w == w25), w1);
  });

  test('R2-U17: dinners of last week are not drafted again while other dishes can take the day', () {
    final pool = dinnerPool();
    final last = {'f0', 'c0', 'c1', 'r0', 's0'};
    for (var seed = 0; seed < 60; seed++) {
      final r = chooseWeek(DraftInput(friday: DateTime(2026, 12, 25), dinners: pool, lastWeekIds: last), seed: seed);
      expect(r.dinners.values.where(last.contains), isEmpty, reason: 'seed $seed: ${r.dinners.values}');
    }
    // without the rule at least one seed repeats (so the test can fail)
    var repeats = 0;
    for (var seed = 0; seed < 60; seed++) {
      repeats += chooseWeek(DraftInput(friday: DateTime(2026, 12, 25), dinners: pool), seed: seed).dinners.values.where(last.contains).length;
    }
    expect(repeats, greaterThan(0));
  });
}
