// Deterministic prep scheduler (pure Dart, no AI, no Flutter).
//
// Model
// - Two people: him and her. Hands tasks occupy one person for their full length.
// - Oven (capacity 1) and burner tasks occupy the appliance for their full length
//   but need him only for an attention window (first 5 min, or the whole task when
//   the title says it needs attention: sear, grill, stir, flip...). She never does
//   oven/burner tasks.
// - Passive tasks (marinate, rest, chill) need nobody.
// - On Friday everything starts after the shop walk (both people walk first); the shop walk is
//   Friday only (SchedulerConfig.shopWalkMin is 0 for Saturday and mid-week).
// - Order: tasks with a maxWaitMin deadline first, then longest remaining path
//   (critical path), then oven/burner tasks early, then key (stable).
import '../../core/models/models.dart';

/// One task of the session together with the dish it belongs to.
class SessionTask {
  final String dishId;
  final PrepTask task;

  /// Kitchen order among tasks that are ready at the same time (smaller = earlier): 0 long jobs
  /// (legumes, broth, oven), 1 sauces, 2 proteins and dish tasks (default), 3 pickles, 4 veg,
  /// 5 labels. A maxWaitMin deadline still wins over the rank.
  final int rank;
  const SessionTask(this.dishId, this.task, {this.rank = 2});
  String get key => '$dishId:${task.id}';
}

class SchedulerConfig {
  final int burners;
  final int shopWalkMin;
  final int attentionMin;
  const SchedulerConfig({this.burners = 4, this.shopWalkMin = 30, this.attentionMin = 5});
}

class ScheduleResult {
  final List<ScheduledTask> tasks;
  final int makespan;

  /// Minutes each person is not busy between 0 and [makespan].
  final Map<String, int> idleMin;
  final Map<String, int> busyMin;

  /// Minutes of person attention per task key (hands tasks: full length).
  final Map<String, int> attention;

  /// Keys of tasks that started later than their maxWaitMin allowed.
  final List<String> maxWaitViolations;

  /// Keys that could not be placed (dependency cycle or impossible input).
  final List<String> unscheduled;
  const ScheduleResult({
    required this.tasks,
    required this.makespan,
    required this.idleMin,
    required this.busyMin,
    required this.attention,
    required this.maxWaitViolations,
    required this.unscheduled,
  });

  int overrunMin(int windowMin) => makespan > windowMin ? makespan - windowMin : 0;
}

const _attentionWords = [
  'sear', 'grill', 'stir', 'flip', 'turn', 'fry', 'saut', 'whisk', 'baste', 'toss', 'watch', 'char', 'brown', 'blend', 'skewer',
];

/// Passive wait that runs past the end of the session (marked by the scheduler; older saved
/// timelines are recognised by a wait of 4 h or more).
bool continuesAfterSession(ScheduledTask t) => t.after || (t.kind == 'passive' && t.endMin - t.startMin >= 240);

/// Session length: when the last hands-on or appliance task ends. Waits that continue after the
/// session (pickle rests, marinating) do not count.
int sessionLengthMin(Iterable<ScheduledTask> tasks) =>
    tasks.where((e) => !continuesAfterSession(e)).fold<int>(0, (m, e) => e.endMin > m ? e.endMin : m);

/// R8-U6: minutes a long appliance step runs by itself, read from its title ("pressure 50 min + 15 natural release",
/// "bake 45 min"). A braise whose title also says "sear" is mostly the pressure cooker working, not a person.
final _unattended = [
  RegExp(r'(?:pressure|slow[- ]?cook(?:er)?|braise|bake|roast|oven)\w*\s*(?:for\s*)?(\d+)\s*(h|hr|min)'),
  RegExp(r'(\d+)\s*(?:(h|hr|min)\w*\s*)?(?:of\s*)?(?:natural release|in the oven|slow[- ]?cook)'),
];
int _unattendedMinutes(String lower) {
  var sum = 0;
  for (final rx in _unattended) {
    for (final m in rx.allMatches(lower)) {
      final n = int.parse(m.group(1)!);
      sum += (m.group(2) == null || m.group(2) == 'min') ? n : n * 60;
    }
  }
  return sum;
}

/// Minutes a person is needed for an appliance task (oven/burner).
int attentionMinutes(String kind, String title, int minutes, {int base = 5}) {
  if (kind == 'hands') return minutes;
  if (kind == 'passive') return 0;
  final t = title.toLowerCase();
  final away = _unattendedMinutes(t);
  if (away >= 20 && away < minutes) return (minutes - away) < base ? base : minutes - away;
  if (_attentionWords.any(t.contains)) return minutes;
  return minutes < base ? minutes : base;
}

