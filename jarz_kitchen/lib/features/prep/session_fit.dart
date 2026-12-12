// Fits the week's prep sessions into their windows (pure Dart).
//
// The planner (prep_list.dart) prefers Friday for every component. When Friday (17:00-20:30) or
// Saturday (<= 1 h) then runs over its window, this moves whole component batches to a later
// session that can still keep them fresh (keepsDays) and has room, one move at a time, always the
// move that cuts the total overrun most. Raw marinades / minced meat never move (they are made once
// on Friday and frozen, contract section 5). Whatever still overruns gets the names of its biggest
// jobs so the screen can say what to move.
import 'dart:math' as math;

import 'prep_list.dart';
import 'scheduler.dart';
import 'session_builder.dart';

/// Schedule of one session of the week (what the Prep screen shows).
ScheduleResult scheduleWeekSession({
  required String kind,
  required DateTime sessionDay,
  required List<PlannedDish> planned,
  required PrepList list,
  int burners = 4,
}) {
  final tasks = [
    ...buildSessionTasks(kind: kind, sessionDay: sessionDay, planned: planned),
    ...miseSessionTasks(list, kind),
  ];
  return scheduleBest(tasks, config: SchedulerConfig(burners: burners, shopWalkMin: kind == 'friday' ? 30 : 0));
}

class _Eval {
  final Map<String, ScheduleResult> results;
  final int overrun;
  const _Eval(this.results, this.overrun);
}

_Eval _evaluate(PrepList list, DateTime weekStart, int midweekIndex, List<PlannedDish> planned, int burners) {
  final results = <String, ScheduleResult>{};
  var over = 0;
  for (final k in sessionKinds) {
    final day = DateTime(weekStart.year, weekStart.month, weekStart.day + (k == 'friday' ? 0 : (k == 'saturday' ? 1 : midweekIndex)));
    final r = scheduleWeekSession(kind: k, sessionDay: day, planned: planned, list: list, burners: burners);
    results[k] = r;
    over += r.overrunMin(sessionWindowMin(k));
  }
  return _Eval(results, over);
}

/// Re-plans [needs] so that Friday, Saturday and mid-week fit their windows when the batches can be
/// spread out. Returns the final list (with [PrepList.moved] and [PrepList.hints]) and the
/// schedule of each session.
({PrepList list, Map<String, ScheduleResult> results}) fitPrepList({
  required DateTime weekStart,
  required List<MiseNeed> needs,
  required Map<String, MiseComponent> components,
  required List<PlannedDish> planned,
  List<StockBatch> stock = const [],
  int midweekIndex = defaultMidweekIndex,
  int burners = 4,
  int maxMoves = 12,
}) {
  PrepList plan(Set<String> avoid) => buildPrepList(
        weekStart: weekStart,
        needs: needs,
        components: components,
        stock: stock,
        midweekIndex: midweekIndex,
        avoid: avoid,
      );

  final avoid = <String>{};
  var list = plan(avoid);
  var eval = _evaluate(list, weekStart, midweekIndex, planned, burners);
  final firstBatches = {for (final b in list.batches) b.key: b};

  for (var move = 0; move < maxMoves && eval.overrun > 0; move++) {
    // Sessions that overrun, in week order; only Friday and Saturday can push work later.
    final overKinds = [
      for (final k in const ['friday', 'saturday'])
        if (eval.results[k]!.overrunMin(sessionWindowMin(k)) > 0) k,
    ];
    if (overKinds.isEmpty) break;
    final k = overKinds.first;
    final movable = [
      for (final b in list.forSession(k))
        if (!b.frozen && !(components[b.componentId] != null && isRawComponent(components[b.componentId]!)) && !avoid.contains('${b.componentId}@$k')) b,
    ]..sort((a, b) => b.totalMin.compareTo(a.totalMin));
    _Eval? bestEval;
    PrepList? bestList;
    String? bestAvoid;
    for (final b in movable) {
      final trial = {...avoid, '${b.componentId}@$k'};
      final l = plan(trial);
      // Nothing changed for this component: the planner had no other session that fits it.
      final stays = l.batches.any((x) => x.componentId == b.componentId && x.session == k && !x.frozen);
      if (stays) continue;
      final e = _evaluate(l, weekStart, midweekIndex, planned, burners);
      if (e.overrun < (bestEval?.overrun ?? eval.overrun)) {
        bestEval = e;
        bestList = l;
        bestAvoid = '${b.componentId}@$k';
      }
    }
    if (bestList == null || bestEval == null || bestAvoid == null) break;
    avoid.add(bestAvoid);
    list = bestList;
    eval = bestEval;
  }

  // Which batches ended up in a later session than the first plan put them.
  final moved = <FitNote>[];
  for (final key in avoid) {
    final first = firstBatches[key];
    if (first == null) continue;
    final now = list.batches
        .where((x) => x.componentId == first.componentId && !x.frozen && sessionKinds.indexOf(x.session) > sessionKinds.indexOf(first.session))
        .toList();
    if (now.isEmpty) continue;
    moved.add(FitNote(name: first.name, nameAr: first.nameAr, from: first.session, to: now.first.session, minutes: first.totalMin));
  }

  final hints = <String, List<FitNote>>{};
  for (final k in sessionKinds) {
    if (eval.results[k]!.overrunMin(sessionWindowMin(k)) <= 0) continue;
    final big = [...list.forSession(k)]..sort((a, b) => b.totalMin.compareTo(a.totalMin));
    hints[k] = [for (final b in big.take(math.min(2, big.length))) FitNote(name: b.name, nameAr: b.nameAr, from: k, minutes: b.totalMin)];
  }
  return (
    list: PrepList(list.batches, list.flags, moved: moved, hints: hints),
    results: eval.results,
  );
}
