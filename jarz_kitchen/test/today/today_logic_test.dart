import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/today/today_logic.dart';

void main() {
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
}
