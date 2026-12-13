// Sprints: the household's 90-day cycles. Pure Dart (no Flutter, no database): the list lives in the
// shared setting `sprint.list`; this file parses it, decides each sprint's status and the Today card,
// and builds the defaults of the next sprint. Unit-tested in test/coach/sprint_test.dart.
import 'dart:convert';
import '../../core/providers.dart' show addDays;

const sprintListKey = 'sprint.list';

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Sprint {
  const Sprint({required this.id, required this.name, required this.start, required this.end, this.goalHimKg, this.goalHerKg, this.notes = ''});
  final String id;
  final String name;
  final DateTime start;
  final DateTime end;
  final double? goalHimKg;
  final double? goalHerKg;
  final String notes;

  double? goalKg(String person) => person == 'her' ? goalHerKg : goalHimKg;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'start': _ymd(start),
        'end': _ymd(end),
        'goals': {
          'him': {if (goalHimKg != null) 'kg': goalHimKg},
          'her': {if (goalHerKg != null) 'kg': goalHerKg},
        },
        'notes': notes,
      };

  static Sprint? fromJson(Object? j) {
    if (j is! Map) return null;
    final start = DateTime.tryParse('${j['start']}');
    final end = DateTime.tryParse('${j['end']}');
    final id = j['id'];
    if (start == null || end == null || id is! String || id.isEmpty) return null;
    double? goal(String who) {
      final g = j['goals'];
      final m = g is Map ? g[who] : null;
      final kg = m is Map ? m['kg'] : null;
      return kg is num ? kg.toDouble() : null;
    }

    return Sprint(
      id: id,
      name: (j['name'] is String && (j['name'] as String).trim().isNotEmpty) ? j['name'] as String : id,
      start: _d(start),
      end: _d(end),
      goalHimKg: goal('him'),
      goalHerKg: goal('her'),
      notes: j['notes'] is String ? j['notes'] as String : '',
    );
  }
}

/// Sprint 01: 2026-09-15 to 2026-12-15. Goals: him 135 kg (the realistic 130-137 range), her 69 kg (-5).
final defaultSprintList = List<Sprint>.unmodifiable([
  Sprint(id: 's01', name: 'Sprint 01', start: DateTime(2026, 9, 15), end: DateTime(2026, 12, 15), goalHimKg: 135, goalHerKg: 69),
]);

/// Parses the stored list; a missing, empty or invalid value gives [defaultSprintList]. Sorted by start.
List<Sprint> parseSprintList(String? raw) {
  if (raw == null || raw.trim().isEmpty) return defaultSprintList;
  try {
    final j = jsonDecode(raw);
    if (j is! List) return defaultSprintList;
    final out = [for (final x in j) ?Sprint.fromJson(x)]..sort((a, b) => a.start.compareTo(b.start));
    return out.isEmpty ? defaultSprintList : out;
  } catch (_) {
    return defaultSprintList;
  }
}

String encodeSprintList(List<Sprint> list) => jsonEncode([for (final s in list) s.toJson()]);

/// Days in the sprint, both ends counted (15 Sep to 15 Dec = 91).
int sprintDays(Sprint s) => DateTime.utc(s.end.year, s.end.month, s.end.day).difference(DateTime.utc(s.start.year, s.start.month, s.start.day)).inDays + 1;

/// 1-based day of [s] on [today] ("day N of M"); null outside the sprint.
int? sprintDayNumber(Sprint s, DateTime today) {
  final t = _d(today);
  if (t.isBefore(s.start) || t.isAfter(s.end)) return null;
  return DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(s.start.year, s.start.month, s.start.day)).inDays + 1;
}

/// Where [today] is inside the running sprint: its name, 1-based week and day, and the days in the sprint. Null
/// when no sprint runs on [today]. Today's header counts from the sprint, not from the training start (R3-U8).
({Sprint sprint, int week, int day, int days})? sprintProgress(List<Sprint> sprints, DateTime today) {
  final t = _d(today);
  for (final s in sprints) {
    final n = sprintDayNumber(s, t);
    if (n != null) return (sprint: s, week: (n - 1) ~/ 7 + 1, day: n, days: sprintDays(s));
  }
  return null;
}

/// The sprint that is running on [today]; between sprints the last one that started; before all of
/// them the first. Null for an empty list.
Sprint? activeSprint(List<Sprint> sprints, DateTime today) {
  if (sprints.isEmpty) return null;
  final t = _d(today);
  for (final s in sprints) {
    if (!t.isBefore(s.start) && !t.isAfter(s.end)) return s;
  }
  final started = sprints.where((s) => !s.start.isAfter(t)).toList();
  return started.isEmpty ? sprints.first : started.last;
}

enum SprintStatus { current, ended, next }

SprintStatus sprintStatus(Sprint s, DateTime today) {
  final t = _d(today);
  if (t.isBefore(s.start)) return SprintStatus.next;
  if (t.isAfter(s.end)) return SprintStatus.ended;
  return SprintStatus.current;
}

/// The sprint a Today "see your review" card is about, or null: from 3 days before its end until 7 days
/// after it, unless the user dismissed it (its id is in [dismissed]). The card stays even when the next sprint
/// has already started (Sprint 02 starts by itself on the day after Sprint 01 ends, R3-B7).
Sprint? sprintForReviewCard(DateTime now, List<Sprint> sprints, {Set<String> dismissed = const {}}) {
  final t = _d(now);
  for (final s in sprints) {
    if (dismissed.contains(s.id)) continue;
    final from = addDays(s.end, -3);
    final to = addDays(s.end, 7);
    if (t.isBefore(from) || t.isAfter(to)) continue;
    return s;
  }
  return null;
}

/// True when no sprint is running or planned, so the Today screen offers "Start your next sprint".
bool needsNextSprint(DateTime now, List<Sprint> sprints) {
  final t = _d(now);
  return !sprints.any((s) => !t.isAfter(s.end));
}

enum SprintCardKind { none, ending, startNext }

({SprintCardKind kind, Sprint? sprint}) sprintTodayCard(DateTime now, List<Sprint> sprints, {Set<String> dismissed = const {}}) {
  final s = sprintForReviewCard(now, sprints, dismissed: dismissed);
  if (s != null) return (kind: SprintCardKind.ending, sprint: s);
  if (needsNextSprint(now, sprints)) return (kind: SprintCardKind.startNext, sprint: sprints.isEmpty ? null : sprints.last);
  return (kind: SprintCardKind.none, sprint: null);
}

/// Defaults of the "start next sprint" form.
///
/// Goal = latest weight minus 13 kg (him) / 3 kg (her); with no weigh-in it falls back to the profile start
/// weight minus the same step, and finally to the previous sprint's goal, so the field is never blank.
Sprint nextSprintDefaults(Sprint prev, List<Sprint> all, {double? latestHimKg, double? latestHerKg, double? startHimKg, double? startHerKg}) {
  final m = RegExp(r'(\d+)\s*$').firstMatch(prev.name);
  final n = m != null ? int.parse(m.group(1)!) + 1 : all.length + 1;
  final start = addDays(prev.end, 1);
  double? goal(double? latest, double delta) => latest == null ? null : double.parse((latest - delta).toStringAsFixed(1));
  return Sprint(
    id: 's${n.toString().padLeft(2, '0')}',
    name: 'Sprint ${n.toString().padLeft(2, '0')}',
    start: start,
    end: addDays(start, 90),
    goalHimKg: goal(latestHimKg ?? startHimKg, 13) ?? prev.goalHimKg,
    goalHerKg: goal(latestHerKg ?? startHerKg, 3) ?? prev.goalHerKg,
  );
}
