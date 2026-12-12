// Train module: settings shapes, swap rules and weekly-summary maths. Pure Dart, unit-tested.
import 'dart:convert';

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import 'progression.dart';

// Settings keys (all in the Settings key/value table).
const kSettingEquipment = 'train.equipment';
const kSettingSchedule = 'train.schedule'; // read by the PLANNER for carb days: keep the shape!
const kSettingSwaps = 'train.swaps';
const kSettingSafetyAck = 'train.safetyAck';
const kSettingDevicePerson = 'device.person';

/// Day 1 of the training programme (yyyy-mm-dd). Defaults to the start of Sprint 01.
const kSettingProgramStart = 'train.programStart';

/// The phase the user chose to stay in after the "month 2" prompt ('gymSwim' = dismissed).
const kSettingPhaseAck = 'train.phaseAck';

const kDoctorNotice =
    'Check with your doctor before starting, especially with high blood pressure, prediabetes or a heart, '
    'joint or breathing problem. Start easy: you should be able to talk during every session, never train to failure.';

const kStopRules =
    'Stop and rest at once for chest pain or pressure, dizziness, fainting, unusual breathlessness, '
    'pain in a joint or palpitations. If it does not settle quickly, seek medical care.';

const kExhaleCue = 'Exhale on the effort. Never hold your breath.';

const kModes = ['home', 'gym', 'swim'];

String modeLabel(String m) => switch (m) { 'home' => 'Home', 'gym' => 'Gym', 'swim' => 'Swim', _ => m };

/// Equipment profile: load increments plus the gear available at home.
class EquipmentProfile {
  final LoadSteps steps;
  final Set<String> home;
  const EquipmentProfile({this.steps = const LoadSteps(), this.home = const {'bodyweight', 'chair', 'wall', 'band', 'dumbbell'}});

  static const defaults = EquipmentProfile();

  /// Always-available gear regardless of the profile.
  static const alwaysHome = {'bodyweight', 'chair', 'wall'};

  factory EquipmentProfile.fromJsonString(String? s) {
    if (s == null || s.isEmpty) return defaults;
    try {
      final j = jsonDecode(s);
      if (j is! Map) return defaults;
      final m = Map<String, dynamic>.from(j);
      final home = (m['home'] is List) ? (m['home'] as List).map((e) => e.toString()).toSet() : defaults.home;
      return EquipmentProfile(steps: LoadSteps.fromJson(m), home: {...home, ...alwaysHome});
    } catch (_) {
      return defaults;
    }
  }

  Map<String, dynamic> toJson() => {
        'dumbbellStepKg': steps.dumbbellStepKg,
        'maxDumbbellKg': steps.maxDumbbellKg,
        'machineStepKg': steps.machineStepKg,
        'maxMachineKg': steps.maxMachineKg,
        'home': home.toList()..sort(),
      };

  String encode() => jsonEncode(toJson());

  EquipmentProfile copyWith({LoadSteps? steps, Set<String>? home}) =>
      EquipmentProfile(steps: steps ?? this.steps, home: home ?? this.home);
}

/// Settings `train.schedule`: {"swimDays":[...],"gymDays":[...],"homeDays":[...]} with DateTime.weekday
/// ints (1 = Monday ... 7 = Sunday). The planner reads swimDays/gymDays to place carb days.
class TrainSchedule {
  final List<int> swimDays;
  final List<int> gymDays;
  final List<int> homeDays;
  const TrainSchedule({this.swimDays = const [], this.gymDays = const [], this.homeDays = const []});

  /// Sensible default until the user edits it: three home days (Sun, Tue, Thu).
  static const defaults = TrainSchedule(homeDays: [2, 4, 7]);

