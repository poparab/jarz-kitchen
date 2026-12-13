// Pure progression logic (no Flutter, no database). Unit-tested in test/train/.
//
// Strength: double progression. Hit the TOP of the rep range on every planned set with at least
// 2 reps in reserve -> add about 5% load (never less than one equipment step). Otherwise hold.
// Two missed sessions in a row -> regress 10%. Every 5th week is a deload (-40% load, same reps).
// Swim: +10% distance per week when everything was completed; after an incomplete session the next
// target eases (never more than 10% down, never below 70% of the best planned distance).
import 'dart:math' as math;

/// One logged set of an exercise.
class SetResult {
  final int? reps;
  final double? weightKg;
  final int? rir;
  final bool completed;
  const SetResult({this.reps, this.weightKg, this.rir, this.completed = true});
}

/// Load increments of the user's equipment. Parsed from Settings `train.equipment`.
class LoadSteps {
  final double dumbbellStepKg;
  final double maxDumbbellKg;
  final double machineStepKg;
  final double maxMachineKg;
  const LoadSteps({this.dumbbellStepKg = 2, this.maxDumbbellKg = 20, this.machineStepKg = 5, this.maxMachineKg = 200});

  factory LoadSteps.fromJson(Map<String, dynamic>? j) {
    double d(String k, double def) {
      final v = j?[k];
      if (v is num && v > 0) return v.toDouble();
      return def;
    }

    return LoadSteps(
      dumbbellStepKg: d('dumbbellStepKg', 2),
      maxDumbbellKg: d('maxDumbbellKg', 20),
      machineStepKg: d('machineStepKg', 5),
      maxMachineKg: d('maxMachineKg', 200),
    );
  }
}

enum ProgressAction { start, increase, hold, regress, deload, harder }

class Suggestion {
  final double weightKg;
  final int targetReps;
  final ProgressAction action;
  final String reason;

  /// Arabic wording of [reason] (null: show the English one).
  final String? reasonAr;
  const Suggestion(this.weightKg, this.targetReps, this.action, this.reason, {this.reasonAr});
}

/// Deload every 5th week (weeks are 1-based).
bool isDeloadWeek(int week) => week >= 5 && week % 5 == 0;

/// R8-U6: the "Week N is a deload" chip needs a deload week AND something logged: a programme that was never trained has
/// nothing to ease off.
bool showDeloadChip(int week, int loggedSessions) => isDeloadWeek(week) && loggedSessions > 0;

/// Round [kg] to the nearest multiple of [step] (never below 0).
double roundToStep(double kg, double step) {
  if (step <= 0) return kg;
  return math.max(0, (kg / step).round() * step);
}

double _floorToStep(double kg, double step) => step <= 0 ? kg : math.max(0, (kg / step).floor() * step);

/// Did the session hit the top of the range on all planned sets, with reps left in reserve?
bool hitTop(List<SetResult> sets, int repsMax, int plannedSets) {
  if (sets.length < plannedSets) return false;
  return sets.every((s) => s.completed && (s.reps ?? 0) >= repsMax && (s.rir ?? 2) >= 2);
}

/// Did the session miss the bottom of the range (or skip sets)?
bool missedBottom(List<SetResult> sets, int repsMin, int plannedSets) {
  if (sets.length < plannedSets) return true;
  return sets.any((s) => !s.completed || (s.reps ?? 0) < repsMin);
}

double? _workingWeight(List<SetResult> sets) {
  final w = sets.where((s) => s.completed && (s.weightKg ?? 0) > 0).map((s) => s.weightKg!).toList();
  if (w.isEmpty) return null;
  w.sort();
  return w.last;
}

