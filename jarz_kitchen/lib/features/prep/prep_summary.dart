// One summary of a prep session for every screen (Prep header, Today cards, Plan). The numbers come from
// the saved timeline, so the Prep screen and Today always say the same thing; before the session is built
// they come from the live plan.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/data/settings_repo.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import 'prep_list.dart';
import 'prep_repository.dart';
import 'scheduler.dart';

class PrepSummary {
  /// Tasks of the session (the Friday shop walk is not counted).
  final int taskCount;

  /// Minutes a person actually works: hands tasks in full, an oven or burner task only for its
  /// attention window, waits not at all. Both people's minutes add up.
  final int handsMin;

  /// Minutes from the session start to its last hands or appliance task (two people working in parallel).
  final int makespanMin;

  /// R8-U6: minutes until the last PERSON is free (a task running by itself, a braise in the pressure cooker, is not counted
  /// to its end). Saturday's "short prep" window is judged by this.
  final int peopleSpanMin;
  final DateTime? startAt;
  final DateTime? doneBy;

  /// True once the session was built (Build timeline); false = these are the live plan's numbers.
  final bool built;

  /// The session's day is already past (E17): nothing is prepped, its work moved to the next session.
  final bool past;

  /// The late "today, catch-up" session (every session of the week is past, today is still in the week).
  final bool catchUp;

  /// Ticked tasks of the saved session.
  final int doneCount;

  /// The plan changed since the session was built: the saved timeline is stale ("Plan changed, rebuild?").
  final bool planChanged;
  const PrepSummary({
    this.taskCount = 0,
    this.handsMin = 0,
    this.makespanMin = 0,
    int? peopleSpanMin,
    this.startAt,
    this.doneBy,
    this.built = false,
    this.past = false,
    this.catchUp = false,
    this.doneCount = 0,
    this.planChanged = false,
  }) : peopleSpanMin = peopleSpanMin ?? makespanMin;

  bool get isEmpty => taskCount == 0;

  /// "about 48 min" or, when waiting makes the session clearly longer, "about 48 min hands-on".
  bool get longerThanHands => makespanMin - handsMin > 10;

  PrepSummary copyWith({bool? built, bool? past, bool? catchUp, int? doneCount, bool? planChanged}) => PrepSummary(
        taskCount: taskCount,
        handsMin: handsMin,
        makespanMin: makespanMin,
        peopleSpanMin: peopleSpanMin,
        startAt: startAt,
        doneBy: doneBy,
        built: built ?? this.built,
        past: past ?? this.past,
        catchUp: catchUp ?? this.catchUp,
        doneCount: doneCount ?? this.doneCount,
        planChanged: planChanged ?? this.planChanged,
      );
}

bool _isShopWalk(ScheduledTask t) => t.key.startsWith('session:shop');

/// THE count of a session's tasks (R4-B6, R5-B1): the jobs a person can do and tick. Passive rows (rest, set, brine:
/// never listed in Next up) are not counted; the Friday shop walk IS (it is real work). The Prep header, Next up,
/// [PrepSummary], Today's cards and the catch-up rule all read this one definition, so "N of N done" and
/// "Nothing left" always agree.
List<ScheduledTask> countedTasks(List<ScheduledTask> tasks) => [for (final t in tasks) if (t.kind != 'passive') t];

/// What "Next up" lists for [who]: counted tasks not yet ticked, in time order (R5-B1).
List<ScheduledTask> nextUpTasks(List<ScheduledTask> tasks, Map<String, bool> done, String who) =>
    countedTasks(tasks).where((t) => t.who == who && !(done[t.key] ?? false)).toList()..sort((a, b) => a.startMin.compareTo(b.startMin));

/// The summary of scheduled [tasks] starting at [start].
PrepSummary summarizeSession(List<ScheduledTask> tasks, {DateTime? start}) {
  final real = countedTasks(tasks);
  final hands = tasks.where((t) => !_isShopWalk(t)).fold<int>(0, (m, t) => m + attentionOf(t));
  final span = sessionLengthMin(tasks);
  return PrepSummary(
    taskCount: real.length,
    handsMin: hands,
    makespanMin: span,
    peopleSpanMin: tasks.where((t) => !continuesAfterSession(t) && t.kind != 'passive' && !_isShopWalk(t)).fold<int>(0, (m, t) {
      final e = t.startMin + attentionOf(t);
      return e > m ? e : m;
    }),
    startAt: start,
    doneBy: start?.add(Duration(minutes: span)),
    built: true,
  );
}

/// Hands-on minutes of a schedule result that count against the session cap: Friday and Saturday are
/// judged by the clock (makespan), mid-week by hands-on minutes ([midweekHandsCapMin]).
int overrunOf(String kind, ScheduleResult r, {int? capMin, bool freshness = false}) =>
    overrunMinOf(kind, summarizeSession(r.tasks), capMin: capMin, freshness: freshness);

