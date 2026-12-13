// Fits the week's prep sessions into their windows (pure Dart).
//
// The planner (prep_list.dart) prefers Friday for every component. When Friday (17:00-20:30) or
// Saturday (<= 1 h) then runs over its window, this moves whole component batches to a later
// session that can still keep them fresh (keepsDays) and has room, one move at a time, always the
// move that cuts the total overrun most. Raw marinades / minced meat never move (they are made once
// on Friday and frozen, contract section 5). Whatever still overruns gets the names of its biggest
// jobs so the screen can say what to move.
import 'dart:math' as math;

import 'prep_constants.dart' show midweekHandsCapMin;
import 'prep_list.dart';
import 'prep_summary.dart' show overrunOf;
import 'scheduler.dart';
import 'session_builder.dart';

/// Schedule of one session of the week (what the Prep screen shows). [extra] are catch-up tasks of a
/// session that is already past (see [catchUpTasks]).
ScheduleResult scheduleWeekSession({
  required String kind,
  required DateTime sessionDay,
  required List<PlannedDish> planned,
  required PrepList list,
  int burners = 4,
  List<SessionTask> extra = const [],
}) {
  // Marinades the fitter made in a later session: the Friday marinate step says when they are made.
  final later = kind == 'friday'
      ? [for (final b in list.batches) if (b.role == 'marinade' && !b.atThaw && !b.frozen && b.session != 'friday') b]
      : const <PlannedBatch>[];
  final tasks = [
    ...buildSessionTasks(kind: kind, sessionDay: sessionDay, planned: planned, laterMarinades: later),
    ...miseSessionTasks(list, kind),
    ...extra,
  ];
  return scheduleBest(tasks, config: SchedulerConfig(burners: burners, shopWalkMin: kind == 'friday' && tasks.isNotEmpty ? 30 : 0));
}

/// A session that is already past when the week is planned or opened (E17).
class PastSession {
  final String kind;
  final DateTime day;

  /// Keys of the tasks already ticked in it (a catch-up never repeats them).
  final Set<String> doneKeys;
  const PastSession(this.kind, this.day, {this.doneKeys = const {}});
}

/// The list with the component batches of the [past] sessions moved into [to] (the next session that is
/// not past), minus those already ticked. Jars keep their key, so their shelf life is unchanged.
PrepList withCatchUp(PrepList list, String to, List<PastSession> past) {
  final from = {for (final p in past) p.kind};
  final done = {for (final p in past) ...p.doneKeys};
  // A component cooked once and split into a fridge and a freezer jar is ONE task (the fridge batch's key):
  // ticking it made both jars, so the freezer sibling counts as done with it.
  bool isDone(PlannedBatch b) =>
      done.contains(b.taskKey) ||
      (b.frozen && list.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session && done.contains(o.taskKey)));
  return PrepList(
    [
      for (final b in list.batches)
        if (!b.atThaw && from.contains(b.session))
          (isDone(b) ? null : b.copyWith(session: to))
        else
          b,
    ].whereType<PlannedBatch>().toList(),
    list.flags,
    moved: list.moved,
    hints: list.hints,
  );
}

/// The unticked dish tasks of the past sessions, to be done in the session [to] instead.
List<SessionTask> catchUpTasks({required List<PastSession> past, required List<PlannedDish> planned, List<PlannedBatch> later = const []}) {
  final out = <SessionTask>[];
  final have = <String>{};
  for (final p in past) {
    for (final t in buildSessionTasks(kind: p.kind, sessionDay: p.day, planned: planned, laterMarinades: later)) {
      if (p.doneKeys.contains(t.key)) continue;
      if (t.dishId == 'session' && t.task.id.startsWith('shop')) continue;
      if (have.add(t.key)) out.add(t);
    }
  }
  return out;
}

class _Eval {
  final Map<String, ScheduleResult> results;
  final int overrun;
  const _Eval(this.results, this.overrun);
}

/// The mid-week session's hands-on cap: the 45 min a weeknight can spare for the session AND that night's
/// dinner. A 15 min dinner leaves 30 min of sauce work (never less than 15).
int midweekCapFor(List<PlannedDish> planned, DateTime midweekDay) {
  var dinner = 0;
  for (final p in planned) {
    if (!p.isDinner || DateTime(p.day.year, p.day.month, p.day.day) != DateTime(midweekDay.year, midweekDay.month, midweekDay.day)) continue;
    for (final t in p.tasks) {
      if (t.when == 'cook_day' && (t.kind == 'burner' || t.kind == 'oven') && t.minutes > dinner) dinner = t.minutes;
    }
  }
  return math.max(15, midweekHandsCapMin - dinner);
}

_Eval _evaluate(PrepList list, DateTime weekStart, int midweekIndex, List<PlannedDish> planned, int burners) {
  final cap = midweekCapFor(planned, DateTime(weekStart.year, weekStart.month, weekStart.day + midweekIndex));
  final results = <String, ScheduleResult>{};
  var over = 0;
  for (final k in sessionKinds) {
    final day = DateTime(weekStart.year, weekStart.month, weekStart.day + (k == 'friday' ? 0 : (k == 'saturday' ? 1 : midweekIndex)));
    final r = scheduleWeekSession(kind: k, sessionDay: day, planned: planned, list: list, burners: burners);
    results[k] = r;
    over += overrunOf(k, r, capMin: cap);
  }
  return _Eval(results, over);
}