  factory TrainSchedule.fromJsonString(String? s) {
    if (s == null || s.isEmpty) return defaults;
    try {
      final j = jsonDecode(s);
      if (j is! Map) return defaults;
      List<int> l(String k) {
        final raw = j[k];
        if (raw is! List) return <int>[];
        return (raw.whereType<num>().map((e) => e.toInt()).where((d) => d >= 1 && d <= 7).toSet().toList())..sort();
      }
      return TrainSchedule(swimDays: l('swimDays'), gymDays: l('gymDays'), homeDays: l('homeDays'));
    } catch (_) {
      return defaults;
    }
  }

  Map<String, dynamic> toJson() => {'swimDays': swimDays, 'gymDays': gymDays, 'homeDays': homeDays};
  String encode() => jsonEncode(toJson());

  /// Mode planned for a weekday, or null for a rest day. Swim wins over gym over home.
  String? modeFor(int weekday) {
    if (swimDays.contains(weekday)) return 'swim';
    if (gymDays.contains(weekday)) return 'gym';
    if (homeDays.contains(weekday)) return 'home';
    return null;
  }

  TrainSchedule withDay(String mode, int weekday, bool on) {
    List<int> upd(List<int> src) {
      final s = {...src};
      on ? s.add(weekday) : s.remove(weekday);
      return s.toList()..sort();
    }

    return TrainSchedule(
      swimDays: mode == 'swim' ? upd(swimDays) : swimDays,
      gymDays: mode == 'gym' ? upd(gymDays) : gymDays,
      homeDays: mode == 'home' ? upd(homeDays) : homeDays,
    );
  }
}

Map<String, String> decodeSwaps(String? s) {
  if (s == null || s.isEmpty) return {};
  try {
    final j = jsonDecode(s);
    if (j is! Map) return {};
    return j.map((k, v) => MapEntry(k.toString(), v.toString()));
  } catch (_) {
    return {};
  }
}

String encodeSwaps(Map<String, String> m) => jsonEncode(m);

// ---------------------------------------------------------------------------------------------
// Exercise availability and swaps

List<String> exerciseEquipment(Exercise e) => decodeStrings(e.equipmentJson);

/// Is [e] usable in [mode] with the given home equipment?
/// Gym: gymOk. Home: homeOk and every needed item at home. Swim: the swim muscle group.
bool exerciseAvailable(Exercise e, String mode, Set<String> homeEquipment) {
  switch (mode) {
    case 'swim':
      return e.muscle == 'swim';
    case 'gym':
      return e.gymOk && e.muscle != 'swim';
    default:
      if (!e.homeOk || e.muscle == 'swim') return false;
      return exerciseEquipment(e).every(homeEquipment.contains);
  }
}

/// Swap candidates for [current]: same muscle group, low impact, usable with the equipment, listed
/// regressions first, then progressions, then the rest alphabetically.
List<Exercise> swapCandidates(Exercise current, List<Exercise> all, String mode, Set<String> homeEquipment) {
  final reg = decodeStrings(current.regressionsJson);
  final prog = decodeStrings(current.progressionsJson);
  final out = all
      .where((e) => e.id != current.id && e.lowImpact && !e.deleted && e.muscle == current.muscle && e.measure == current.measure && exerciseAvailable(e, mode, homeEquipment))
      .toList();
  int rank(Exercise e) => reg.contains(e.id) ? 0 : (prog.contains(e.id) ? 1 : 2);
  out.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : a.name.compareTo(b.name);
  });
  return out;
}

/// May [to] replace [from] under the rules? (used to validate stored "always" swaps)
bool swapAllowed(Exercise from, Exercise to, String mode, Set<String> homeEquipment) =>
    to.lowImpact && to.muscle == from.muscle && exerciseAvailable(to, mode, homeEquipment);

/// Resolve an exercise id through the swap map; falls back to [id] if the swap is invalid/missing.
String resolveSwap(String id, Map<String, String> swaps, Map<String, Exercise> byId, String mode, Set<String> homeEquipment) {
  final to = swaps[id];
  if (to == null) return id;
  final from = byId[id];
  final target = byId[to];
  if (from == null || target == null) return id;
  return swapAllowed(from, target, mode, homeEquipment) ? to : id;
}