/// Minutes a session runs over its window (Friday, Saturday: clock; mid-week: hands-on cap).
int overrunMinOf(String kind, PrepSummary s, {int? capMin, bool freshness = false}) {
  // A freshness week (every dinner is a bag) has no hard window: 90 / 60 min is a guide, the screen shows an estimate.
  if (freshness && (kind == 'friday' || kind == 'midweek')) return 0;
  final window = kind == 'midweek' && capMin != null ? capMin : sessionWindowMin(kind, freshness: freshness);
  // Friday: the clock window. Mid-week: hands-on minutes. Saturday (R8-U6): until the last person is free, so a braise
  // that cooks by itself does not count as prep time.
  final used = kind == 'midweek' ? s.handsMin : (kind == 'saturday' ? s.peopleSpanMin : s.makespanMin);
  return used > window ? used - window : 0;
}

typedef PrepSummaryKey = ({DateTime fridayOfWeek, String kind});

/// Plan changes of a prep week (any entry row change) re-run the summary and the "plan changed" check.
final prepPlanTickProvider = StreamProvider.autoDispose.family<int, DateTime>((ref, friday) {
  final db = ref.watch(dbProvider);
  final from = dateOnly(friday);
  final to = addDays(from, 7); // the plan week [from, from+7), same window as the fingerprint (R3-B4)
  return (db.select(db.planEntries)..where((e) => e.day.isBiggerOrEqualValue(from) & e.day.isSmallerThanValue(to)))
      .watch()
      .map((rows) => Object.hashAll([for (final r in rows) Object.hash(r.id, r.dishId, r.status, r.day, r.deleted, r.slot, r.note)]));
});

/// The saved session's summary; before the session is built, the live plan's. Never null (see `built`).
final prepSummaryProvider = StreamProvider.autoDispose.family<PrepSummary?, PrepSummaryKey>((ref, k) {
  final db = ref.watch(dbProvider);
  final repo = ref.watch(prepRepoProvider);
  final midweek = ref.watch(midweekIndexProvider);
  final today = ref.watch(todayProvider);
  final week = dateOnly(k.fridayOfWeek);
  final day = sessionDayOf(week, k.kind, midweek);
  ref.watch(prepPlanTickProvider(week));
  final catchUp = isCatchUpSession(week, k.kind, midweek, today);
  final past = day.isBefore(today) && !catchUp;
  return (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.kind.equals(k.kind) & s.day.equals(day))).watchSingleOrNull().asyncMap((row) async {
    if (row != null) {
      final tasks = decodeList(row.timelineJson, ScheduledTask.fromJson);
      final done = decodeDone(row.doneJson);
      final start = row.startAt ?? sessionStartFor(week, k.kind, midweek, today);
      return summarizeSession(tasks, start: start).copyWith(past: past, catchUp: catchUp, doneCount: countedTasks(tasks).where((t) => done[t.key] ?? false).length);
    }
    final live = await repo.liveSession(week, k.kind);
    return summarizeSession(live.result.tasks, start: sessionStartFor(week, k.kind, midweek, today)).copyWith(built: false, past: past, catchUp: catchUp);
  });
});

/// Changes whenever the saved session row of [k] is written (built, rebuilt, ticked).
final prepSessionStampProvider = StreamProvider.autoDispose.family<int, ({DateTime day, String kind})>((ref, k) {
  final db = ref.watch(dbProvider);
  return (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.kind.equals(k.kind) & s.day.equals(dateOnly(k.day))))
      .watchSingleOrNull()
      .map((r) => r == null ? 0 : Object.hash(r.id, r.updatedAt, r.timelineJson.length));
});

/// True when the live plan's session differs from the saved timeline (same task keys = unchanged).
final prepPlanChangedProvider = FutureProvider.autoDispose.family<bool, PrepSummaryKey>((ref, k) async {
  final repo = ref.watch(prepRepoProvider);
  final midweek = ref.watch(midweekIndexProvider);
  final week = dateOnly(k.fridayOfWeek);
  ref.watch(prepPlanTickProvider(week));
  final day = sessionDayOf(week, k.kind, midweek);
  // R6-U2: a rebuild writes the session row (and the new fingerprint with it): re-check then, so the chip clears.
  ref.watch(prepSessionStampProvider((day: day, kind: k.kind)));
  final row = await repo.sessionFor(day, k.kind);
  if (row == null) return false;
  // Only a real plan change counts: compare the fingerprint saved at build time with the plan now.
  final saved = await getSetting(repo.db, prepFingerprintKey(row.id));
  if (saved == null) return false;
  return saved != await repo.planFingerprint(week);
});
