import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';

void main() {
  test('planningWeekStart: Thursday opens next week, every other day the current Friday', () {
    final fri = DateTime(2026, 12, 11); // Friday
    expect(fri.weekday, DateTime.friday);
    expect(planningWeekStart(DateTime(2026, 12, 10, 18)), DateTime(2026, 12, 11)); // Thu -> next Fri
    expect(planningWeekStart(DateTime(2026, 12, 11)), fri); // Fri
    expect(planningWeekStart(DateTime(2026, 12, 16)), fri); // Wed
    expect(planningWeekStart(DateTime(2026, 12, 17)), DateTime(2026, 12, 18)); // Thu
    expect(planningWeekStart(DateTime(2026, 12, 12)), fri); // Sat
  });

  test('mid-week day: picker weekdays round-trip through the stored weekday', () {
    for (final w in midweekPickableWeekdays) {
      expect(weekdayOfDayIndex(midweekIndexFromWeekday(w)), w);
    }
    expect(midweekIndexFromWeekday(null), defaultMidweekIndex);
    expect(weekdayOfDayIndex(defaultMidweekIndex), DateTime.tuesday);
    expect(midweekPickableWeekdays, isNot(contains(DateTime.friday)));
    expect(midweekPickableWeekdays, isNot(contains(DateTime.saturday)));
  });
}
