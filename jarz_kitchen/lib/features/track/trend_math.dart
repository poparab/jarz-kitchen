// Pure maths for the Track screen: weight trend, rate, BMI, step tiers, adherence.
// No Flutter, no database: unit-tested in test/track/.
import 'dart:math' as math;
import '../../core/providers.dart' show addDays;

class WeightPoint {
  final DateTime day;
  final double kg;
  const WeightPoint(this.day, this.kg);
}

class TrendPoint {
  final DateTime day;
  final double kg;
  final double trend;
  const TrendPoint(this.day, this.kg, this.trend);
}

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

/// Days between two calendar dates, DST-safe.
int daysBetween(DateTime a, DateTime b) {
  final x = DateTime.utc(a.year, a.month, a.day);
  final y = DateTime.utc(b.year, b.month, b.day);
  return y.difference(x).inDays;
}

/// Exponentially weighted moving average, time-aware: [alpha] is the weight of a new reading
/// after one day, so a gap of n days weighs 1-(1-alpha)^n. The first point seeds the trend.
/// Several readings on the same day are averaged first. Input need not be sorted.
List<TrendPoint> ewmaTrend(List<WeightPoint> points, {double alpha = 0.1}) {
  if (points.isEmpty) return const [];
  final byDay = <DateTime, List<double>>{};
  for (final p in points) {
    byDay.putIfAbsent(_d(p.day), () => []).add(p.kg);
  }
  final days = byDay.keys.toList()..sort();
  final out = <TrendPoint>[];
  double? trend;
  DateTime? prev;
  for (final day in days) {
    final list = byDay[day]!;
    final kg = list.reduce((a, b) => a + b) / list.length;
    if (trend == null) {
      trend = kg;
    } else {
      final gap = math.max(1, daysBetween(prev!, day));
      final w = 1 - math.pow(1 - alpha, gap);
      trend = trend + w * (kg - trend);
    }
    prev = day;
    out.add(TrendPoint(day, kg, trend));
  }
  return out;
}

/// Trend change per week (kg/week, negative = losing) over the last [windowDays] of the trend.
/// Null when the data spans less than [minDays] days.
double? ratePerWeek(List<TrendPoint> trend, {int windowDays = 14, int minDays = 5}) {
  if (trend.length < 2) return null;
  final last = trend.last;
  TrendPoint? base;
  for (final p in trend) {
    if (daysBetween(p.day, last.day) <= windowDays) {
      base = p;
      break;
    }
  }
  base ??= trend.first;
  final span = daysBetween(base.day, last.day);
  if (span < minDays) return null;
  return (last.trend - base.trend) / span * 7;
}

double? bmi(double? kg, double? heightCm) {
  if (kg == null || heightCm == null || heightCm <= 0) return null;
  final m = heightCm / 100;
  return kg / (m * m);
}

/// Share of the way from start to goal, 0..1 (clamped). Null if start == goal or missing.
double? goalProgress(double? start, double? now, double? goal) {
  if (start == null || now == null || goal == null || start == goal) return null;
  return ((start - now) / (start - goal)).clamp(0.0, 1.0);
}

/// Projected days until [goal] at the current [rate] (kg/week); null when not heading there.
int? daysToGoal(double now, double goal, double? rate) {
  if (rate == null || rate == 0) return null;
  final remaining = goal - now;
  if (remaining.sign != rate.sign) return null;
  return (remaining / rate * 7).round().abs();
}

// ---------------------------------------------------------------- steps tiers

const stepTiers = [4000, 5500, 7000];

class StepTierStatus {
  /// Index into [stepTiers] of the target the person is working on now.
  final int index;
  final int target;
  final bool topReached;
  final double? average;
  const StepTierStatus(this.index, this.target, this.topReached, this.average);
}

/// Mean of the steps in the last [days] days ending at [end] (days without data are ignored).
double? averageSteps(Map<DateTime, int> stepsByDay, DateTime end, {int days = 7}) {
  final e = _d(end);
  final vals = <int>[];
  for (var i = 0; i < days; i++) {
    final v = stepsByDay[addDays(e, -i)];
    if (v != null && v > 0) vals.add(v);
  }
  if (vals.isEmpty) return null;
  return vals.reduce((a, b) => a + b) / vals.length;
}

/// The current tier target: start at 4,000; once the 7-day average beats a tier the target moves
/// up (4,000 -> 5,500 -> 7,000). At the top tier it stays at 7,000.
StepTierStatus stepTier(double? sevenDayAverage) {
  final avg = sevenDayAverage;
  var i = 0;
  if (avg != null) {
    while (i < stepTiers.length - 1 && avg >= stepTiers[i]) {
      i++;
    }
  }
  final top = avg != null && avg >= stepTiers.last;
  return StepTierStatus(i, stepTiers[i], top, avg);
}

// ---------------------------------------------------------------- adherence

class Adherence {
  final int planned; // dinners planned that week (excluding skipped / eaten out)
  final int cooked;
  const Adherence(this.planned, this.cooked);
  double get ratio => planned == 0 ? 0 : cooked / planned;
}

/// [statuses] are PlanEntry.status values of that week's dinners.
/// Skipped and eaten-out dinners do not count against the cook.
Adherence adherence(Iterable<String> statuses) {
  var planned = 0, cooked = 0;
  for (final s in statuses) {
    if (s == 'skipped' || s == 'eaten_out') continue;
    planned++;
    if (s == 'cooked') cooked++;
  }
  return Adherence(planned, cooked);
}

/// Whole-number gridline interval (1, 2, 5, 10, 20, 50 ...) giving at most [maxTicks] labels over [range].
double niceYInterval(double range, {int maxTicks = 5}) {
  if (range <= 0) return 1;
  final raw = range / maxTicks;
  var step = 1.0;
  while (true) {
    for (final m in const [1.0, 2.0, 5.0]) {
      if (step * m >= raw) return step * m;
    }
    step *= 10;
  }
}

/// X-axis tick interval (days) so that at most [maxLabels] labels fit.
double dayAxisInterval(double maxX, {int maxLabels = 4}) => math.max(1, (maxX / (maxLabels - 1)).ceilToDouble());

/// Whether the x label at [v] fits: the first and the last always show; a label that sits closer than
/// 60% of [interval] to the end label is dropped so dates never overlap.
bool showDayLabel(double v, double maxX, double interval) => v == 0 || v >= maxX || (maxX - v) >= interval * 0.6;

/// Calendar date of the x label at [v] on an axis that starts at [origin] (day 0), or null when the
/// label would sit past the last data point ([lastOffset] days after [origin]). A one-point chart has
/// [lastOffset] 0 but an axis of 1 day, so the label at day 1 must not show a date with no data.
DateTime? dayAxisLabelDate(DateTime origin, double v, int lastOffset) {
  final d = v.round();
  if (d < 0 || d > lastOffset) return null;
  return DateTime(origin.year, origin.month, origin.day + d); // calendar days: no DST drift
}
