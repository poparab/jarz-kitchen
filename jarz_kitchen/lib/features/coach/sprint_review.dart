// Pure sprint review: weight numbers per person and, for the weeks the app has data, dinners,
// protein rhythm, ratings and training. Reuses [buildWeeklyReview] week by week. Unit-tested in
// test/coach/sprint_review_test.dart.
import '../../core/db/database.dart';
import '../track/trend_math.dart';
import 'sprint.dart';
import 'weekly_review.dart';
import '../../core/providers.dart' show addDays, daysBetweenDates;

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

/// A weigh-in this close to the sprint end (or later, up to a week after it) counts as the end weight.
const sprintEndGraceDays = 7;

class SprintPersonStats {
  const SprintPersonStats({
    required this.person,
    this.startKg,
    this.startDay,
    this.startFromProfile = false,
    this.latestKg,
    this.latestDay,
    this.changeKg,
    this.changePct,
    this.kgPerWeek,
    this.goalKg,
    this.goalProgress,
    this.points = const [],
    this.needsWeighIn = false,
  });
  final String person;
  final double? startKg;
  final DateTime? startDay;

  /// True when [startKg] is the profile start weight, not a weigh-in.
  final bool startFromProfile;
  final double? latestKg;
  final DateTime? latestDay;
  final double? changeKg;
  final double? changePct;

  /// Average change per week over the logged span (negative = losing). Null under 7 days of span.
  final double? kgPerWeek;
  final double? goalKg;

  /// Share of the way from start to goal, 0..1.
  final double? goalProgress;
  final List<WeightPoint> points;

  /// No weigh-in close to the end of the sprint (or to today while it runs).
  final bool needsWeighIn;
}

class DishScore {
  const DishScore(this.dishId, this.name, this.score, this.count);
  final String dishId;
  final String name;
  final double score; // 1..5
  final int count;
}

class SprintReview {
  const SprintReview({
    required this.sprint,
    required this.status,
    required this.people,
    this.dataStart,
    required this.dataStartsLate,
    required this.weeks,
    required this.dinnersPlanned,
    required this.dinnersCooked,
    required this.dinnersSkipped,
    required this.dinnersEatenOut,
    required this.protein,
    required this.weeksOnRhythm,
    this.rhythmWeeks = 0,
    required this.top,
    required this.bottom,
    required this.dropped,
    required this.breakfasts,
    required this.workouts,
    required this.swims,
  });
  final Sprint sprint;
  final SprintStatus status;
  final Map<String, SprintPersonStats> people;

  /// First day of any data in the app (weigh-in, plan, rating, workout), null when it is empty.
  final DateTime? dataStart;
  final bool dataStartsLate;

  /// Prep weeks with at least one dinner in the sprint.
  final int weeks;
  final int dinnersPlanned, dinnersCooked, dinnersSkipped, dinnersEatenOut;
  /// Dinners in range not cooked, skipped or eaten out yet (planned + cooked + skipped + eaten out = all).
  int get dinnersStillPlanned => dinnersPlanned - dinnersCooked - dinnersSkipped - dinnersEatenOut;
  final Map<String, int> protein;

  /// Weeks that hit the 3 chicken / 2 red meat / 2 seafood rhythm. Only full prep weeks inside the
  /// sprint count: a partial week at either end cannot reach 3 + 2 + 2.
  final int weeksOnRhythm;

  /// Full prep weeks (Friday to Thursday, all inside the sprint) with at least one dinner: the
  /// denominator of [weeksOnRhythm].
  final int rhythmWeeks;
  final List<DishScore> top;
  final List<DishScore> bottom;
  final List<String> dropped;

  /// Breakfast name -> last verdict.
  final Map<String, String> breakfasts;
  final Map<String, int> workouts;
  final Map<String, int> swims;

