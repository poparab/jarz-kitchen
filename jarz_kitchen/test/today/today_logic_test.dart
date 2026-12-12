import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/today/today_logic.dart';
import 'package:jarz_kitchen/features/train/train_models.dart';

void main() {
  trainTodayTests();
  group('trainForWeekday', () {
    test('map keyed by day names', () {
      const j = '{"mon":"Home A","wed":"Home B","fri":"rest","sat":{"mode":"swim","name":"Swim"}}';
      expect(trainForWeekday(j, DateTime.monday)!.label, 'Home A');
      expect(trainForWeekday(j, DateTime.monday)!.mode, 'home');
      expect(trainForWeekday(j, DateTime.friday), isNull);
      expect(trainForWeekday(j, DateTime.tuesday), isNull);
      expect(trainForWeekday(j, DateTime.saturday)!.mode, 'swim');
    });

    test('map keyed by numbers inside days', () {
      const j = '{"days":{"1":{"name":"Push","mode":"gym"},"3":"Pool swim"}}';
      expect(trainForWeekday(j, 1)!.mode, 'gym');
      expect(trainForWeekday(j, 3)!.mode, 'swim');
    });

    test('list of 7, Monday first', () {
      const j = '["Home A", null, "Home B", "rest", null, "Swim", null]';
      expect(trainForWeekday(j, DateTime.monday)!.label, 'Home A');
      expect(trainForWeekday(j, DateTime.thursday), isNull);
      expect(trainForWeekday(j, DateTime.saturday)!.mode, 'swim');
    });

    test('list of objects with weekday', () {
      const j = '[{"weekday":2,"name":"Legs","mode":"home"}]';
      expect(trainForWeekday(j, 2)!.label, 'Legs');
      expect(trainForWeekday(j, 4), isNull);
    });

    test('missing or broken schedule', () {
      expect(trainForWeekday(null, 1), isNull);
      expect(trainForWeekday('', 1), isNull);
      expect(trainForWeekday('oops', 1), isNull);
    });
  });

  test('greeting', () {
    expect(greetingFor(7), 'Good morning');
    expect(greetingFor(14), 'Good afternoon');
    expect(greetingFor(21), 'Good evening');
  });

  group('showWeighInCard', () {
    final fri = DateTime(2026, 12, 4, 9); // Friday
    final tue = DateTime(2026, 12, 8, 9);
    test('Friday without a weigh-in today', () {
      expect(showWeighInCard(now: fri, weighInDays: [DateTime(2026, 11, 27)]), isTrue);
    });
    test('hidden once weighed today', () {
      expect(showWeighInCard(now: fri, weighInDays: [DateTime(2026, 12, 4)]), isFalse);
    });
    test('midweek shows only when nothing logged this prep week', () {
      expect(showWeighInCard(now: tue, weighInDays: [DateTime(2026, 11, 27)]), isTrue);
      expect(showWeighInCard(now: tue, weighInDays: [DateTime(2026, 12, 5)]), isFalse);
      expect(showWeighInCard(now: tue, weighInDays: const []), isTrue);
    });
  });
  dinnerActionTests();
}

void dinnerActionTests() {
  group('dinner primary action', () {
    test('cook before cooking and before 20:30', () {
      expect(dinnerPrimaryAction(status: 'planned', now: DateTime(2026, 12, 9, 19, 0)), 'cook');
    });
    test('rate once cooked or after 20:30', () {
      expect(dinnerPrimaryAction(status: 'cooked', now: DateTime(2026, 12, 9, 18)), 'rate');
      expect(dinnerPrimaryAction(status: 'planned', now: DateTime(2026, 12, 9, 20, 30)), 'rate');
    });
  });
  group('rate card choice', () {
    final t0 = DateTime(2026, 12, 11, 21);
    test('first unrated candidate wins; tonight first', () {
      expect(firstUnratedIndex([null, null]), 0);
      expect(firstUnratedIndex([t0, null]), 1);
      expect(firstUnratedIndex([t0, t0]), isNull);
      expect(firstUnratedIndex([]), isNull);
    });

    test('confirmation names the dish just rated, not the first candidate', () {
      // [tonight rated earlier, last night rated just now] -> last night (index 1)
      expect(latestRatedIndex([t0, t0.add(const Duration(minutes: 5))]), 1);
      expect(latestRatedIndex([t0.add(const Duration(minutes: 5)), t0]), 0);
      expect(latestRatedIndex([null, t0]), 1);
      expect(latestRatedIndex([null, null]), isNull);
    });
  });

  test('greeting follows the local hour', () {
    expect(greetingFor(8), 'Good morning');
    expect(greetingFor(12), 'Good afternoon');
    expect(greetingFor(17), 'Good afternoon');
    expect(greetingFor(18), 'Good evening');
    expect(greetingFor(22), 'Good evening');
    expect(dayPartFor(0), 'morning');
  });
}

void trainTodayTests() {
  group('trainTodayPlan (same clock + schedule as the Train tab)', () {
    final start = DateTime(2026, 9, 15);
    final mon = DateTime(2026, 12, 14);
    final sun = DateTime(2026, 12, 13);

    test('month 2 with the untouched home default asks for swim days', () {
      final p = trainTodayPlan(TrainSchedule.defaults, programClock(start, mon), mon);
      expect(p.kind, TrainTodayKind.setSwimDays);
      expect(p.week, 13);
    });
    test('acknowledged phase falls back to the schedule', () {
      expect(trainTodayPlan(TrainSchedule.defaults, programClock(start, sun), sun, phaseAck: 'gymSwim').mode, 'home');
    });
    test('a swim day shows the session, other days are rest', () {
      const sch = TrainSchedule(swimDays: [1, 4]);
      expect(trainTodayPlan(sch, programClock(start, mon), mon).mode, 'swim');
      expect(trainTodayPlan(sch, programClock(start, sun), sun).kind, TrainTodayKind.rest);
    });
    test('month 1 with the default schedule shows the home session', () {
      final d = DateTime(2026, 9, 22); // Tuesday
      final p = trainTodayPlan(TrainSchedule.defaults, programClock(start, d), d);
      expect((p.kind, p.mode), (TrainTodayKind.session, 'home'));
    });
  });
}
