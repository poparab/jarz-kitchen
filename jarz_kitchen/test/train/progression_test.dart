import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/train/progression.dart';

List<SetResult> sets(int n, int reps, double w, {int rir = 2, bool completed = true}) =>
    List.generate(n, (_) => SetResult(reps: reps, weightKg: w, rir: rir, completed: completed));

void main() {
  group('suggestNext', () {
    test('no history starts light', () {
      final s = suggestNext(history: [], repsMin: 8, repsMax: 12, plannedSets: 3);
      expect(s.action, ProgressAction.start);
      expect(s.targetReps, 8);
    });

    test('top of range with RIR 2 increases to next dumbbell step', () {
      final s = suggestNext(history: [sets(3, 12, 10)], repsMin: 8, repsMax: 12, plannedSets: 3, step: 2, maxKg: 20);
      expect(s.action, ProgressAction.increase);
      expect(s.weightKg, 12); // 10 * 1.05 = 10.5 rounds to 10, so one step up
      expect(s.targetReps, 8);
    });

    test('5% jump rounds to the available increment', () {
      final s = suggestNext(history: [sets(3, 12, 60)], repsMin: 8, repsMax: 12, plannedSets: 3, step: 5, maxKg: 200);
      expect(s.weightKg, 65);
    });

    test('RIR below 2 holds the load', () {
      final s = suggestNext(history: [sets(3, 12, 10, rir: 1)], repsMin: 8, repsMax: 12, plannedSets: 3);
      expect(s.action, ProgressAction.hold);
      expect(s.weightKg, 10);
    });

    test('not all sets at the top holds and keeps rep target', () {
      final s = suggestNext(history: [[...sets(2, 12, 10), ...sets(1, 10, 10)]], repsMin: 8, repsMax: 12, plannedSets: 3);
      expect(s.action, ProgressAction.hold);
      expect(s.weightKg, 10);
      expect(s.targetReps, 11); // weakest set was 10, so aim one more
    });

    test('capped at the heaviest dumbbell', () {
      final s = suggestNext(history: [sets(3, 12, 20)], repsMin: 8, repsMax: 12, plannedSets: 3, step: 2, maxKg: 20);
      expect(s.action, ProgressAction.hold);
      expect(s.weightKg, 20);
    });

    test('two missed sessions regress about 10 percent', () {
      final miss = [...sets(2, 8, 20), ...sets(1, 5, 20)];
      final s = suggestNext(history: [miss, miss], repsMin: 8, repsMax: 12, plannedSets: 3, step: 2, maxKg: 40);
      expect(s.action, ProgressAction.regress);
      expect(s.weightKg, 18);
    });

    test('one missed session only holds', () {
      final miss = [...sets(2, 8, 20), ...sets(1, 5, 20)];
      final s = suggestNext(history: [miss, sets(3, 10, 20)], repsMin: 8, repsMax: 12, plannedSets: 3);
      expect(s.action, ProgressAction.hold);
    });

    test('deload week is 40 percent lighter with the same reps', () {
      expect(isDeloadWeek(4), isFalse);
      expect(isDeloadWeek(5), isTrue);
      expect(isDeloadWeek(10), isTrue);
      final s = suggestNext(history: [sets(3, 10, 20)], repsMin: 8, repsMax: 12, plannedSets: 3, step: 2, week: 5);
      expect(s.action, ProgressAction.deload);
      expect(s.weightKg, 12);
      expect(s.targetReps, 10);
    });

    test('bodyweight at top of range suggests a harder variation', () {
      final s = suggestNext(history: [List.generate(3, (_) => const SetResult(reps: 15, rir: 3))], repsMin: 10, repsMax: 15, plannedSets: 3);
      expect(s.action, ProgressAction.harder);
    });
  });

  group('roundToStep', () {
    test('rounds and never goes negative', () {
      expect(roundToStep(11.5, 2.5), 12.5);
      expect(roundToStep(0.4, 2), 0);
    });
  });

  group('swim', () {
    test('first swim uses the base rounded to laps', () {
      expect(suggestSwimMeters(history: [], baseMeters: 100), 100);
    });

    test('completed session adds about 10 percent in lap steps', () {
      final h = [const SwimResult(plannedMeters: 200, doneMeters: 200, allCompleted: true)];
      expect(suggestSwimMeters(history: h, baseMeters: 100), 225); // 220 -> 225
    });

    test('small distances still move up at least one lap', () {
      final h = [const SwimResult(plannedMeters: 50, doneMeters: 50, allCompleted: true)];
      expect(suggestSwimMeters(history: h, baseMeters: 50), 75);
    });

    test('incomplete session eases at most 10 percent and never above the plan', () {
      final h = [const SwimResult(plannedMeters: 200, doneMeters: 100, allCompleted: false)];
      expect(suggestSwimMeters(history: h, baseMeters: 100), 175); // 0.9*200 = 180 -> 175
    });

    test('a streak of misses never falls below 70 percent of the best plan', () {
      final h = [
        const SwimResult(plannedMeters: 150, doneMeters: 50, allCompleted: false),
        const SwimResult(plannedMeters: 175, doneMeters: 50, allCompleted: false),
        const SwimResult(plannedMeters: 200, doneMeters: 200, allCompleted: true),
      ];
      expect(suggestSwimMeters(history: h, baseMeters: 100), greaterThanOrEqualTo(150)); // floor = 0.7*200 = 140 -> 150
      expect(suggestSwimMeters(history: h, baseMeters: 100), lessThanOrEqualTo(150));
    });

    test('timed items use their own unit', () {
      final h = [const SwimResult(plannedMeters: 900, doneMeters: 900, allCompleted: true)];
      expect(suggestSwimMeters(history: h, baseMeters: 600, unit: 30), 990);
    });
  });
}
