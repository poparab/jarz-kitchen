// R2-C13: day maths is calendar maths. Egypt's clocks go forward at 00:00 on the last Friday of April
// (30 Apr 2027); `subtract(Duration(days: n))` on a local midnight then lands on 23:00 of the day before.
// On a machine whose zone has no DST the checks still hold (they are the contract); on an Egypt machine
// they fail with the old Duration-based code.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart' show freezerShelfDays;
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

  // R3-B6: the checks above only bite on a machine in Egypt's zone. This one reads the source, so it fails on
  // any machine when a day count or a day shift goes through a 24 h Duration again.
  test('R3-B6: no Duration(days) shift and no local-midnight difference().inDays in the app code', () {
    final bad = <String>[];
    // R4-B13: the pattern spans lines (\s matches a newline) and also catches Duration(hours: 24 * n)
    final shift = RegExp(r'\.(add|subtract)\(\s*(const\s+)?Duration\(\s*(days:|hours:\s*24)');
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.replaceAll('\\', '/').endsWith('core/providers.dart') || f.path.endsWith('.g.dart')) continue;
      final lines = f.readAsLinesSync();
      final whole = lines.where((l) => !l.trimLeft().startsWith('//')).join('\n');
      for (final m in shift.allMatches(whole)) {
        bad.add('${f.path}: ${whole.substring(m.start, (m.end + 30).clamp(0, whole.length)).replaceAll('\n', ' ')}');
      }
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        if (l.contains('.difference(') && l.contains('.inDays') && !l.contains('DateTime.utc') && !l.contains('daysBetween')) {
          // a difference of two UTC dates built on the previous lines (trend_math) is fine
          final ctx = lines.sublist(i >= 3 ? i - 3 : 0, i + 1).join(' ');
          if (!ctx.contains('DateTime.utc')) bad.add('${f.path}:${i + 1}: $l'.trim());
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(12).join('\n'));
  });

  test('R3-B6: freezer day maths over the 30 Apr 2027 change', () {
    final packed = DateTime(2027, 4, 29);
    // use-by of a bag packed the day before the change: the shelf days count as calendar days
    expect(planStorage(proteinType: 'beef', packedOn: packed, cookDay: DateTime(2027, 5, 1)).useBy, DateTime(2027, 5, 2));
    expect(planStorage(proteinType: 'beef', packedOn: packed, cookDay: DateTime(2027, 5, 20)).useBy, addDays(packed, freezerShelfDays));
    expect(expiryOf(DateTime(2027, 5, 1), DateTime(2027, 4, 30)), Expiry.soon);
    expect(expiryOf(DateTime(2027, 5, 1), DateTime(2027, 5, 1)), Expiry.today);
    final b = FreezerBag(id: 'b', updatedAt: DateTime(2027, 4, 1), deleted: false, label: 'x', packedOn: packed, location: 'freezer', status: 'frozen', emergencyBuffer: false, protein: 'Chicken', useBy: DateTime(2027, 7, 1));
    expect(thawedUseBy(b, DateTime(2027, 4, 29)), DateTime(2027, 5, 1));
  });
}