/// Load step and ceiling for an exercise given the equipment profile.
({double step, double max}) loadStepFor(Exercise e, LoadSteps steps) {
  final eq = exerciseEquipment(e);
  if (eq.contains('dumbbell')) return (step: steps.dumbbellStepKg, max: steps.maxDumbbellKg);
  if (eq.contains('machine') || eq.contains('cable')) return (step: steps.machineStepKg, max: steps.maxMachineKg);
  return (step: steps.dumbbellStepKg, max: steps.maxDumbbellKg); // band/bodyweight: light steps
}

// ---------------------------------------------------------------------------------------------
// Weekly summary

class WeeklySummary {
  final int sessions;
  final int minutes;
  final double volumeKg;
  final int swims;
  final double swimMeters;
  const WeeklySummary({this.sessions = 0, this.minutes = 0, this.volumeKg = 0, this.swims = 0, this.swimMeters = 0});
}

/// Summary for the 7 days starting at [weekStart] (Monday-based by caller choice).
WeeklySummary summarizeWeek(DateTime weekStart, List<WorkoutSession> sessions, List<WorkoutSet> sets) {
  final end = weekStart.add(const Duration(days: 7));
  final inWeek = sessions.where((s) => !s.deleted && s.endedAt != null && !s.startedAt.isBefore(weekStart) && s.startedAt.isBefore(end)).toList();
  final ids = {for (final s in inWeek) s.id};
  var minutes = 0;
  var swims = 0;
  var swimMeters = 0.0;
  var volume = 0.0;
  for (final s in inWeek) {
    minutes += s.endedAt!.difference(s.startedAt).inMinutes;
    if (s.mode == 'swim') swims++;
  }
  for (final st in sets) {
    if (st.deleted || !st.completed || !ids.contains(st.sessionId)) continue;
    volume += (st.reps ?? 0) * (st.weightKg ?? 0);
    swimMeters += st.meters ?? 0;
  }
  return WeeklySummary(sessions: inWeek.length, minutes: minutes, volumeKg: volume, swims: swims, swimMeters: swimMeters);
}

/// Top set (heaviest weight, then most reps) of a session's sets for charts.
({double weightKg, int reps})? topSet(List<WorkoutSet> sets) {
  WorkoutSet? best;
  for (final s in sets) {
    if (!s.completed || s.deleted) continue;
    final w = s.weightKg ?? 0;
    final r = s.reps ?? 0;
    if (best == null || w > (best.weightKg ?? 0) || (w == (best.weightKg ?? 0) && r > (best.reps ?? 0))) best = s;
  }
  if (best == null) return null;
  return (weightKg: best.weightKg ?? 0, reps: best.reps ?? 0);
}

/// Which program-day index is next, given the days already done (cycles through the days).
int nextDayIndex(int dayCount, List<WorkoutSession> doneForProgram) {
  if (dayCount <= 0) return 0;
  final done = doneForProgram.where((s) => s.endedAt != null && !s.deleted && s.dayIndex != null).toList()
    ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  if (done.isEmpty) return 0;
  return ((done.first.dayIndex ?? -1) + 1) % dayCount;
}

/// Sprint 01 started on 15 Sep 2026 (CLAUDE.md): month 1 = home workouts, then swimming at the gym.
final kDefaultProgramStart = DateTime(2026, 9, 15);

/// Reads the programme start setting (yyyy-mm-dd); a missing or bad value gives the default.
DateTime parseProgramStart(String? raw) {
  final d = raw == null ? null : DateTime.tryParse(raw.trim());
  return d == null ? kDefaultProgramStart : DateTime(d.year, d.month, d.day);
}