/// The biggest jobs of an overrunning session, dish tasks included, so the screen can say what to move.
List<FitNote> overrunHints(String kind, ScheduleResult r, PrepList list, List<PlannedDish> planned, {int take = 3}) {
  final names = {for (final p in planned) p.dishId: p.name};
  final jobs = <FitNote>[
    for (final b in list.forSession(kind)) FitNote(name: b.name, nameAr: b.nameAr, from: kind, minutes: b.totalMin),
    for (final t in r.tasks)
      if (t.dishId != 'component' && t.dishId != 'session' && t.kind != 'passive')
        FitNote(name: '${names[t.dishId] ?? t.dishId}: ${t.title}', nameAr: t.titleAr == null ? null : '${names[t.dishId] ?? t.dishId}: ${t.titleAr}', from: kind, minutes: t.endMin - t.startMin),
  ]..sort((a, b) => b.minutes.compareTo(a.minutes));
  return jobs.take(math.min(take, jobs.length)).toList();
}

/// Dish tasks that coat or season the protein with a marinade or rub made as a component.
const _consumerTaskIds = {'marinate', 'mar', 'coat', 'rub', 'rubfish'};

/// component id -> index (in [sessionKinds]) of the earliest session whose dish task uses it (R3-U1). A batch of
/// that component has to be made in this session or an earlier one: "coat the chops in the kababgy marinade" on
/// Friday cannot wait for a marinade made on Saturday.
Map<String, int> consumerSessionIndex(List<PlannedDish> planned, Map<String, MiseComponent> components) {
  final out = <String, int>{};
  for (final p in planned) {
    for (final t in p.tasks) {
      if (!_consumerTaskIds.contains(t.id)) continue;
      final idx = sessionKinds.indexOf(t.when);
      if (idx < 0) continue;
      for (final c in p.componentIds) {
        final role = components[c]?.role;
        if (role != 'marinade' && role != 'rub') continue;
        if (!out.containsKey(c) || idx < out[c]!) out[c] = idx;
      }
    }
  }
  return out;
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
  final consumers = consumerSessionIndex(planned, components);
  PrepList plan(Set<String> avoid) => buildPrepList(
        weekStart: weekStart,
        maxSession: consumers,
        needs: needs,
        components: components,
        stock: stock,
        midweekIndex: midweekIndex,
        avoid: avoid,
      );

  final cap = midweekCapFor(planned, DateTime(weekStart.year, weekStart.month, weekStart.day + midweekIndex));
  final avoid = <String>{};
  var list = plan(avoid);
  var eval = _evaluate(list, weekStart, midweekIndex, planned, burners);
  final firstBatches = {for (final b in list.batches) b.key: b};

  for (var move = 0; move < maxMoves && eval.overrun > 0; move++) {
    // Sessions that overrun, in week order. Friday and Saturday push work later; mid-week (over its
    // hands-on cap) pulls it back to Friday when the jar still keeps until its first dinner.
    final overKinds = [
      for (final k in sessionKinds)
        if (overrunOf(k, eval.results[k]!, capMin: cap) > 0) k,
    ];
    if (overKinds.isEmpty) break;
    _Eval? bestEval;
    PrepList? bestList;
    String? bestAvoid;
    for (final k in overKinds) {
      final movable = [
        for (final b in list.forSession(k))
          if (!b.frozen && !(components[b.componentId] != null && isRawComponent(components[b.componentId]!)) && !avoid.contains('${b.componentId}@$k')) b,
      ]..sort((a, b) => b.totalMin.compareTo(a.totalMin));
      for (final b in movable) {
        final trial = {...avoid, '${b.componentId}@$k'};
        final l = plan(trial);
        // Nothing changed for this component: the planner had no other session that fits it.
        final stays = l.batches.any((x) => x.componentId == b.componentId && x.session == k && !x.frozen && !x.atThaw);
        if (stays) continue;
        // R3-U1: a marinade a dish task coats with is never made after that task
        final lateTo = consumers[b.componentId];
        if (lateTo != null && l.batches.any((x) => x.componentId == b.componentId && !x.frozen && !x.atThaw && sessionKinds.indexOf(x.session) > lateTo)) continue;
        final e = _evaluate(l, weekStart, midweekIndex, planned, burners);
        if (e.overrun < (bestEval?.overrun ?? eval.overrun)) {
          bestEval = e;
          bestList = l;
          bestAvoid = '${b.componentId}@$k';
        }
      }
      if (bestList != null) break; // fix the earliest overrunning session first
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
        .where((x) => x.componentId == first.componentId && !x.frozen && sessionKinds.indexOf(x.session) != sessionKinds.indexOf(first.session))
        .toList();
    if (now.isEmpty) continue;
    moved.add(FitNote(name: first.name, nameAr: first.nameAr, from: first.session, to: now.first.session, minutes: first.totalMin));
  }

  final hints = <String, List<FitNote>>{};
  for (final k in sessionKinds) {
    if (overrunOf(k, eval.results[k]!, capMin: cap) <= 0) continue;
    hints[k] = overrunHints(k, eval.results[k]!, list, planned);
  }
  return (
    list: PrepList(list.batches, list.flags, moved: moved, hints: hints),
    results: eval.results,
  );
}
