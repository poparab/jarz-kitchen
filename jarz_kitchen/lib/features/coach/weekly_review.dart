// Pure Dart weekly review: numbers from the week's data, a plain-English body and swap suggestions.
import '../../core/db/database.dart';
import '../../core/providers.dart' show addDays;

class SwapSuggestion {
  const SwapSuggestion({required this.dropDishId, required this.dropName, this.replacementId, this.replacementName, required this.reason});
  final String dropDishId;
  final String dropName;
  final String? replacementId;
  final String? replacementName;
  final String reason;

  Map<String, dynamic> toJson() => {
        'dropDishId': dropDishId,
        'dropName': dropName,
        if (replacementId != null) 'replacementId': replacementId,
        if (replacementName != null) 'replacementName': replacementName,
        'reason': reason,
      };
}

class PersonWeight {
  const PersonWeight(this.latestKg, this.changeKg);
  final double? latestKg;
  /// Change over the week (latest in week minus last weigh-in before the week, else first in week).
  final double? changeKg;
}

class WeeklyReview {
  const WeeklyReview({
    required this.weekStart,
    required this.weight,
    required this.dinnersPlanned,
    required this.dinnersCooked,
    required this.dinnersSkipped,
    required this.dinnersEatenOut,
    required this.keep,
    required this.tweak,
    required this.drop,
    required this.problemDishIds,
    required this.workouts,
    required this.swims,
    required this.stepsAvg,
    required this.protein,
    required this.swaps,
    required this.title,
    required this.body,
    this.bodyAr,
  });
  final DateTime weekStart;
  final Map<String, PersonWeight> weight;
  final int dinnersPlanned; // all dinner slots with a dish or text in the week
  final int dinnersCooked;
  final int dinnersSkipped;
  final int dinnersEatenOut;
  final int keep, tweak, drop;
  final List<String> problemDishIds;
  final Map<String, int> workouts; // person -> sessions
  final Map<String, int> swims; // person -> swim sessions
  final Map<String, int?> stepsAvg; // person -> avg steps
  /// chicken / red_meat / seafood / other -> dinners (planned or cooked, not skipped)
  final Map<String, int> protein;
  final List<SwapSuggestion> swaps;
  final String title;
  final String body;

  /// Arabic version of [body] for display (the saved/AI text stays English).
  final String? bodyAr;

  /// Compact summary for the `weekly-review` Edge Function.
  Map<String, dynamic> toSummaryJson() => {
        'weekStart': weekStart.toIso8601String().substring(0, 10),
        'weight': {for (final e in weight.entries) e.key: {'latestKg': e.value.latestKg, 'changeKg': e.value.changeKg}},
        'dinners': {'planned': dinnersPlanned, 'cooked': dinnersCooked, 'skipped': dinnersSkipped, 'eatenOut': dinnersEatenOut},
        'ratings': {'keep': keep, 'tweak': tweak, 'drop': drop, 'problemDishIds': problemDishIds},
        'training': {'sessions': workouts, 'swims': swims},
        'stepsAvg': stepsAvg,
        'proteinRhythm': protein,
        'suggestedSwaps': [for (final s in swaps) s.toJson()],
      };
}

bool _inWeek(DateTime d, DateTime start) {
  final x = DateTime(d.year, d.month, d.day);
  return !x.isBefore(start) && x.isBefore(DateTime(start.year, start.month, start.day + 7));
}

String proteinGroup(String? type) {
  switch (type) {
    case 'chicken':
      return 'chicken';
    case 'beef':
    case 'lamb':
      return 'red_meat';
    case 'fish':
    case 'shrimp':
    case 'seafood':
      return 'seafood';
    default:
      return 'other';
  }
}

PersonWeight _weightFor(String person, List<WeighIn> all, DateTime start) {
  final mine = all.where((w) => !w.deleted && w.person == person).toList()..sort((a, b) => a.day.compareTo(b.day));
  final inWeek = mine.where((w) => _inWeek(w.day, start)).toList();
  if (inWeek.isEmpty) return PersonWeight(mine.where((w) => w.day.isBefore(start)).lastOrNull?.kg, null);
  final before = mine.where((w) => w.day.isBefore(start)).lastOrNull;
  final base = before ?? (inWeek.length > 1 ? inWeek.first : null);
  final latest = inWeek.last.kg;
  return PersonWeight(latest, base == null ? null : double.parse((latest - base.kg).toStringAsFixed(1)));
}

String _kg(double v) => '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)} kg';