String formatProgramStart(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum TrainPhase { home, gymSwim }

/// Where [now] is on the programme calendar that starts on [start].
class ProgramClock {
  /// 1-based day (day 1 = the start date; dates before it count as day 1).
  final int day;

  /// 1-based week: floor(days since the start / 7) + 1.
  final int week;

  /// 1-based anniversary month: the 15th to the 14th when the start is on the 15th, so 12 Dec is
  /// month 3 and 15 Dec is month 4.
  final int month;
  final TrainPhase phase;
  const ProgramClock(this.day, this.week, this.month, this.phase);
}

/// Months from [start] to [now] by anniversary (a month turns over on the start's day of month).
int programMonthOf(DateTime start, DateTime now) {
  final s = DateTime(start.year, start.month, start.day);
  final n = DateTime(now.year, now.month, now.day);
  if (n.isBefore(s)) return 1;
  var months = (n.year - s.year) * 12 + n.month - s.month;
  // Short months: the 31st's anniversary in a 30-day month is the last day of that month.
  final dim = DateTime(n.year, n.month + 1, 0).day;
  final anniversaryDay = s.day > dim ? dim : s.day;
  if (n.day < anniversaryDay) months--;
  return months + 1;
}

/// One clock for Today and Train (E6). [start] is the start of the first sprint (shared by both phones),
/// so a new sprint never resets the training week.
ProgramClock programClock(DateTime start, DateTime now) {
  final diff = DateTime(now.year, now.month, now.day).difference(DateTime(start.year, start.month, start.day)).inDays;
  final day = diff < 0 ? 1 : diff + 1;
  final month = programMonthOf(start, now);
  return ProgramClock(day, (day - 1) ~/ 7 + 1, month, month <= 1 ? TrainPhase.home : TrainPhase.gymSwim);
}

/// 1-based training week since [start] (first session). Week 1 if no start.
int trainingWeek(DateTime? start, DateTime now) {
  if (start == null) return 1;
  final d = DateTime(now.year, now.month, now.day).difference(DateTime(start.year, start.month, start.day)).inDays;
  return d < 0 ? 1 : d ~/ 7 + 1;
}

// ---------------------------------------------------------------------------------------------
// Chart data

class ProgressPoint {
  final DateTime date;
  final double value; // weight (kg) or meters
  final int reps;
  const ProgressPoint(this.date, this.value, this.reps);
}

/// Top set (weight x reps) per finished session for one exercise, oldest first.
List<ProgressPoint> exercisePoints(List<WorkoutSession> sessions, List<WorkoutSet> sets, String exerciseId) {
  final out = <ProgressPoint>[];
  final ordered = sessions.where((s) => !s.deleted && s.endedAt != null).toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  for (final s in ordered) {
    final mine = sets.where((x) => x.sessionId == s.id && x.exerciseId == exerciseId).toList();
    final t = topSet(mine);
    if (t != null) out.add(ProgressPoint(s.startedAt, t.weightKg, t.reps));
  }
  return out;
}

/// Total swim meters per finished swim session, oldest first.
List<ProgressPoint> swimPoints(List<WorkoutSession> sessions, List<WorkoutSet> sets) {
  final out = <ProgressPoint>[];
  final ordered = sessions.where((s) => !s.deleted && s.endedAt != null && s.mode == 'swim').toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  for (final s in ordered) {
    final total = sets.where((x) => x.sessionId == s.id && x.completed).fold<double>(0, (a, x) => a + (x.meters ?? 0));
    out.add(ProgressPoint(s.startedAt, total, 0));
  }
  return out;
}

/// Exercise ids that have at least one completed, weighted or rep set by finished sessions.
Set<String> loggedExerciseIds(List<WorkoutSession> sessions, List<WorkoutSet> sets) {
  final ids = {for (final s in sessions.where((s) => !s.deleted && s.endedAt != null)) s.id};
  return {for (final x in sets) if (ids.contains(x.sessionId) && x.completed && (x.reps ?? 0) > 0) x.exerciseId};
}

/// Monday 00:00 of the week containing [d].
DateTime mondayOf(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.subtract(Duration(days: day.weekday - 1));
}