/// Attention minutes for an already scheduled task.
int attentionOf(ScheduledTask t) => attentionMinutes(t.kind, t.title, t.endMin - t.startMin);

String _depKey(String dishId, String d) => d.contains(':') ? d : '$dishId:$d';

/// Test hook: told about every dependency the scheduler drops because the task it names is not in the
/// session (it runs in another session, earlier by `when`).
void Function(String taskKey, String missingDep)? onDroppedDependency;

ScheduleResult scheduleSession(List<SessionTask> input, {SchedulerConfig config = const SchedulerConfig()}) {
  // Unique keys, stable order.
  final byKey = <String, SessionTask>{};
  for (final s in input) {
    byKey.putIfAbsent(s.key, () => s);
  }
  final keys = byKey.keys.toList()..sort();

  final deps = <String, List<String>>{};
  for (final k in keys) {
    final s = byKey[k]!;
    deps[k] = [
      for (final d in s.task.dependsOn)
        if (_depKey(s.dishId, d) != k)
          if (byKey.containsKey(_depKey(s.dishId, d))) _depKey(s.dishId, d) else ...(() {
            onDroppedDependency?.call(k, d);
            return const <String>[];
          })(),
    ];
  }
  final dependents = <String, List<String>>{for (final k in keys) k: []};
  deps.forEach((k, ds) {
    for (final d in ds) {
      dependents[d]!.add(k);
    }
  });

  // Remaining critical path (own minutes + longest chain after it).
  final remaining = <String, int>{};
  int rem(String k, Set<String> visiting) {
    final cached = remaining[k];
    if (cached != null) return cached;
    if (!visiting.add(k)) return 0; // cycle guard
    var best = 0;
    for (final d in dependents[k]!) {
      final r = rem(d, visiting);
      if (r > best) best = r;
    }
    visiting.remove(k);
    return remaining[k] = byKey[k]!.task.minutes + best;
  }

  for (final k in keys) {
    rem(k, <String>{});
  }

  final walk = config.shopWalkMin;
  final placed = <String, ScheduledTask>{};
  final attention = <String, int>{};
  final freeAt = <String, int>{'him': walk, 'her': walk};
  final applianceFree = <String, int>{'oven': walk, for (var i = 1; i <= config.burners; i++) 'burner$i': walk};
  final busy = <String, int>{'him': 0, 'her': 0};

  final out = <ScheduledTask>[];
  if (walk > 0) {
    for (final p in const ['him', 'her']) {
      out.add(ScheduledTask(
        key: 'session:shop-$p',
        dishId: 'session',
        title: 'Shop walk',
        titleAr: 'مشوار التسوق',
        who: p,
        kind: 'hands',
        startMin: 0,
        endMin: walk,
      ));
      attention['session:shop-$p'] = walk;
      busy[p] = walk;
    }
  }

  final pending = keys.toList();
  final maxWait = <String, int>{};
  var t = walk;
  const limit = 60 * 48;

  int? deadline(String k) {
    final mw = byKey[k]!.task.maxWaitMin;
    if (mw == null) return null;
    int? dl;
    for (final d in deps[k]!) {
      final e = placed[d]!.endMin + mw;
      if (dl == null || e < dl) dl = e;
    }
    return dl;
  }

  // A task with maxWaitMin whose dependencies are placed reserves its person (and the
  // oven) until its deadline: nothing else may start on them if it would still be
  // running past that deadline.
  bool blocked(String self, int now, {String? person, String? resource, required int endPerson, required int endRes}) {
    for (final k in pending) {
      if (k == self || byKey[k]!.task.maxWaitMin == null) continue;
      if (!deps[k]!.every((d) => placed[d] != null)) continue;
      final dl = deadline(k);
      if (dl == null || dl <= now) continue;
      final t2 = byKey[k]!.task;
      final rp = t2.kind == 'oven' || t2.kind == 'burner' ? 'him' : (t2.who == 'him' || t2.who == 'her' ? t2.who : null);
      if (person != null && rp == person && endPerson > dl) return true;
      if (resource == 'oven' && t2.kind == 'oven' && endRes > dl) return true;
    }
    return false;
  }

  int kindRank(String kind) => kind == 'oven' ? 0 : (kind == 'burner' ? 1 : 2);

  while (pending.isNotEmpty && t < limit) {
    final ready = pending.where((k) => deps[k]!.every((d) => placed[d] != null && placed[d]!.endMin <= t)).toList();
    final dl = {for (final k in ready) k: deadline(k)};
    ready.sort((a, b) {
      final da = dl[a], db = dl[b];
      if (da != null || db != null) {
        if (da == null) return 1;
        if (db == null) return -1;
        final c = da.compareTo(db);
        if (c != 0) return c;
      }
      final rk = byKey[a]!.rank.compareTo(byKey[b]!.rank);
      if (rk != 0) return rk;
      final r = remaining[b]!.compareTo(remaining[a]!);
      if (r != 0) return r;
      final kr = kindRank(byKey[a]!.task.kind).compareTo(kindRank(byKey[b]!.task.kind));
      if (kr != 0) return kr;
      return a.compareTo(b);
    });

    for (final k in ready) {
      final s = byKey[k]!;
      final task = s.task;
      final mins = task.minutes < 1 ? 1 : task.minutes;
      ScheduledTask? sched;
      var att = 0;
      switch (task.kind) {
        case 'passive':
          sched = ScheduledTask(
            key: k,
            dishId: s.dishId,
            title: task.title,
            titleAr: task.titleAr,
            who: task.who == 'him' ? 'him' : 'her',
            kind: 'passive',
            startMin: t,
            endMin: t + mins,
            // Nothing waits for it: it keeps going after the session (fridge, pickle, marinate).
            after: dependents[k]!.isEmpty,
          );
        case 'oven':
        case 'burner':
          if ((freeAt['him'] ?? 0) > t) break;
          final isOven = task.kind == 'oven';
          String? res;
          if (isOven) {
            if (applianceFree['oven']! <= t) res = 'oven';
          } else {
            for (var i = 1; i <= config.burners; i++) {
              if (applianceFree['burner$i']! <= t) {
                res = 'burner$i';
                break;
              }
            }
          }
          if (res == null) break;
          if (blocked(k, t, person: 'him', resource: res, endPerson: t + attentionMinutes(task.kind, task.title, mins, base: config.attentionMin), endRes: t + mins)) break;
          att = attentionMinutes(task.kind, task.title, mins, base: config.attentionMin);
          freeAt['him'] = t + att;
          applianceFree[res] = t + mins;
          busy['him'] = busy['him']! + att;
          sched = ScheduledTask(
            key: k,
            dishId: s.dishId,
            title: task.title,
            titleAr: task.titleAr,
            who: 'him',
            kind: task.kind,
            resource: res,
            startMin: t,
            endMin: t + mins,
          );
        default: // hands
          final cands = task.who == 'him' ? const ['him'] : (task.who == 'her' ? const ['her'] : const ['her', 'him']);
          String? who;
          for (final p in cands) {
            if (freeAt[p]! <= t && !blocked(k, t, person: p, endPerson: t + mins, endRes: 0)) {
              who = p;
              break;
            }
          }
          if (who == null) break;
          att = mins;
          freeAt[who] = t + mins;
          busy[who] = busy[who]! + mins;
          sched = ScheduledTask(key: k, dishId: s.dishId, title: task.title, titleAr: task.titleAr, who: who, kind: 'hands', startMin: t, endMin: t + mins);
      }
      if (sched == null) continue;
      placed[k] = sched;
      attention[k] = att;
      out.add(sched);
      pending.remove(k);
      final mw = task.maxWaitMin;
      if (mw != null) maxWait[k] = mw;
    }
    t++;
  }

  final violations = <String>[];
  maxWait.forEach((k, mw) {
    for (final d in deps[k]!) {
      if (placed[k]!.startMin - placed[d]!.endMin > mw) {
        violations.add(k);
        break;
      }
    }
  });

  out.sort((a, b) {
    final c = a.startMin.compareTo(b.startMin);
    return c != 0 ? c : a.key.compareTo(b.key);
  });
  final makespan = sessionLengthMin(out);
  return ScheduleResult(
    tasks: out,
    makespan: makespan,
    idleMin: {for (final p in const ['him', 'her']) p: makespan - busy[p]!},
    busyMin: busy,
    attention: attention,
    maxWaitViolations: violations..sort(),
    unscheduled: pending,
  );
}

/// Runs the scheduler with the kitchen-order ranks and again by critical path only, and keeps
/// the plan that places everything, breaks no deadline and ends first (ties: the ranked plan).
ScheduleResult scheduleBest(List<SessionTask> input, {SchedulerConfig config = const SchedulerConfig()}) {
  final a = scheduleSession(input, config: config);
  final flat = [for (final s in input) SessionTask(s.dishId, s.task)];
  final b = scheduleSession(flat, config: config);
  int bad(ScheduleResult r) => r.unscheduled.length * 100000 + r.maxWaitViolations.length * 1000;
  final ka = bad(a) + a.makespan, kb = bad(b) + b.makespan;
  return kb < ka ? b : a;
}