/// Next-session suggestion for one exercise.
///
/// [history] holds earlier sessions of this exercise, most recent FIRST (each is its list of sets).
/// [step]/[maxKg] are the equipment increment and ceiling for this exercise (0 step = bodyweight).
Suggestion suggestNext({
  required List<List<SetResult>> history,
  required int repsMin,
  required int repsMax,
  required int plannedSets,
  double step = 2,
  double maxKg = 200,
  int week = 1,
}) {
  final withData = history.where((h) => h.isNotEmpty).toList();
  if (withData.isEmpty) {
    return Suggestion(0, repsMin, ProgressAction.start, 'First time: pick a light load you can do $repsMax times easily.',
        reasonAr: 'أول مرة: اختار وزن خفيف تقدر تعمله $repsMax مرات بسهولة.');
  }
  final last = withData.first;
  final lastW = _workingWeight(last);

  // Base (non-deload) suggestion.
  late Suggestion base;
  if (lastW == null) {
    // Bodyweight or band work: progress by reps, then by a harder variation.
    if (hitTop(last, repsMax, plannedSets)) {
      base = Suggestion(0, repsMax, ProgressAction.harder, 'You hit $repsMax reps on every set with reps to spare. Try the harder variation.',
          reasonAr: 'وصلت لـ $repsMax عدّات في كل مجموعة ومعاك طاقة زيادة. جرّب النسخة الأصعب.');
    } else {
      final worst = last.map((s) => s.reps ?? 0).reduce(math.min);
      final target = math.min(repsMax, math.max(repsMin, worst + 1));
      base = Suggestion(0, target, ProgressAction.hold, 'Aim for $target reps on every set.', reasonAr: 'استهدف $target عدّات في كل مجموعة.');
    }
  } else if (hitTop(last, repsMax, plannedSets)) {
    var next = roundToStep(lastW * 1.05, step);
    if (next <= lastW) next = lastW + step;
    if (next > maxKg) {
      base = Suggestion(lastW, repsMax, ProgressAction.hold, 'At your heaviest ${_fmt(maxKg)} kg. Slow the lowering to 3 seconds or add a set.',
          reasonAr: 'وصلت لأتقل وزن ${_fmt(maxKg)} كجم. نزّل ببطء 3 ثواني أو ضيف مجموعة.');
    } else {
      base = Suggestion(next, repsMin, ProgressAction.increase, 'Top of the range on every set with reps in reserve: go up to ${_fmt(next)} kg.',
          reasonAr: 'وصلت لأعلى عدّات في كل مجموعة ومعاك طاقة: اطلع لـ ${_fmt(next)} كجم.');
    }
  } else if (withData.length >= 2 && missedBottom(last, repsMin, plannedSets) && missedBottom(withData[1], repsMin, plannedSets)) {
    var next = _floorToStep(lastW * 0.9, step);
    if (next >= lastW) next = math.max(0, lastW - step);
    base = Suggestion(next, repsMax, ProgressAction.regress, 'Two tough sessions in a row: ease back to ${_fmt(next)} kg and rebuild.',
        reasonAr: 'تمرينين صعبين ورا بعض: ارجع لـ ${_fmt(next)} كجم وابني من جديد.');
  } else {
    final worst = last.map((s) => s.reps ?? 0).reduce(math.min);
    final target = math.min(repsMax, math.max(repsMin, worst + 1));
    base = Suggestion(lastW, target, ProgressAction.hold, 'Stay at ${_fmt(lastW)} kg and add a rep or two, aiming for $repsMax on every set.',
        reasonAr: 'خليك على ${_fmt(lastW)} كجم وزوّد عدّة أو اتنين، والهدف $repsMax في كل مجموعة.');
  }

  if (isDeloadWeek(week)) {
    // Same reps as the last session, just lighter.
    final sameReps = math.min(repsMax, math.max(repsMin, last.map((s) => s.reps ?? 0).reduce(math.min)));
    if (base.weightKg <= 0) {
      return Suggestion(0, sameReps, ProgressAction.deload, 'Deload week: keep it easy, 2 sets are plenty.', reasonAr: 'أسبوع تخفيف: خليه سهل، مجموعتين كفاية.');
    }
    final dl = roundToStep(base.weightKg * 0.6, step);
    return Suggestion(dl, sameReps, ProgressAction.deload, 'Deload week: 40% lighter (${_fmt(dl)} kg), same reps. Recovery builds strength.',
        reasonAr: 'أسبوع تخفيف: أخف بـ 40% (${_fmt(dl)} كجم) بنفس العدّات. الراحة بتبني القوة.');
  }
  return base;
}

/// Pretty kg: 12 not 12.0, 12.5 stays.
String _fmt(double kg) => kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(1);

// ---------------------------------------------------------------------------------------------
// Swim

/// One earlier swim session, as planned and as done (meters).
class SwimResult {
  final double plannedMeters;
  final double doneMeters;
  final bool allCompleted;
  const SwimResult({required this.plannedMeters, required this.doneMeters, required this.allCompleted});
}

const double poolLapMeters = 25;

double _roundTo(double m, double unit) => math.max(unit, (m / unit).round() * unit);

/// Next swim target (meters, or seconds for timed items with [unit] = 30). [history] most recent FIRST.
/// [base] is the program's start amount.
///
/// Completed session: +10% (at least one unit), rounded to [unit] (a 25 m lap by default).
/// Incomplete session: ease to what was actually done but at most 10% down, and never below 70% of
/// the best planned amount so far, so a few bad days never snowball.
double suggestSwimMeters({required List<SwimResult> history, required double baseMeters, double unit = poolLapMeters}) {
  if (history.isEmpty) return _roundTo(baseMeters, unit);
  final last = history.first;
  final best = history.map((h) => h.plannedMeters).fold<double>(baseMeters, math.max);
  final floor = _roundTo(best * 0.7, unit);
  if (last.allCompleted) {
    final up = _roundTo(last.plannedMeters * 1.10, unit);
    return up > last.plannedMeters ? up : last.plannedMeters + unit;
  }
  final eased = math.max(last.doneMeters, last.plannedMeters * 0.9);
  final r = _roundTo(eased, unit);
  return math.min(last.plannedMeters, math.max(r, floor));
}
