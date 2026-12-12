import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/track/reminders_config.dart';
import 'package:jarz_kitchen/features/track/trend_math.dart';

void main() {
  final d0 = DateTime(2026, 9, 15);
  DateTime day(int n) => DateTime(2026, 9, 15 + n);

  group('ewmaTrend', () {
    test('first point seeds the trend', () {
      final t = ewmaTrend([WeightPoint(d0, 148)]);
      expect(t.single.trend, 148);
    });

    test('smooths a noisy reading and follows a real drop', () {
      final t = ewmaTrend([WeightPoint(day(0), 148), WeightPoint(day(1), 149.5), WeightPoint(day(2), 147.5)]);
      expect(t[1].trend, closeTo(148.15, 0.001)); // 148 + 0.1 * 1.5
      expect(t[1].trend, lessThan(149.5));
      expect(t[2].trend, lessThan(t[1].trend));
    });

    test('a gap weighs a new reading more (time-aware)', () {
      final a = ewmaTrend([WeightPoint(day(0), 148), WeightPoint(day(1), 146)]);
      final b = ewmaTrend([WeightPoint(day(0), 148), WeightPoint(day(7), 146)]);
      expect(b.last.trend, lessThan(a.last.trend));
      expect(b.last.trend, closeTo(148 - 2 * (1 - 0.9 * 0.9 * 0.9 * 0.9 * 0.9 * 0.9 * 0.9), 0.001));
    });

    test('same-day readings are averaged; unsorted input is fine', () {
      final t = ewmaTrend([WeightPoint(day(1), 147), WeightPoint(day(0), 148), WeightPoint(day(0), 150)]);
      expect(t.length, 2);
      expect(t.first.kg, 149);
    });

    test('empty input', () => expect(ewmaTrend(const []), isEmpty));
  });

  group('ratePerWeek', () {
    test('null with too little data', () {
      expect(ratePerWeek(ewmaTrend([WeightPoint(day(0), 148), WeightPoint(day(2), 147)])), isNull);
    });

    test('losing 1 kg a week reads about -1', () {
      final pts = [for (var i = 0; i <= 28; i += 7) WeightPoint(day(i), 148 - i / 7)];
      final r = ratePerWeek(ewmaTrend(pts, alpha: 1.0))!; // alpha 1 = no smoothing
      expect(r, closeTo(-1, 0.05));
    });
  });

  test('bmi', () {
    expect(bmi(148, 182)!, closeTo(44.7, 0.05));
    expect(bmi(null, 182), isNull);
    expect(bmi(70, 0), isNull);
  });

  test('goalProgress and daysToGoal', () {
    expect(goalProgress(148, 130, 100), closeTo(0.375, 0.001));
    expect(goalProgress(148, 160, 100), 0); // clamped, no guilt
    expect(daysToGoal(130, 100, -0.75), 280);
    expect(daysToGoal(130, 100, 0.5), isNull);
    expect(daysToGoal(130, 100, null), isNull);
  });

  group('step tiers', () {
    test('start at 4,000 with no data', () => expect(stepTier(null).target, 4000));
    test('below first tier stays', () => expect(stepTier(3900).target, 4000));
    test('beating 4,000 moves to 5,500', () => expect(stepTier(4000).target, 5500));
    test('beating 5,500 moves to 7,000', () => expect(stepTier(5600).target, 7000));
    test('top reached stays at 7,000', () {
      final s = stepTier(8000);
      expect(s.target, 7000);
      expect(s.topReached, isTrue);
      expect(stepTier(6000).topReached, isFalse);
    });

    test('averageSteps ignores missing days', () {
      final end = DateTime(2026, 12, 8);
      final m = {end: 6000, end.subtract(const Duration(days: 1)): 4000, end.subtract(const Duration(days: 9)): 99999};
      expect(averageSteps(m, end), 5000);
      expect(averageSteps({}, end), isNull);
    });
  });

  test('adherence ignores skipped and eaten out', () {
    final a = adherence(['cooked', 'cooked', 'planned', 'skipped', 'eaten_out']);
    expect(a.planned, 3);
    expect(a.cooked, 2);
    expect(a.ratio, closeTo(2 / 3, 0.001));
    expect(adherence(const []).ratio, 0);
  });

  group('RemindersConfig', () {
    test('defaults', () {
      final c = RemindersConfig.parse(null);
      expect(c.weighIn.weekday, DateTime.friday);
      expect(c.weighIn.hour, 8);
      expect(c.rateDinner.hour, 21);
      expect(c.rateDinner.weekday, isNull);
      expect(c.planWeek.weekday, DateTime.thursday);
      expect(c.planWeek.hour, 19);
    });

    test('round trip and partial / broken json', () {
      final c = RemindersConfig(weighIn: const ReminderSlot(weekday: DateTime.saturday, hour: 7, minute: 30), enabled: false);
      final back = RemindersConfig.parse(c.encode());
      expect(back.enabled, isFalse);
      expect(back.weighIn.weekday, DateTime.saturday);
      expect(back.weighIn.minute, 30);
      expect(RemindersConfig.parse('{"weighIn":{"hour":99}}').weighIn.hour, 8);
      expect(RemindersConfig.parse('not json').planWeek.hour, 19);
    });
  });
  group('chart axes', () {
    test('y interval is a whole number and gives few labels', () {
      expect(niceYInterval(3), 1);
      expect(niceYInterval(6), 2);
      expect(niceYInterval(14), 5);
      expect(niceYInterval(0), 1);
      for (final r in [1.5, 4.0, 9.0, 23.0, 60.0]) {
        final step = niceYInterval(r);
        expect(step, step.roundToDouble());
        expect(r / step, lessThanOrEqualTo(5.01));
      }
    });

    test('x labels never crowd the last one', () {
      expect(dayAxisInterval(90, maxLabels: 3), 45);
      expect(dayAxisInterval(10), 4);
      expect(showDayLabel(0, 10, 4), isTrue);
      expect(showDayLabel(10, 10, 4), isTrue);
      expect(showDayLabel(8, 10, 4), isFalse); // 2 days from the end, interval 4
      expect(showDayLabel(4, 10, 4), isTrue);
    });

    test('x label never names a day past the last data point', () {
      final origin = DateTime(2026, 12, 12);
      // one point: axis is 1 day long, but only day 0 has data
      expect(dayAxisLabelDate(origin, 0, 0), DateTime(2026, 12, 12));
      expect(dayAxisLabelDate(origin, 1, 0), isNull);
      // several points: the last label is the last point's date, month rollover by calendar day
      expect(dayAxisLabelDate(origin, 20, 20), DateTime(2027, 1, 1));
      expect(dayAxisLabelDate(origin, 21, 20), isNull);
      expect(dayAxisLabelDate(origin, 10, 20), DateTime(2026, 12, 22));
    });
  });
}
