// R2-C13: day maths is calendar maths. Egypt's clocks go forward at 00:00 on the last Friday of April
// (30 Apr 2027); `subtract(Duration(days: n))` on a local midnight then lands on 23:00 of the day before.
// On a machine whose zone has no DST the checks still hold (they are the contract); on an Egypt machine
// they fail with the old Duration-based code.
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/train/train_models.dart';

void main() {
  test('every day of 2027 maps to a Friday week start at local midnight', () {
    for (var d = DateTime(2027, 1, 1); d.year == 2027; d = DateTime(d.year, d.month, d.day + 1)) {
      final w = prepWeekStart(d);
      expect(w.weekday, DateTime.friday, reason: '$d');
      expect(w, DateTime(w.year, w.month, w.day), reason: '$d'); // date-only (01:00 when midnight does not exist)
      expect(daysBetweenDates(w, d), inInclusiveRange(0, 6), reason: '$d');
    }
  });

  test('the 30 Apr 2027 week: start, end and next week are exact dates', () {
    final fri = DateTime(2027, 4, 30);
    expect(prepWeekStart(DateTime(2027, 5, 1)), fri);
    expect(prepWeekStart(DateTime(2027, 5, 6)), fri);
    expect(prepWeekStart(DateTime(2027, 4, 29)), DateTime(2027, 4, 23));
    expect(planningWeekStart(DateTime(2027, 4, 29)), fri); // Thursday opens the coming week
    expect(addDays(DateTime(2027, 4, 23), 7), fri);
    expect(addDays(fri, -7), DateTime(2027, 4, 23));
    expect(addDays(fri, 6), DateTime(2027, 5, 6));
    expect(addDays(DateTime(2027, 4, 29, 9, 30), 1), DateTime(2027, 4, 30, 9, 30)); // time of day kept
  });

  test('program day and training week do not slip over the change', () {
    final start = DateTime(2027, 4, 23);
    expect(programClock(start, DateTime(2027, 5, 7)).day, 15);
    expect(programClock(start, DateTime(2027, 5, 7)).week, 3);
    expect(trainingWeek(start, DateTime(2027, 5, 7)), 3);
    expect(daysBetweenDates(DateTime(2027, 4, 29), DateTime(2027, 5, 1)), 2);
  });
}