WeeklyReview buildWeeklyReview({
  required DateTime weekStart,
  required List<WeighIn> weighIns,
  required List<PlanEntry> plan,
  required List<Rating> ratings,
  required List<Dish> dishes,
  required List<WorkoutSession> workouts,
  required List<DailyMetric> metrics,
}) {
  final dishById = {for (final d in dishes) d.id: d};
  final weight = {'him': _weightFor('him', weighIns, weekStart), 'her': _weightFor('her', weighIns, weekStart)};

  final dinners = plan.where((p) => !p.deleted && p.slot == 'dinner' && _inWeek(p.day, weekStart) && (p.dishId != null || (p.freeText ?? '').isNotEmpty)).toList();
  int count(String s) => dinners.where((p) => p.status == s).length;
  final cooked = count('cooked');
  final skipped = count('skipped');
  final out = count('eaten_out');

  final protein = {'chicken': 0, 'red_meat': 0, 'seafood': 0, 'other': 0};
  for (final p in dinners.where((p) => p.status != 'skipped' && p.status != 'eaten_out')) {
    final d = p.dishId == null ? null : dishById[p.dishId];
    protein[proteinGroup(d?.proteinType)] = protein[proteinGroup(d?.proteinType)]! + 1;
  }

  final rated = ratings.where((r) => !r.deleted && _inWeek(r.day, weekStart)).toList();
  int v(String s) => rated.where((r) => r.verdict == s).length;
  final byDish = <String, List<Rating>>{};
  for (final r in rated) {
    byDish.putIfAbsent(r.dishId, () => []).add(r);
  }
  final problem = <String>[
    for (final e in byDish.entries)
      if (e.value.any((r) => r.verdict == 'drop') || e.value.where((r) => r.verdict == 'tweak').length >= 2) e.key,
  ];
  final alreadyDropped = problem.where((id) => dishById[id]?.status == 'drop').toSet();

  final taken = <String>{};
  final swaps = <SwapSuggestion>[];
  for (final id in problem) {
    final d = dishById[id];
    if (d == null) continue;
    final dropped = byDish[id]!.any((r) => r.verdict == 'drop');
    final cands = dishes
        .where((c) => !c.deleted && c.id != id && (c.status == 'want_to_try' || c.status == 'keep') && c.mealType == d.mealType && c.proteinType == d.proteinType && !problem.contains(c.id) && !taken.contains(c.id))
        .toList()
      ..sort((a, b) {
        int score(Dish c) => (c.status == 'want_to_try' ? 2 : 0) + (c.tradition != null && c.tradition != d.tradition ? 1 : 0) + (c.heat >= d.heat ? 1 : 0);
        return score(b).compareTo(score(a));
      });
    final rep = cands.isEmpty ? null : cands.first;
    if (rep != null) taken.add(rep.id);
    swaps.add(SwapSuggestion(
      dropDishId: id,
      dropName: d.name,
      replacementId: rep?.id,
      replacementName: rep?.name,
      reason: dropped ? 'Marked drop this week' : 'Needed tweaks twice this week',
    ));
  }

  final inWorkouts = workouts.where((w) => !w.deleted && _inWeek(w.startedAt, weekStart)).toList();
  Map<String, int> per(bool Function(WorkoutSession) f) =>
      {for (final p in ['him', 'her']) p: inWorkouts.where((w) => w.person == p && f(w)).length};
  final wk = per((w) => w.mode != 'walk');
  final sw = per((w) => w.mode == 'swim');

  int? avgSteps(String p) {
    final s = metrics.where((m) => !m.deleted && m.person == p && m.steps != null && _inWeek(m.day, weekStart)).map((m) => m.steps!).toList();
    return s.isEmpty ? null : (s.reduce((a, b) => a + b) / s.length).round();
  }

  final steps = {'him': avgSteps('him'), 'her': avgSteps('her')};

  // ---- plain-English body
  final lines = <String>[];
  final ar = <String>[];
  String kgAr(double x) => '${x > 0 ? '+' : ''}${x.toStringAsFixed(1)} كجم';
  for (final p in ['him', 'her']) {
    final w = weight[p]!;
    final who = p == 'him' ? 'He' : 'She';
    final whoAr = p == 'him' ? 'هو' : 'هي';
    if (w.changeKg == null) {
      lines.add(w.latestKg == null ? '$who: no weigh-in this week.' : '$who: ${w.latestKg!.toStringAsFixed(1)} kg, not enough weigh-ins to see a trend yet.');
      ar.add(w.latestKg == null ? '$whoAr: مفيش وزن اتسجل الأسبوع ده.' : '$whoAr: ${w.latestKg!.toStringAsFixed(1)} كجم، مفيش أوزان كفاية لرؤية الاتجاه لسه.');
    } else {
      lines.add('$who: ${_kg(w.changeKg!)} this week (now ${w.latestKg!.toStringAsFixed(1)} kg).');
      ar.add('$whoAr: ${kgAr(w.changeKg!)} الأسبوع ده (دلوقتي ${w.latestKg!.toStringAsFixed(1)} كجم).');
    }
  }
  if (dinners.isEmpty) {
    lines.add('No dinners were planned this week.');
    ar.add('مفيش عشا اتخطط الأسبوع ده.');
  } else {
    lines.add('Dinners: $cooked cooked of ${dinners.length} planned${skipped > 0 ? ', $skipped skipped' : ''}${out > 0 ? ', $out eaten out' : ''}.');
    ar.add('العشا: $cooked اتطبخ من ${dinners.length} مخطط${skipped > 0 ? '، $skipped اتخطى' : ''}${out > 0 ? '، $out أكل برة' : ''}.');
  }
  lines.add('Protein: ${protein['chicken']} chicken, ${protein['red_meat']} red meat, ${protein['seafood']} seafood (aim 3 / 2 / 2).');
  ar.add('البروتين: ${protein['chicken']} فراخ، ${protein['red_meat']} لحمة، ${protein['seafood']} مأكولات بحرية (المستهدف 3 / 2 / 2).');
  if (protein['seafood']! < 2 && dinners.isNotEmpty) {
    lines.add('Seafood is short. Put a fish night and a shrimp or seafood-soup night in next week.');
    ar.add('المأكولات البحرية ناقصة. حط ليلة سمك وليلة جمبري أو شوربة مأكولات بحرية الأسبوع الجاي.');
  }
  if (rated.isNotEmpty) {
    lines.add('Ratings: ${v('keep')} keep, ${v('tweak')} tweak, ${v('drop')} drop.');
    ar.add('التقييمات: ${v('keep')} نحتفظ، ${v('tweak')} نعدّل، ${v('drop')} نستبعد.');
  }
  lines.add('Training: him ${wk['him']} session(s), her ${wk['her']}; swims: him ${sw['him']}.');
  ar.add('التمارين: هو ${wk['him']} تمرين، هي ${wk['her']}؛ السباحة: هو ${sw['him']}.');
  if (steps['him'] != null || steps['her'] != null) {
    lines.add('Steps per day: him ${steps['him'] ?? 'n/a'}, her ${steps['her'] ?? 'n/a'}.');
    ar.add('الخطوات في اليوم: هو ${steps['him'] ?? 'غير متاح'}، هي ${steps['her'] ?? 'غير متاح'}.');
  }
  for (final s in swaps) {
    lines.add(s.replacementName == null
        ? 'Swap out ${s.dropName} (${s.reason.toLowerCase()}). No same-protein replacement waiting yet, so scout one in Discover.'
        : 'Swap out ${s.dropName} for ${s.replacementName}.');
    ar.add(s.replacementName == null
        ? 'شيل ${s.dropName} (${s.reason == 'Marked drop this week' ? 'اتعلّم استبعاد الأسبوع ده' : 'احتاج تعديل مرتين الأسبوع ده'}). مفيش بديل بنفس البروتين جاهز، فدوّر على واحد في اكتشف.'
        : 'استبدل ${s.dropName} بـ ${s.replacementName}.');
  }
  for (final id in alreadyDropped) {
    if (dishById[id] != null && !swaps.any((s) => s.dropDishId == id)) {
      lines.add('${dishById[id]!.name} is already dropped.');
      ar.add('${dishById[id]!.nameAr ?? dishById[id]!.name} مستبعد بالفعل.');
    }
  }

  final focus = swaps.isNotEmpty
      ? 'Fix the dishes that did not land.'
      : (protein['seafood']! < 2 && dinners.isNotEmpty)
          ? 'More seafood.'
          : (dinners.isNotEmpty && cooked < dinners.length * 0.7)
              ? 'Cook what you planned.'
              : 'Keep the rhythm.';
  lines.add('Focus next week: $focus');
  ar.add('التركيز الأسبوع الجاي: ${const {'Fix the dishes that did not land.': 'صلّح الأطباق اللي معجبتش.', 'More seafood.': 'مأكولات بحرية أكتر.', 'Cook what you planned.': 'اطبخ اللي خططت له.', 'Keep the rhythm.': 'كمّل على نفس الإيقاع.'}[focus]}');

  return WeeklyReview(
    weekStart: weekStart,
    weight: weight,
    dinnersPlanned: dinners.length,
    dinnersCooked: cooked,
    dinnersSkipped: skipped,
    dinnersEatenOut: out,
    keep: v('keep'),
    tweak: v('tweak'),
    drop: v('drop'),
    problemDishIds: problem,
    workouts: wk,
    swims: sw,
    stepsAvg: steps,
    protein: protein,
    swaps: swaps,
    title: 'Week of ${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekStart.weekday - 1]} ${weekStart.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][weekStart.month - 1]}',
    body: lines.join('\n'),
    bodyAr: ar.join('\n'),
  );
}

/// The prep week (Friday..Thursday) that contains [now]: the Coach opens on the current week.
DateTime defaultReviewWeek(DateTime now) {
  final day = DateTime(now.year, now.month, now.day);
  return addDays(day, -((day.weekday - DateTime.friday) % 7));
}
