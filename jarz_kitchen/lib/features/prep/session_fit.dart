// Fits the week's prep sessions into their windows (pure Dart).
//
// The planner (prep_list.dart) prefers Friday for every component. When Friday (17:00-20:30) or
// Saturday (<= 1 h) then runs over its window, this moves whole component batches to a later
// session that can still keep them fresh (keepsDays) and has room, one move at a time, always the
// move that cuts the total overrun most. Raw marinades / minced meat never move (they are made once
// on Friday and frozen, contract section 5). Whatever still overruns gets the names of its biggest
// jobs so the screen can say what to move.
import 'dart:math' as math;

import '../../core/providers.dart' show dateOnly;
import '../../core/models/models.dart' show PrepTask;
import 'prep_constants.dart' show midweekFreshnessCapMin, midweekHandsCapMin;
import 'freshness.dart' show greensKitId, isFreshnessWeek;
import 'prep_repository.dart' show sessionDayOf;
import 'prep_list.dart';
import 'prep_summary.dart' show overrunOf, summarizeSession;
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
  Set<String>? onlyKeys,
  Set<String> stockedDishIds = const {},
}) {
  // Marinades the fitter made in a later session: the Friday marinate step says when they are made.
  final later = kind == 'friday'
      ? [for (final b in list.batches) if (b.role == 'marinade' && !b.atThaw && !b.frozen && b.session != 'friday') b]
      : const <PlannedBatch>[];
  final tasks = [
    ...buildSessionTasks(kind: kind, sessionDay: sessionDay, planned: planned, laterMarinades: later, stockedDishIds: stockedDishIds),
    ...miseSessionTasks(list, kind),
    ...extra,
  ].where((t) => onlyKeys == null || onlyKeys.contains(t.key)).toList();
  final dinners = planned.where((p) => p.isDinner);
  final allStocked = dinners.isNotEmpty && dinners.every((d) => stockedDishIds.contains(d.dishId));
  // A freshness week washes the greens through the greens kit: no second "Wash & spin greens" next to it.
  if (allStocked && list.forSession(kind).any((b) => b.componentId == greensKitId && !b.atThaw)) {
    tasks.removeWhere((t) => t.key == 'session:greens');
  }
  return scheduleBest(tasks, config: SchedulerConfig(burners: burners, shopWalkMin: kind == 'friday' && tasks.isNotEmpty && !allStocked ? 30 : 0));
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
List<SessionTask> catchUpTasks({
  required List<PastSession> past,
  required List<PlannedDish> planned,
  List<PlannedBatch> later = const [],
  Set<String> stockedDishIds = const {},
}) {
  final out = <SessionTask>[];
  final have = <String>{};
  for (final p in past) {
    for (final t in buildSessionTasks(kind: p.kind, sessionDay: p.day, planned: planned, laterMarinades: later, stockedDishIds: stockedDishIds)) {
      if (p.doneKeys.contains(t.key)) continue;
      if (t.dishId == 'session' && t.task.id.startsWith('shop')) continue;
      if (have.add(t.key)) out.add(t);
    }
  }
  return out;
}


/// Result of fitting the work a session carries (top-ups, catch-up) into its window (R3-U4).
class CarryFit {
  final PrepList list;
  final List<SessionTask> extra;

  /// Work that fitted nowhere: named in the session header with its minutes ("too much for Tuesday").
  final List<FitNote> tooMuch;

  /// Batches moved to a later real session to keep this one inside its cap.
  final List<FitNote> moved;
  const CarryFit(this.list, this.extra, this.tooMuch, this.moved);
}

class _Cand {
  final String name;
  final String? nameAr;
  final int cls; // 0 sauce/jar, 1 raw marinade, 2 catch-up dish task
  final String? componentId;
  final String? taskKey;
  final int gain;
  final int over;
  final int minutes;
  _Cand(this.name, this.nameAr, this.cls, this.componentId, this.taskKey, this.gain, this.over, this.minutes);
}

/// Puts the session [kind] (the one that carries top-ups and past sessions' work) through the same cap as the
/// planner: while it overruns, the best-fitting component batch or catch-up task leaves it. A batch goes to the
/// earliest later session that is not past, can still keep it until its first use and has room; otherwise it is
/// named in [CarryFit.tooMuch]. Dish tasks of the session itself stay (they are the session); so do the coat / bag / trim tasks a dinner needs and the marinade jars they use (R5-B3).
CarryFit fitCarry({
  required String kind,
  required DateTime weekStart,
  required int midweekIndex,
  required List<PlannedDish> planned,
  required PrepList list,
  required List<SessionTask> extra,
  required Map<String, MiseComponent> components,
  required DateTime today,
  int burners = 4,
  Set<String> stockedDishIds = const {},
}) {
  final fresh = isFreshnessWeek(planned, stockedDishIds);
  final cap = midweekCapFor(planned, DateTime(weekStart.year, weekStart.month, weekStart.day + midweekIndex), freshness: fresh);
  DateTime dayOf(String k) => sessionDayOf(weekStart, k, midweekIndex);
  ScheduleResult run(String k, PrepList l, List<SessionTask> e) =>
      scheduleWeekSession(kind: k, sessionDay: dayOf(k), planned: planned, list: l, burners: burners, extra: k == kind ? e : const [], stockedDishIds: stockedDishIds);
  int over(String k, PrepList l, List<SessionTask> e) => overrunOf(k, run(k, l, e), capMin: cap, freshness: fresh);
  int hands(String k, PrepList l, List<SessionTask> e) => summarizeSession(run(k, l, e).tasks).handsMin;

  PrepList without(PrepList l, String id) => PrepList(
        [for (final b in l.batches) if (!(b.componentId == id && b.session == kind && !b.atThaw)) b],
        l.flags,
        moved: l.moved,
        hints: l.hints,
      );

  // R5-B3: a dish task that works the protein with a marinade or rub (coat, bag, trim, marinate) is what a dinner
  // before the next session depends on: it is never dropped or moved, and neither is the marinade / rub jar it uses.
  // The overflow is relieved by the other jars (they can keep to another session) and then by "too much".
  final pinnedTasks = {for (final t in extra) if (t.dishId != 'component' && t.dishId != 'session' && taskUsesProteinJar(t.task)) t.key};
  final pinnedJars = <String>{};
  for (final p in planned) {
    final pinnedHere = extra.any((t) => pinnedTasks.contains(t.key) && t.dishId == p.dishId);
    if (!pinnedHere) continue;
    for (final c in p.componentIds) {
      final role = components[c]?.role;
      if (role == 'marinade' || role == 'rub') pinnedJars.add(c);
    }
  }

  // R7-U1: the same for ANY component (soup base, sauce, jar) that a dinner before the next session pulls and that only
  // this session makes: the fitter may move it to an earlier session, never drop it.
  {
    final at = sessionKinds.indexOf(kind);
    final nextDay = at + 1 < sessionKinds.length ? dayIndex(weekStart, dayOf(sessionKinds[at + 1])) : 1 << 20;
    final dinnerComps = {for (final p in planned) if (p.isDinner) ...p.componentIds};
    for (final b in list.forSession(kind)) {
      if (b.atThaw || !dinnerComps.contains(b.componentId)) continue;
      if (b.firstNeedDay >= nextDay) continue;
      final elsewhere = list.batches.any((x) => x.componentId == b.componentId && x.session != kind && !x.atThaw);
      if (!elsewhere) pinnedJars.add(b.componentId);
    }
  }

  var cur = list;
  var ex = extra;
  final tooMuch = <FitNote>[];
  final moved = <FitNote>[];
  // what was dropped, to put back whatever still fits once the big jobs are gone
  final dropped = <(_Cand, List<PlannedBatch>, SessionTask?)>[];
  var o = over(kind, cur, ex);
  var guard = 0;
  while (o > 0 && guard++ < 40) {
    final base = hands(kind, cur, ex);
    final cands = <_Cand>[];
    for (final id in {for (final b in cur.forSession(kind)) b.componentId}) {
      if (pinnedJars.contains(id)) continue;
      final b = cur.forSession(kind).firstWhere((x) => x.componentId == id);
      final t = without(cur, id);
      final tr = over(kind, t, ex);
      final cut = base - hands(kind, t, ex);
      final raw = components[id] != null && isRawComponent(components[id]!);
      cands.add(_Cand(b.name, b.nameAr, raw ? 1 : 0, id, null, cut, tr, sessionRowMinutes(cur.forSession(kind), id)));
    }
    for (final t in ex) {
      if (pinnedTasks.contains(t.key)) continue;
      final e2 = [for (final x in ex) if (x.key != t.key) x];
      final tr = over(kind, cur, e2);
      final cut = base - hands(kind, cur, e2);
      cands.add(_Cand(t.task.title, t.task.titleAr, 2, null, t.key, cut, tr, t.task.minutes));
    }
    // R7-U1: with pinned dinner work the overrun may not clear at all; the droppable work that still cuts hands goes anyway
    cands.removeWhere((c) => c.over > o || (c.over == o && c.gain <= 0));
    if (cands.isEmpty) break;
    // The least important class of work goes first (R5-B3: jars before dish tasks, even when only the big job clears
    // the overrun alone). Within that class: the smallest one that clears the overrun on its own, else the one that
    // helps most.
    final lowest = cands.map((c) => c.cls).reduce(math.min);
    final inClass = cands.where((c) => c.cls == lowest).toList();
    final clearing = inClass.where((c) => c.over == 0).toList()..sort((a, b) => a.gain.compareTo(b.gain));
    final pick = clearing.isNotEmpty ? clearing.first : (inClass..sort((a, b) => b.gain.compareTo(a.gain))).first;
    if (pick.componentId != null) {
      final group = cur.forSession(kind).where((b) => b.componentId == pick.componentId).toList();
      String? target;
      for (final k in sessionKinds) {
        final kd = dayOf(k);
        if (k == kind || !kd.isAfter(dayOf(kind)) || kd.isBefore(dateOnly(today))) continue;
        final lateTo = consumerSessionIndex(planned, components)[pick.componentId];
        if (lateTo != null && sessionKinds.indexOf(k) > lateTo) continue;
        final okAll = group.every((b) {
          final idx = dayIndex(weekStart, kd);
          if (idx > b.firstNeedDay) return false;
          return idx + b.shelfDays(dayOf(b.session)) >= b.lastNeedDay;
        });
        if (!okAll) continue;
        final moved0 = PrepList([for (final b in cur.batches) (group.contains(b) ? b.copyWith(session: k) : b)], cur.flags, moved: cur.moved, hints: cur.hints);
        if (over(k, moved0, const []) > over(k, cur, const [])) continue;
        target = k;
        break;
      }
      if (target != null) {
        cur = PrepList([for (final b in cur.batches) (group.contains(b) ? b.copyWith(session: target) : b)], cur.flags, moved: cur.moved, hints: cur.hints);
        moved.add(FitNote(name: pick.name, nameAr: pick.nameAr, from: kind, to: target, minutes: pick.minutes));
      } else {
        cur = without(cur, pick.componentId!);
        dropped.add((pick, group, null));
      }
    } else {
      final t = ex.firstWhere((x) => x.key == pick.taskKey);
      ex = [for (final x in ex) if (x.key != pick.taskKey) x];
      dropped.add((pick, const [], t));
    }
    o = over(kind, cur, ex);
  }
  // Put back the most important dropped work that still fits (dish tasks, then raw marinades, then jars).
  dropped.sort((a, b) => a.$1.cls != b.$1.cls ? b.$1.cls.compareTo(a.$1.cls) : b.$1.minutes.compareTo(a.$1.minutes));
  for (final d in List.of(dropped)) {
    final trialList = d.$3 != null ? cur : PrepList([...cur.batches, ...d.$2], cur.flags, moved: cur.moved, hints: cur.hints);
    final trialEx = d.$3 != null ? [...ex, d.$3!] : ex;
    if (over(kind, trialList, trialEx) == 0) {
      cur = trialList;
      ex = trialEx;
      dropped.remove(d);
    }
  }
  for (final d in dropped) {
    tooMuch.add(FitNote(name: d.$1.name, nameAr: d.$1.nameAr, from: kind, minutes: d.$1.minutes));
  }
  tooMuch.sort((a, b) => b.minutes.compareTo(a.minutes));
  return CarryFit(cur, ex, tooMuch, moved);
}

/// The fitter's "moved" notes, re-read against the final list: a note stays only while the batch it names really
/// sits in a different session than where the first plan put it, and it says where it is now (R3-U4).
List<FitNote> reconcileMoved(List<FitNote> notes, PrepList finalList, List<FitNote> carried) {
  final out = <FitNote>[];
  for (final m in notes) {
    final now = finalList.batches.where((b) => b.name == m.name && !b.frozen && !b.atThaw && !b.isTopUp).toList();
    if (now.isEmpty) continue;
    final to = now.first.session;
    if (to == m.from) continue;
    out.add(FitNote(name: m.name, nameAr: m.nameAr, from: m.from, to: to, minutes: m.minutes));
  }
  for (final c in carried) {
    out.removeWhere((m) => m.name == c.name);
    out.add(c);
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
int midweekCapFor(List<PlannedDish> planned, DateTime midweekDay, {bool freshness = false}) {
  var dinner = 0;
  for (final p in planned) {
    if (!p.isDinner || DateTime(p.day.year, p.day.month, p.day.day) != DateTime(midweekDay.year, midweekDay.month, midweekDay.day)) continue;
    for (final t in p.tasks) {
      if (t.when == 'cook_day' && (t.kind == 'burner' || t.kind == 'oven') && t.minutes > dinner) dinner = t.minutes;
    }
  }
  return math.max(15, (freshness ? midweekFreshnessCapMin : midweekHandsCapMin) - dinner);
}

_Eval _evaluate(
  PrepList list,
  DateTime weekStart,
  int midweekIndex,
  List<PlannedDish> planned,
  int burners, {
  Set<String> stockedDishIds = const {},
}) {
  final fresh = isFreshnessWeek(planned, stockedDishIds);
  final cap = midweekCapFor(planned, DateTime(weekStart.year, weekStart.month, weekStart.day + midweekIndex), freshness: fresh);
  final results = <String, ScheduleResult>{};
  var over = 0;
  for (final k in sessionKinds) {
    final day = DateTime(weekStart.year, weekStart.month, weekStart.day + (k == 'friday' ? 0 : (k == 'saturday' ? 1 : midweekIndex)));
    final r = scheduleWeekSession(kind: k, sessionDay: day, planned: planned, list: list, burners: burners, stockedDishIds: stockedDishIds);
    results[k] = r;
    over += overrunOf(k, r, capMin: cap, freshness: fresh);
  }
  return _Eval(results, over);
}

/// The biggest jobs of an overrunning session, dish tasks included, so the screen can say what to move.
List<FitNote> overrunHints(String kind, ScheduleResult r, PrepList list, List<PlannedDish> planned, {int take = 3}) {
  final names = {for (final p in planned) p.dishId: p.name};
  final jobs = <FitNote>[
    for (final b in list.forSession(kind))
      if (mergeSplitFreeze(b, list.forSession(kind)).batch != null)
        FitNote(name: b.name, nameAr: b.nameAr, from: kind, minutes: mergeSplitFreeze(b, list.forSession(kind)).batch!.rowMinutes),
    for (final t in r.tasks)
      if (t.dishId != 'component' && t.dishId != 'session' && t.kind != 'passive')
        FitNote(name: '${names[t.dishId] ?? t.dishId}: ${t.title}', nameAr: t.titleAr == null ? null : '${names[t.dishId] ?? t.dishId}: ${t.titleAr}', from: kind, minutes: t.endMin - t.startMin),
  ]..sort((a, b) => b.minutes.compareTo(a.minutes));
  return jobs.take(math.min(take, jobs.length)).toList();
}

/// A dish task of a session that works the protein with a marinade or rub (coat, knead, slice and coat, thread, brine,
/// season, shape, bag with ...). Read from the task's own text, not from a list of task ids (R4-B5): thaw, set-out,
/// cook and chop-the-salad tasks do not use the jar.
final _consumerTask = RegExp(r'\b(coat|coats|rub|rubs|marinat\w*|knead\w*|mix|season\w*|brine|dry-brine|thread|skewer\w*|slice|shape|cube|bag|portion|toss)\b', caseSensitive: false);
final _notConsumer = RegExp(r'\b(move|take out|set out|chop|fire dinner|make breakfast|pull|thaw)\b', caseSensitive: false);

bool taskUsesProteinJar(PrepTask t) {
  if (sessionKinds.indexOf(t.when) < 0) return false;
  if (_notConsumer.hasMatch(t.title)) return false;
  return _consumerTask.hasMatch(t.title) || _consumerTask.hasMatch(t.id);
}

/// component id -> index (in [sessionKinds]) of the earliest session whose dish task uses it (R3-U1). A batch of
/// that component has to be made in this session or an earlier one: "coat the chops in the kababgy marinade" on
/// Friday cannot wait for a marinade made on Saturday. A dish task consumes a component when the component is one
/// of the dish's marinade or rub components and the task works the protein with it (R4-B5).
Map<String, int> consumerSessionIndex(List<PlannedDish> planned, Map<String, MiseComponent> components) {
  final out = <String, int>{};
  for (final p in planned) {
    for (final t in p.tasks) {
      if (!taskUsesProteinJar(t)) continue;
      final idx = sessionKinds.indexOf(t.when);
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
  Set<String> stockedDishIds = const {},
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

  final fresh = isFreshnessWeek(planned, stockedDishIds);
  final cap = midweekCapFor(planned, DateTime(weekStart.year, weekStart.month, weekStart.day + midweekIndex), freshness: fresh);
  final avoid = <String>{};
  var list = plan(avoid);
  var eval = _evaluate(list, weekStart, midweekIndex, planned, burners, stockedDishIds: stockedDishIds);
  final firstBatches = {for (final b in list.batches) b.key: b};

  for (var move = 0; move < maxMoves && eval.overrun > 0; move++) {
    // Sessions that overrun, in week order. Friday and Saturday push work later; mid-week (over its
    // hands-on cap) pulls it back to Friday when the jar still keeps until its first dinner.
    final overKinds = [
      for (final k in sessionKinds)
        if (overrunOf(k, eval.results[k]!, capMin: cap, freshness: fresh) > 0) k,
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
        final e = _evaluate(l, weekStart, midweekIndex, planned, burners, stockedDishIds: stockedDishIds);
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
    moved.add(FitNote(name: first.name, nameAr: first.nameAr, from: first.session, to: now.first.session, minutes: first.rowMinutes));
  }

  final hints = <String, List<FitNote>>{};
  for (final k in sessionKinds) {
    if (overrunOf(k, eval.results[k]!, capMin: cap, freshness: fresh) <= 0) continue;
    hints[k] = overrunHints(k, eval.results[k]!, list, planned);
  }
  return (
    list: PrepList(list.batches, list.flags, moved: moved, hints: hints),
    results: eval.results,
  );
}