  String toPlainText({String Function(DateTime)? fmt, Map<String, String> names = const {}}) {
    String f(DateTime d) => fmt != null ? fmt(d) : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    String kg(double v) => '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)} kg';
    final l = <String>['${sprint.name}: ${f(sprint.start)} to ${f(sprint.end)}'];
    if (dataStartsLate && dataStart != null) l.add('The app has data from ${f(dataStart!)}; earlier weeks were tracked outside the app.');
    for (final p in ['him', 'her']) {
      final s = people[p]!;
      final stored = (names[p] ?? '').trim();
      final who = stored.isNotEmpty && stored != 'Him' && stored != 'Her' ? stored : (p == 'him' ? 'Abdelrahman' : 'Reem');
      if (s.latestKg == null) {
        l.add('$who: no weigh-in in this sprint.');
        continue;
      }
      final b = StringBuffer('$who: ');
      b.write(s.startKg == null ? 'latest ${s.latestKg!.toStringAsFixed(1)} kg' : '${s.startKg!.toStringAsFixed(1)} -> ${s.latestKg!.toStringAsFixed(1)} kg');
      if (s.changeKg != null) b.write(' (${kg(s.changeKg!)}${s.changePct == null ? '' : ', ${s.changePct!.toStringAsFixed(1)}%'})');
      if (s.kgPerWeek != null) b.write(', ${kg(s.kgPerWeek!)}/week');
      if (s.goalKg != null) b.write(', goal ${s.goalKg!.toStringAsFixed(1)} kg${s.goalProgress == null ? '' : ' (${(s.goalProgress! * 100).round()}% there)'}');
      l.add('$b.');
    }
    l.add('Dinners in the app: $dinnersCooked cooked of $dinnersPlanned planned, $dinnersSkipped skipped, $dinnersEatenOut eaten out ($weeks week(s)).');
    l.add('Protein rhythm: ${protein['chicken']} chicken, ${protein['red_meat']} red meat, ${protein['seafood']} seafood; $weeksOnRhythm of $rhythmWeeks full week(s) on the 3/2/2 rhythm.');
    if (top.isNotEmpty) l.add('Top dinners: ${top.map((e) => '${e.name} (${e.score.toStringAsFixed(1)})').join(', ')}.');
    if (bottom.isNotEmpty) l.add('Lowest dinners: ${bottom.map((e) => '${e.name} (${e.score.toStringAsFixed(1)})').join(', ')}.');
    if (dropped.isNotEmpty) l.add('Dropped: ${dropped.join(', ')}.');
    if (breakfasts.isNotEmpty) l.add('Breakfasts tried: ${breakfasts.entries.map((e) => '${e.key} (${e.value})').join(', ')}.');
    l.add('Workouts: him ${workouts['him']}, her ${workouts['her']}; swims: him ${swims['him']}, her ${swims['her']}.');
    return l.join('\n');
  }
}

double _scoreOf(Rating r) => r.stars?.toDouble() ?? const {'keep': 4.0, 'tweak': 3.0, 'drop': 1.0}[r.verdict] ?? 3.0;

SprintPersonStats _personStats(String person, Sprint sprint, DateTime today, List<WeighIn> all, double? profileStartKg, bool isFirst) {
  final t = _d(today);
  final cutoff = addDays(sprint.end, sprintEndGraceDays);
  final mine = all.where((w) => !w.deleted && w.person == person).toList()..sort((a, b) => a.day.compareTo(b.day));
  final inSprint = mine.where((w) => !_d(w.day).isBefore(sprint.start) && !_d(w.day).isAfter(cutoff) && !_d(w.day).isAfter(t)).toList();
  final goal = sprint.goalKg(person);
  double? startKg;
  DateTime? startDay;
  var fromProfile = false;
  final first = inSprint.firstOrNull;
  if (first != null && daysBetweenDates(sprint.start, _d(first.day)) <= 7) {
    startKg = first.kg;
    startDay = _d(first.day);
  } else if (isFirst && profileStartKg != null) {
    startKg = profileStartKg;
    startDay = sprint.start;
    fromProfile = true;
  } else {
    final before = mine.where((w) => _d(w.day).isBefore(sprint.start)).lastOrNull;
    if (before != null) {
      startKg = before.kg;
      startDay = _d(before.day);
    } else if (first != null) {
      startKg = first.kg;
      startDay = _d(first.day);
    }
  }
  final latest = inSprint.lastOrNull;
  final latestKg = latest?.kg;
  final latestDay = latest == null ? null : _d(latest.day);
  double? change, pct, rate;
  if (startKg != null && latestKg != null) {
    change = double.parse((latestKg - startKg).toStringAsFixed(1));
    pct = startKg == 0 ? null : double.parse(((latestKg - startKg) / startKg * 100).toStringAsFixed(1));
    final span = daysBetweenDates(startDay!, latestDay!);
    if (span >= 7) rate = double.parse(((latestKg - startKg) / span * 7).toStringAsFixed(2));
  }
  final ref = t.isBefore(sprint.end) ? t : sprint.end;
  final needs = latestDay == null || daysBetweenDates(latestDay, ref) > 6;
  return SprintPersonStats(
    person: person,
    startKg: startKg,
    startDay: startDay,
    startFromProfile: fromProfile,
    latestKg: latestKg,
    latestDay: latestDay,
    changeKg: change,
    changePct: pct,
    kgPerWeek: rate,
    goalKg: goal,
    goalProgress: goalProgress(startKg, latestKg, goal),
    points: [
      if (fromProfile && startKg != null) WeightPoint(sprint.start, startKg),
      for (final w in inSprint) WeightPoint(w.day, w.kg),
    ],
    needsWeighIn: needs,
  );
}

SprintReview buildSprintReview({
  required Sprint sprint,
  required List<Sprint> allSprints,
  required DateTime today,
  required List<WeighIn> weighIns,
  required List<Person> people,
  required List<PlanEntry> plan,
  required List<Rating> ratings,
  required List<Dish> dishes,
  required List<WorkoutSession> workouts,
  required List<DailyMetric> metrics,
}) {
  bool inRange(DateTime x) => !_d(x).isBefore(sprint.start) && !_d(x).isAfter(sprint.end);
  final isFirst = !allSprints.any((s) => s.start.isBefore(sprint.start));
  double? profile(String id) => people.where((p) => p.id == id && !p.deleted).firstOrNull?.startKg;
  final stats = {
    for (final p in ['him', 'her']) p: _personStats(p, sprint, today, weighIns, profile(p), isFirst),
  };

  final livePlan = plan.where((p) => !p.deleted && inRange(p.day)).toList();
  final liveRatings = ratings.where((r) => !r.deleted && inRange(r.day)).toList();
  final liveWorkouts = workouts.where((w) => !w.deleted && inRange(w.startedAt)).toList();
  final stamps = <DateTime>[
    for (final w in weighIns) if (!w.deleted) _d(w.day),
    for (final p in plan) if (!p.deleted) _d(p.day),
    for (final r in ratings) if (!r.deleted) _d(r.day),
    for (final w in workouts) if (!w.deleted) _d(w.startedAt),
  ]..sort();
  final dataStart = stamps.firstOrNull;
  final late = dataStart != null && daysBetweenDates(sprint.start, dataStart) > 3;

  // week by week through the existing weekly computation
  var planned = 0, cooked = 0, skipped = 0, out = 0, weeks = 0, onRhythm = 0, rhythmWeeks = 0;
  final protein = {'chicken': 0, 'red_meat': 0, 'seafood': 0, 'other': 0};
  final wk = {'him': 0, 'her': 0};
  final sw = {'him': 0, 'her': 0};
  var week = addDays(sprint.start, -((sprint.start.weekday - DateTime.friday) % 7));
  while (!week.isAfter(sprint.end)) {
    final r = buildWeeklyReview(
      weekStart: week,
      weighIns: const [],
      plan: livePlan,
      ratings: liveRatings,
      dishes: dishes,
      workouts: liveWorkouts,
      metrics: const [],
    );
    planned += r.dinnersPlanned;
    cooked += r.dinnersCooked;
    skipped += r.dinnersSkipped;
    out += r.dinnersEatenOut;
    for (final k in protein.keys) {
      protein[k] = protein[k]! + (r.protein[k] ?? 0);
    }
    for (final p in ['him', 'her']) {
      wk[p] = wk[p]! + r.workouts[p]!;
      sw[p] = sw[p]! + r.swims[p]!;
    }
    if (r.dinnersPlanned > 0) {
      weeks++;
      final full = !week.isBefore(sprint.start) && !DateTime(week.year, week.month, week.day + 6).isAfter(sprint.end);
      if (full) {
        rhythmWeeks++;
        if (r.protein['chicken']! >= 3 && r.protein['red_meat']! >= 2 && r.protein['seafood']! >= 2) onRhythm++;
      }
    }
    week = DateTime(week.year, week.month, week.day + 7); // calendar days: no DST drift
  }

  final dishById = {for (final d in dishes) d.id: d};
  final byDish = <String, List<Rating>>{};
  for (final r in liveRatings) {
    byDish.putIfAbsent(r.dishId, () => []).add(r);
  }
  final scored = <DishScore>[
    for (final e in byDish.entries)
      if (dishById[e.key]?.mealType == 'dinner')
        DishScore(e.key, dishById[e.key]!.name, e.value.map(_scoreOf).reduce((a, b) => a + b) / e.value.length,
            // times cooked: one cook is rated by two people, so count distinct days, not ratings
            {for (final r in e.value) _d(r.day)}.length),
  ]..sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : (b.count.compareTo(a.count) != 0 ? b.count.compareTo(a.count) : a.name.compareTo(b.name));
    });
  final top = scored.take(5).toList();
  final bottom = scored.skip(top.length).toList().reversed.take(5).toList();
  final dropped = [
    for (final e in byDish.entries)
      if (dishById[e.key] != null && e.value.any((r) => r.verdict == 'drop')) dishById[e.key]!.name,
  ]..sort();
  final bf = <String, String>{};
  for (final e in byDish.entries) {
    final d = dishById[e.key];
    if (d == null || d.mealType != 'breakfast') continue;
    final last = (e.value.toList()..sort((a, b) => a.day.compareTo(b.day))).last;
    bf[d.name] = last.verdict;
  }

  return SprintReview(
    sprint: sprint,
    status: sprintStatus(sprint, today),
    people: stats,
    dataStart: dataStart,
    dataStartsLate: late,
    weeks: weeks,
    dinnersPlanned: planned,
    dinnersCooked: cooked,
    dinnersSkipped: skipped,
    dinnersEatenOut: out,
    protein: protein,
    weeksOnRhythm: onRhythm,
    rhythmWeeks: rhythmWeeks,
    top: top,
    bottom: bottom,
    dropped: dropped,
    breakfasts: bf,
    workouts: wk,
    swims: sw,
  );
}
