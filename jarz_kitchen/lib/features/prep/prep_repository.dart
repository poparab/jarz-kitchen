
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/data/settings_repo.dart';
import '../../core/data/shared_id.dart';
import '../../core/db/database.dart';
import '../../core/sync/done_merge.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/serial_queue.dart';
import '../freezer/freezer_logic.dart';
import '../freezer/freezer_repository.dart';
import 'at_thaw.dart';
import 'freshness.dart';
import 'prep_constants.dart';
import 'prep_list.dart';
import 'prep_reminders.dart';
import 'prep_stock.dart' show prepBatchesProvider;
import 'prep_summary.dart' show overrunOf;
import 'scheduler.dart';
import 'session_builder.dart';
import 'session_fit.dart';

/// Default session start (local): Friday 17:00, mid-week 19:30, Saturday 10:00.
DateTime defaultStart(DateTime day, String kind) => switch (kind) {
      'friday' => DateTime(day.year, day.month, day.day, fridayStartHour, fridayStartMinute),
      'midweek' => DateTime(day.year, day.month, day.day, 19, 30),
      _ => DateTime(day.year, day.month, day.day, 10),
    };

/// The session window used for the overrun warning (Friday 17:00-20:30; Saturday <= 1 h of prep,
/// chef's-night cooking is in the evening and not counted; mid-week capped at 45 min hands-on).
int windowMinutes(String kind) => sessionWindowMin(kind);

/// Date of a session of the prep week starting at [weekStart] (a Friday).
DateTime sessionDayOf(DateTime weekStart, String kind, int midweekIdx) {
  final w = dateOnly(weekStart);
  final i = switch (kind) { 'friday' => 0, 'saturday' => 1, _ => midweekIdx };
  return DateTime(w.year, w.month, w.day + i);
}

/// The first session of the week of [weekStart] whose day is not before [today] (Friday, then Saturday,
/// then mid-week, in date order), or null when all of them are past.
String? nextSessionKind(DateTime weekStart, int midweekIdx, DateTime today) {
  final order = [for (final k in sessionKinds) (k, sessionDayOf(weekStart, k, midweekIdx))]..sort((a, b) => a.$2.compareTo(b.$2));
  final t = dateOnly(today);
  for (final e in order) {
    if (!e.$2.isBefore(t)) return e.$1;
  }
  return null;
}

/// When a session's own work is over for the day: its window after its default start, but never before 21:00 (the
/// household is done with the kitchen by then). R8-U3.
DateTime sessionEndsAt(String kind, DateTime day) {
  final byWindow = defaultStart(day, kind).add(Duration(minutes: windowMinutes(kind)));
  final evening = DateTime(day.year, day.month, day.day, 21);
  return byWindow.isAfter(evening) ? byWindow : evening;
}

/// R8-U3: the date the prep logic counts as "today" for the prep week of [weekStart]: the real day, or tomorrow once
/// a session that sits on today's date is over ("Friday night": the Friday session is past, Saturday is the next one).
DateTime prepToday(DateTime now, DateTime weekStart, int midweekIdx) {
  final d = dateOnly(now);
  for (final k in sessionKinds) {
    if (sessionDayOf(weekStart, k, midweekIdx) == d && !now.isBefore(sessionEndsAt(k, d))) return addDays(d, 1);
  }
  return d;
}

bool _inWeek(DateTime weekStart, DateTime today) {
  final w = dateOnly(weekStart);
  final t = dateOnly(today);
  return !t.isBefore(w) && t.isBefore(addDays(w, 7));
}

/// The session that carries the work now: the first one not past; when every session of the week is past
/// but today is still inside the week (first use or planning late in the week), the mid-week session runs
/// late as "today, catch-up" so the remaining sauces always have somewhere to be made.
String? effectiveNextKind(DateTime weekStart, int midweekIdx, DateTime today) =>
    nextSessionKind(weekStart, midweekIdx, today) ?? (_inWeek(weekStart, today) ? 'midweek' : null);

/// True when [kind] is the late "today, catch-up" session (see [effectiveNextKind]).
bool isCatchUpSession(DateTime weekStart, String kind, int midweekIdx, DateTime today) =>
    kind == 'midweek' && nextSessionKind(weekStart, midweekIdx, today) == null && _inWeek(weekStart, today);

/// A session still worth building: its day is not past, or it is the late catch-up session.
bool isLiveSession(DateTime weekStart, String kind, int midweekIdx, DateTime today) =>
    !sessionDayOf(weekStart, kind, midweekIdx).isBefore(dateOnly(today)) || isCatchUpSession(weekStart, kind, midweekIdx, today);

/// Start time of a session: its default start on its day, or this evening for the late catch-up session.
DateTime sessionStartFor(DateTime weekStart, String kind, int midweekIdx, DateTime today) => isCatchUpSession(weekStart, kind, midweekIdx, today)
    ? defaultStart(dateOnly(today), kind)
    : defaultStart(sessionDayOf(weekStart, kind, midweekIdx), kind);

/// Settings key holding the component-batch details (and flags) of one prep session.
String miseSettingKey(String sessionId) => 'prep.mise.$sessionId';

/// Live mid-week weekday setting (DateTime weekday, default Tuesday) as a day index.
final midweekIndexProvider = Provider<int>((ref) {
  final v = ref.watch(settingProvider(midweekDaySettingKey)).value;
  return midweekIndexFromWeekday(int.tryParse(v ?? ''));
});

/// Component batches of a session (by PrepSession id), kept in Settings.
final miseSnapshotProvider = StreamProvider.family<MiseSnapshot, String>((ref, sessionId) {
  final db = ref.watch(dbProvider);
  return (db.select(db.settings)..where((t) => t.key.equals(miseSettingKey(sessionId))))
      .watchSingleOrNull()
      .map((r) => MiseSnapshot.decode(r?.value));
});

class BuiltSession {
  final PrepSession row;
  final ScheduleResult result;

  /// The fitted list this session was built from (what a later session of the cascade reads, R8-U3).
  final PrepList? list;
  const BuiltSession(this.row, this.result, {this.list});
}

/// The session as the live plan would build it right now (nothing saved).
class LiveSession {
  final ScheduleResult result;

  /// The fitted list, with the work of past sessions moved into this one when it is the next
  /// session that is not past.
  final PrepList list;
  final List<PlannedDish> planned;

  /// Past sessions whose unticked work this session carries (E17).
  final List<PastSession> caughtUp;

  /// Work that fitted in no session (top-ups, catch-up): named with its minutes, not in the task list (R3-U4).
  final List<FitNote> tooMuch;
  /// The week runs on commissary stock: the sessions are freshness sessions (shorter windows, thaw wave).
  final bool freshness;
  const LiveSession(this.result, this.list, this.planned, this.caughtUp, {this.tooMuch = const [], this.freshness = false});
}

/// One at a time: every tick and untick is a read-modify-write of the session's done list.
final _doneQueue = SerialQueue();

class PrepRepository {
  final AppDatabase db;

  /// The clock a tick is stamped with (a bag is "packed" on the day its pack task is ticked).
  final DateTime Function() clock;
  PrepRepository(this.db, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  /// Dishes planned in the prep week starting at [weekStart] (a Friday).
  ///
  /// R8-U2: with [today] (the week contains it) a dinner that is already cooked, or whose day is past, is not planned
  /// work any more: no job is offered for it. Without [today] only skipped and eaten-out entries are left out.
  Future<List<PlannedDish>> plannedForWeek(DateTime weekStart, {DateTime? today}) async {
    final from = dateOnly(weekStart);
    final to = addDays(from, 7);
    final live = today != null && _inWeek(from, today);
    final entries = await (db.select(db.planEntries)
          ..where((e) =>
              e.deleted.equals(false) &
              e.day.isBiggerOrEqualValue(live ? dateOnly(today) : from) &
              e.day.isSmallerThanValue(to) &
              e.status.isNotIn(live ? const ['skipped', 'eaten_out', 'cooked'] : const ['skipped', 'eaten_out']) &
              e.dishId.isNotNull())
          ..orderBy([(e) => OrderingTerm.asc(e.day)]))
        .get();
    if (entries.isEmpty) return [];
    final ids = entries.map((e) => e.dishId!).toSet();
    final dishes = await (db.select(db.dishes)..where((d) => d.id.isIn(ids) & d.deleted.equals(false))).get();
    final byId = {for (final d in dishes) d.id: d};
    final out = <PlannedDish>[];
    for (final e in entries) {
      final d = byId[e.dishId];
      if (d == null) continue;
      out.add(PlannedDish(
        dishId: d.id,
        name: d.name,
        nameAr: d.nameAr,
        slot: e.slot,
        day: dateOnly(e.day),
        proteinType: d.proteinType,
        splitNote: d.splitNote,
        freezer: FreezerInfo.parse(d.freezerJson),
        tasks: decodeList(d.prepTasksJson, PrepTask.fromJson),
        componentIds: [for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson)) r.componentId],
        tags: decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).toList(),
      ));
    }
    return out;
  }

  /// Mid-week session day index from the setting.
  Future<int> midweekIndex() async =>
      midweekIndexFromWeekday(int.tryParse(await getSetting(db, midweekDaySettingKey) ?? ''));

  /// The week's component batches (sauces, pickles, rubs...) from the plan, existing stock and
  /// the mid-week day. Batches made in this week's own sessions are ignored as stock so that
  /// rebuilding a session gives the same list.
  Future<PrepList> computePrepList(DateTime weekStart, {bool ignoreOwnWeekBatches = true, DateTime? today}) async {
    final from = dateOnly(weekStart);
    final to = addDays(from, 7);
    final entries = await (db.select(db.planEntries)
          ..where((e) => e.deleted.equals(false) & e.day.isBiggerOrEqualValue(addDays(from, -1)) & e.day.isSmallerThanValue(addDays(to, 1))))
        .get();
    final dishes = {for (final d in await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get()) d.id: d};
    final comps = {
      for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
    };
    final weekSessions = await (db.select(db.prepSessions)
          ..where((s) => s.deleted.equals(false) & s.day.isBiggerOrEqualValue(from) & s.day.isSmallerThanValue(to)))
        .get();
    final own = weekSessions.map((s) => s.id).toSet();
    final stock = [
      for (final b in await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false) & t.status.equals('active'))).get())
        if (b.qtyLeft > 0 && !(ignoreOwnWeekBatches && own.contains(b.sessionId))) StockBatch.fromRow(b),
    ];
    // Every session reads the same fitted split, so Friday, Saturday and mid-week agree on who
    // makes what (and nothing is made twice).
    final stocked = await _stockedDishIds(from);
    final fitted = fitPrepList(
      weekStart: from,
      needs: needsFromPlan(weekStart: from, entries: entries, dishes: dishes, components: comps, stockedDishIds: stocked),
      components: comps,
      planned: await plannedForWeek(from),
      stock: stock,
      midweekIndex: await midweekIndex(),
      stockedDishIds: stocked,
    ).list;
    return today != null && _inWeek(from, today) ? withoutPastBatches(fitted, daysBetweenDates(from, today)) : fitted;
  }

  /// Dishes whose planned dinners of the week are all backed by a Monthly Commissary bag, so Friday prep skips their
  /// protein-prep & pack tasks (and the shop walk when every dinner is stocked).
  ///
  /// Counted per bag, not per dish: a bag is unclaimed stock (frozen, no cook day) or a bag already claimed for a
  /// dinner of this week and packed before it (the claim, [FreezerRepository.reconcileWithPlan], must not make a dish
  /// lose its stocked status). One bag covers one planned dinner, so a dish planned twice with one bag is not stocked.
  /// Bags packed on or after [weekStart] are the week's own prep, never stock (same rule as the shopping pool).
  Future<Set<String>> stockedDishIdsForWeek(DateTime weekStart) => _stockedDishIds(weekStart);

  Future<Set<String>> _stockedDishIds(DateTime weekStart) async {
    final from = dateOnly(weekStart);
    final to = addDays(from, 7);
    final bags = await (db.select(db.freezerBags)..where((b) => b.deleted.equals(false) & b.dishId.isNotNull())).get();
    // Bags this week's own "Pack & label" ticks made are the week's prep, never stock, whatever date they were packed on
    // (a session ticked the evening before still makes them): a ticked pack task of the week names dish and cook day.
    final own = <String>{};
    for (final sess in await (db.select(db.prepSessions)
          ..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(from) & t.day.isSmallerThanValue(to)))
        .get()) {
      for (final e in decodeDone(sess.doneJson).entries) {
        if (!e.value) continue;
        final pk = parsePackKey(e.key);
        if (pk != null) own.add('${pk.dishId}|${dayStamp(pk.cookDay)}');
      }
    }
    final avail = <String, int>{};
    for (final b in bags) {
      if (!bagIsActive(b) || b.emergencyBuffer) continue;
      if (b.cookDay != null && own.contains('${b.dishId}|${dayStamp(b.cookDay!)}')) continue;
      final unclaimed = b.cookDay == null && b.location == 'freezer' && b.status == 'frozen';
      final claimed = b.cookDay != null &&
          (b.location == 'freezer' || b.location == 'fridge') &&
          !dateOnly(b.cookDay!).isBefore(from) &&
          dateOnly(b.cookDay!).isBefore(to) &&
          dateOnly(b.packedOn).isBefore(from);
      if (unclaimed || claimed) avail[b.dishId!] = (avail[b.dishId!] ?? 0) + 1;
    }
    if (avail.isEmpty) return const {};
    final need = <String, int>{};
    for (final p in await plannedForWeek(from)) {
      if (p.isDinner) need[p.dishId] = (need[p.dishId] ?? 0) + 1;
    }
    return {
      for (final e in avail.entries)
        if (e.value >= (need[e.key] ?? 1)) e.key,
    };
  }

  Future<Map<String, MiseComponent>> _miseComponents() async => {
        for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
      };

  /// The soak jobs of the night [night] for the session that starts the next morning ("Thursday night: soak 400 g
  /// dried fava beans"): empty when no session starts tomorrow or nothing soaks (R3-U6).
  Future<List<FitNote>> soakNotesForNight(DateTime night, {Map<DateTime, PrepList>? cache}) async {
    final morrow = addDays(dateOnly(night), 1);
    final week = prepWeekStart(morrow);
    final mi = await midweekIndex();
    final kinds = [for (final k in sessionKinds) if (sessionDayOf(week, k, mi) == morrow) k];
    if (kinds.isEmpty) return const [];
    // cheap guard before the (slow) fit: does any dish of the week use a component that soaks before the session?
    final comps = await (db.select(db.components)..where((t) => t.deleted.equals(false))).get();
    final soaking = {for (final c in comps) if (ComponentPrep.parse(c.prepJson).soakBefore) c.id};
    if (soaking.isEmpty) return const [];
    final planned = await plannedForWeek(week);
    if (!planned.any((p) => p.componentIds.any(soaking.contains))) return const [];
    final list = cache?[week] ?? await computePrepList(week);
    cache?[week] = list;
    final namesAr = await ingredientNamesAr(db);
    return [for (final k in kinds) ...nightBeforeSoaks(list, k, morrow, namesAr: namesAr)];
  }

  /// Components that a session not yet done will make before [cookDay]'s dinner, with the day of that session: the pull list of
  /// the dinner says "planned for Sat" for them (neutral) instead of "no prepped batch" (red). Only sessions from [now]
  /// on count (the fitter may have moved the job to a later session); a ticked job is made, not planned.
  Future<Map<String, DateTime>> scheduledBatchDays(DateTime cookDay, {DateTime? now}) async {
    final cook = dateOnly(cookDay);
    final week = prepWeekStart(cook);
    final t = dateOnly(now ?? DateTime.now());
    final mi = await midweekIndex();
    final list = await computePrepList(week);
    final out = <String, DateTime>{};
    for (final k in sessionKinds) {
      final day = sessionDayOf(week, k, mi);
      if (day.isBefore(t) || day.isAfter(cook)) continue;
      final row = await sessionFor(day, k);
      final done = row == null ? const <String, bool>{} : decodeDone(row.doneJson);
      for (final b in list.forSession(k)) {
        if (b.atThaw || (done[b.taskKey] ?? false)) continue;
        final seen = out[b.componentId];
        if (seen == null || day.isBefore(seen)) out[b.componentId] = day;
      }
    }
    return out;
  }

  /// True when the week has at least one planned dish: an unplanned week gets no session (no phantom shop walk).
  Future<bool> weekHasPlan(DateTime weekStart) async => (await plannedForWeek(weekStart)).isNotEmpty;

  /// A fingerprint of what the plan means for prep: dish, day, slot, note and whether the entry is still
  /// to be cooked (planned and cooked count the same; skipped and eaten out differ). The saved session
  /// stores it; "Plan changed, rebuild?" shows only when it differs. The window is the session's plan week
  /// `[from, from+7)`, the same as the plan the session is built from (R3-B4), plus the reheat entry on the next Friday (R4-B10).
  Future<String> planFingerprint(DateTime weekStart) async {
    final from = dateOnly(weekStart);
    final rows = await (db.select(db.planEntries)
          ..where((e) => e.deleted.equals(false) & e.dishId.isNotNull() & e.day.isBiggerOrEqualValue(from) & e.day.isSmallerThanValue(addDays(from, 8))))
        .get();
    // R4-B10: a reheat entry on the NEXT Friday adds 1/3 to this week's dish (cooked the day before), so it is part of
    // this week's fingerprint; any other entry of that day belongs to the next week.
    final lastDay = addDays(from, 7);
    final lines = [
      for (final e in rows)
        if (e.day.isBefore(lastDay) || isReheatEntry(e)) '${dayStamp(e.day)}|${e.slot}|${e.dishId}|${e.status == 'skipped' || e.status == 'eaten_out' ? e.status : 'on'}|${e.note ?? ''}',
    ]..sort();
    var h = 0x811c9dc5;
    for (final c in lines.join('\n').codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16);
  }

  Stream<PrepSession?> watchSession(DateTime day, String kind) =>
      _sessionQuery(day, kind).watchSingleOrNull();

  Future<PrepSession?> sessionFor(DateTime day, String kind) =>
      _sessionQuery(day, kind).getSingleOrNull();

  /// The newest one: two phones that built the same session before they synced can leave two rows.
  SimpleSelectStatement<$PrepSessionsTable, PrepSession> _sessionQuery(DateTime day, String kind) => db.select(db.prepSessions)
    ..where((s) => s.deleted.equals(false) & s.kind.equals(kind) & s.day.equals(dateOnly(day)))
    ..orderBy([(s) => OrderingTerm.desc(s.updatedAt), (s) => OrderingTerm.asc(s.id)])
    ..limit(1);

  /// The session [kind] of the week of [weekStart] as the live plan builds it. When the week is opened
  /// after a session's day (Thursday planning is fine; Saturday planning is not), that past session's
  /// unticked work moves to the next session that is not past (E17).
  Future<LiveSession> liveSession(DateTime weekStart, String kind, {DateTime? now, int burners = 4, PrepList? rawList, PrepList? carrierList, bool pullCarrier = false}) async {
    final week = dateOnly(weekStart);
    final mi = await midweekIndex();
    final day = sessionDayOf(week, kind, mi);
    // R8-U3: once today's own session is over (Friday night) the day counts as tomorrow: that session is past and the
    // next one carries its unticked work.
    final today = prepToday(now ?? DateTime.now(), week, mi);
    // R8-U2: a dinner already cooked or past offers no job.
    final planned = await plannedForWeek(week, today: today);
    var list = rawList ?? await computePrepList(week, today: today);
    final order = [for (final k in sessionKinds) (k, sessionDayOf(week, k, mi))]..sort((a, b) => a.$2.compareTo(b.$2));
    final carrier = effectiveNextKind(week, mi, today);
    final carries = carrier == kind;
    // R8-U3: a session that comes AFTER the one carrying the past sessions' work reads the carrier's list: what the carrier
    // moved on to this session (it had no room for it) is made here, so no job is left in no session. The cascade hands the
    // carrier's list down ([carrierList]); a session built on its own asks for it with [pullCarrier] (the Prep screen does).
    if (!carries && carrier != null && _inWeek(week, today) && sessionDayOf(week, carrier, mi).isBefore(day) && order.any((e) => e.$2.isBefore(today))) {
      if (carrierList != null) {
        list = carrierList;
      } else if (pullCarrier) {
        list = (await liveSession(week, carrier, now: now, burners: burners, rawList: list)).list;
      }
    }
    final past = <PastSession>[];
    var pastWasBuilt = false;
    if (carries) {
      for (final e in order) {
        if (!e.$2.isBefore(today) || e.$1 == kind) continue;
        final row = await sessionFor(e.$2, e.$1);
        if (row != null) pastWasBuilt = true;
        final done = row == null ? const <String, bool>{} : decodeDone(row.doneJson);
        past.add(PastSession(e.$1, e.$2, doneKeys: {for (final x in done.entries) if (x.value) x.key}));
      }
      list = await _withTopUps(week, list, mi, kind);
    }
    final stocked = await _stockedDishIds(week);
    var merged = past.isEmpty ? list : withCatchUp(list, kind, past);
    final later = [for (final b in list.batches) if (b.role == 'marinade' && !b.atThaw && !b.frozen && b.session != 'friday') b];
    var extra = past.isEmpty ? const <SessionTask>[] : catchUpTasks(past: past, planned: planned, later: later, stockedDishIds: stocked);
    var tooMuch = const <FitNote>[];
    // R3-U4: work an edit adds to a week that was already built (top-ups, what a built-but-unticked past session
    // leaves) goes through the same cap as the planner's own batches. A week that is first planned late has no
    // earlier plan to protect: its catch-up session carries every batch and says by how much it overruns (R2-M5).
    final carried = (past.isNotEmpty && pastWasBuilt) || merged.batches.any((b) => b.isTopUp);
    if (carries && kind != 'friday' && carried) {
      final fit = fitCarry(
        kind: kind,
        weekStart: week,
        midweekIndex: mi,
        planned: planned,
        list: merged,
        extra: extra,
        components: await _miseComponents(),
        today: today,
        burners: burners,
        stockedDishIds: stocked,
      );
      merged = fit.list;
      extra = fit.extra;
      tooMuch = fit.tooMuch;
      merged = PrepList(merged.batches, merged.flags, moved: reconcileMoved(merged.moved, merged, fit.moved), hints: merged.hints);
    } else if (carries) {
      merged = PrepList(merged.batches, merged.flags, moved: reconcileMoved(merged.moved, merged, const []), hints: merged.hints);
    }
    // R8-U3: a session of this week that is already past keeps only what was ticked in it: the rest moved to the session
    // that carries it, so nothing is offered twice and nothing waits in a session nobody can still do.
    final isPast = _inWeek(week, today) && day.isBefore(today) && !isCatchUpSession(week, kind, mi, today);
    var plannedHere = planned;
    Set<String>? onlyKeys;
    if (isPast) {
      final row = await sessionFor(day, kind);
      onlyKeys = {for (final e in (row == null ? const <String, bool>{} : decodeDone(row.doneJson)).entries) if (e.value) e.key};
      plannedHere = await plannedForWeek(week);
      final all = await computePrepList(week);
      merged = PrepList([for (final b in all.batches) if (b.session != kind || b.atThaw || onlyKeys.contains(b.taskKey)) b], all.flags, moved: const [], hints: const {});
    }
    // Freshness week: every dinner is a bag. Friday and mid-week keep the week fresh (crisp veg, pickles) and move the
    // next 2-3 days of bags to the fridge; the session names the bags.
    final fresh = isFreshnessWeek(planned, stocked);
    if (fresh && (kind == 'friday' || kind == 'midweek')) {
      final repo = FreezerRepository(db);
      final wave = planThawWave(await repo.all(), day, cookedDishIds: await repo.cookedDishIds());
      final here = merged.forSession(kind).where((b) => !b.atThaw);
      extra = [
        ...extra,
        ...freshnessTasks(
          kind: kind,
          thaw: wave,
          hasVegKit: here.any((b) => b.componentId == greensKitId || b.componentId == cutVegKitId),
          hasPickle: here.any((b) => b.role == 'pickle'),
        ),
      ];
    }
    final result = scheduleWeekSession(
      kind: kind,
      sessionDay: day,
      planned: plannedHere,
      list: merged,
      burners: burners,
      extra: extra,
      onlyKeys: onlyKeys,
      stockedDishIds: stocked,
    );
    return LiveSession(result, merged, plannedHere, past, tooMuch: tooMuch, freshness: fresh);
  }

  /// R2-M6: a component that was ticked (jars made) and whose need grew since (dinners added after the
  /// prep) gets a top-up batch for the difference in the session that carries the work now. "Made" is what
  /// is still in the week's own jars (what the cooked dinners did not use), so a dinner cooked from the jar
  /// never counts as a shortfall.
  Future<PrepList> _withTopUps(DateTime week, PrepList list, int mi, String target) async {
    final rows = {
      for (final k in sessionKinds) k: await sessionFor(sessionDayOf(week, k, mi), k),
    };
    if (rows.values.every((r) => r == null)) return list;
    final ids = [for (final r in rows.values) if (r != null) r.id];
    final jars = await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false) & t.status.equals('active') & t.sessionId.isIn(ids))).get();
    final done = {for (final e in rows.entries) e.key: e.value == null ? const <String, bool>{} : decodeDone(e.value!.doneJson)};
    bool isDone(PlannedBatch b) {
      final m = done[b.session] ?? const {};
      if (m[b.taskKey] ?? false) return true;
      if (!b.frozen) return false;
      // The freezer part of a split batch is made by the fridge part's tick; when that sibling has left the list (its
      // first need is already past) the jar the tick made is the proof it was made.
      if (jars.any((j) => j.componentId == b.componentId && ids.any((sid) => j.id == 'pb-$sid-${b.key}'))) return true;
      return list.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session && (m[o.taskKey] ?? false));
    }

    final extra = <PlannedBatch>[];
    for (final b in list.batches) {
      if (b.atThaw || b.isTopUp || !isDone(b)) continue;
      var left = 0.0;
      for (final j in jars) {
        if (j.componentId != b.componentId) continue;
        for (final sid in ids) {
          if (j.id == 'pb-$sid-${b.key}' || j.id == 'pb-$sid-${b.key}$topUpSuffix') left += j.qtyLeft;
        }
      }
      final diff = b.needQty - left;
      final floor = (b.unit == 'g' || b.unit == 'ml') ? 5.0 : 0.5;
      if (diff <= floor || diff < b.needQty * 0.1) continue;
      final shelf = b.shelfDays(sessionDayOf(week, b.session, mi));
      extra.add(b.topUp(diff, session: target, shelf: shelf));
    }
    if (extra.isEmpty) return list;
    return PrepList([...list.batches, ...extra], list.flags, moved: list.moved, hints: list.hints);
  }

  /// Runs the scheduler for the week's planned dishes, saves the session and sets reminders.
  Future<BuiltSession> buildAndSave({
    required DateTime weekStart,
    required String kind,
    DateTime? startAt,
    int burners = 4,
    bool reminders = true,
    DateTime? now,
    bool cascade = true,
    bool pullCarrier = false,
  }) async {
    final built = await _buildOne(weekStart: weekStart, kind: kind, startAt: startAt, burners: burners, reminders: reminders, now: now, pullCarrier: pullCarrier);
    if (!cascade) return built;
    // R6-U1: the fit is one split of the whole week. A rebuilt session may move jobs to a later session (or pull
    // them back), so every later, not-yet-started session that was already built is rebuilt too (ticks kept, own
    // start time kept). Then each scheduled job is in exactly one saved session.
    final mi = await midweekIndex();
    final week = dateOnly(weekStart);
    final today = prepToday(now ?? DateTime.now(), week, mi);
    final myDay = sessionDayOf(week, kind, mi);
    final later = [for (final k in sessionKinds) if (k != kind && sessionDayOf(week, k, mi).isAfter(myDay)) k]
      ..sort((a, b) => sessionDayOf(week, a, mi).compareTo(sessionDayOf(week, b, mi)));
    final carrierKind = effectiveNextKind(week, mi, today);
    var carrierList = carrierKind == kind ? built.list : null;
    for (final k in later) {
      final d = sessionDayOf(week, k, mi);
      if (d.isBefore(today)) continue;
      final row = await sessionFor(d, k);
      if (row == null) continue;
      final b = await _buildOne(weekStart: weekStart, kind: k, startAt: row.startAt, burners: burners, reminders: reminders, now: now, carrierList: carrierList);
      if (carrierKind == k) carrierList = b.list;
    }
    return built;
  }

  Future<BuiltSession> _buildOne({
    required DateTime weekStart,
    required String kind,
    DateTime? startAt,
    int burners = 4,
    bool reminders = true,
    DateTime? now,
    PrepList? carrierList,
    bool pullCarrier = false,
  }) async {
    final mi = await midweekIndex();
    final day = sessionDayOf(weekStart, kind, mi);
    final live = await liveSession(weekStart, kind, now: now, burners: burners, carrierList: carrierList, pullCarrier: pullCarrier);
    final planned = live.planned;
    final mise = live.list;
    // The shop walk belongs to Friday only.
    final result = live.result;
    final today = prepToday(now ?? DateTime.now(), dateOnly(weekStart), mi);
    // The late "today, catch-up" session starts this evening, not on its (past) day.
    final start = startAt ?? (isCatchUpSession(dateOnly(weekStart), kind, mi, today) ? defaultStart(today, kind) : defaultStart(day, kind));
    final json = encodeList(result.tasks);
    final existing = await sessionFor(day, kind);
    final id = existing?.id ?? await sharedRowId(db, 'prep_sessions', 'prep-${dateOnly(day).toIso8601String().substring(0, 10)}-$kind');
    // R6-U2: the fingerprint is saved BEFORE the row changes, so whoever reacts to the row write reads the new one.
    await setSetting(db, prepFingerprintKey(id), await planFingerprint(weekStart));
    if (existing == null) {
      await db.into(db.prepSessions).insert(PrepSessionsCompanion.insert(
            id: id,
            updatedAt: Value(DateTime.now()),
            day: day,
            kind: kind,
            timelineJson: Value(json),
            doneJson: Value(freshDoneJson(DateTime.now())),
            startAt: Value(start),
          ));
    } else {
      await (db.update(db.prepSessions)..where((s) => s.id.equals(id))).write(PrepSessionsCompanion(
        timelineJson: Value(json),
        // A rebuild keeps the ticks of every task that is still in the new timeline.
        doneJson: Value(_keptDoneJson(existing.doneJson, result.tasks.map((t) => t.key).toSet())),
        startAt: Value(start),
        updatedAt: Value(DateTime.now()),
      ));
    }
    if (reminders) {
      await guardedReminderRun(() => schedulePrepReminders(startAt: start, kind: kind, planned: planned));
    }
    final row = (await sessionFor(day, kind))!;
    final cap = midweekCapFor(planned, DateTime(day.year, day.month, day.day), freshness: live.freshness);
    await setSetting(
      db,
      miseSettingKey(row.id),
      MiseSnapshot(
        mise.forSession(kind),
        mise.flags,
        moved: [for (final m in mise.moved) if (m.from == kind || m.to == kind) m],
        hints: overrunOf(kind, result, capMin: cap, freshness: live.freshness) > 0 ? overrunHints(kind, result, mise, planned) : const [],
        capMin: kind == 'midweek' ? cap : null,
        freshness: live.freshness,
        atThaw: mise.atThawFor(kind),
        tooMuch: live.tooMuch,
        nightBefore: nightBeforeSoaks(mise, kind, day, namesAr: await ingredientNamesAr(db)),
      ).encode(),
    );
    return BuiltSession(row, result, list: mise);
  }

  /// After the mid-week day changed: if this week's mid-week session exists on the new day,
  /// re-plan the prep reminders from it (marinade heads-ups + session start).
  Future<void> refreshMidweekReminders(DateTime weekStart) async {
    final day = sessionDayOf(weekStart, 'midweek', await midweekIndex());
    final s = await sessionFor(day, 'midweek');
    if (s == null) return;
    await schedulePrepReminders(
      startAt: s.startAt ?? defaultStart(day, 'midweek'),
      kind: 'midweek',
      planned: await plannedForWeek(weekStart),
    );
  }

  Future<void> setStart(String sessionId, DateTime startAt) =>
      (db.update(db.prepSessions)..where((s) => s.id.equals(sessionId)))
          .write(PrepSessionsCompanion(startAt: Value(startAt), updatedAt: Value(DateTime.now())));

  /// Puts back a session's ticks after a rebuild was undone (only the keys the new timeline still has matter).
  Future<void> restoreDoneJson(String sessionId, String doneJson) =>
      _doneQueue.run(() => (db.update(db.prepSessions)..where((s) => s.id.equals(sessionId)))
          .write(PrepSessionsCompanion(doneJson: Value(doneJson), updatedAt: Value(DateTime.now()))));

  /// Flips one task from its stored state (not from what the screen last drew, which can be a tick
  /// behind) and returns the new state and the bag label of a pack task.
  Future<({bool done, String? label})> toggleDone(PrepSession session, String key) => _doneQueue.run(() async {
        final fresh = await (db.select(db.prepSessions)..where((s) => s.id.equals(session.id))).getSingleOrNull();
        final now = !(doneFlags((fresh ?? session).doneJson)[key] ?? false);
        return (done: now, label: await _setDoneNow(session, key, now));
      });

  /// Sets one task's done flag; "Pack & label" tasks also create/remove the freezer bag.
  /// Returns the label text the bag prints (protein · treatment · split · cook day · packed date,
  /// where it goes) when ticking a pack task, so the screen can show it; null otherwise.
  Future<String?> setDone(PrepSession session, String key, bool done) => _doneQueue.run(() => _setDoneNow(session, key, done));

  Future<String?> _setDoneNow(PrepSession session, String key, bool done) async {
    final fresh = await (db.select(db.prepSessions)..where((s) => s.id.equals(session.id))).getSingleOrNull();
    final stamp = DateTime.now();
    // Timestamped entries (an untick is kept as a tombstone) so two devices merge per task.
    final map = parseDoneEntries((fresh ?? session).doneJson);
    map[key] = DoneEntry(done, stamp.toUtc());
    await (db.update(db.prepSessions)..where((s) => s.id.equals(session.id)))
        .write(PrepSessionsCompanion(doneJson: Value(encodeDoneEntries(map)), updatedAt: Value(stamp)));
    // Only the batch whose own task this is (exact task key), never one found by parsing the key.
    await _syncComponentBatch(session, key, done);
    final pack = parsePackKey(key);
    if (pack != null) {
      if (done) {
        final id = await createBagForPack(pack.dishId, pack.cookDay, packedOn: dateOnly(clock()));
        final bag = id == null ? null : await FreezerRepository(db).byId(id);
        return bag == null ? null : '${bag.label} (${bag.location})';
      } else {
        await removeBagForPack(pack.dishId, pack.cookDay);
      }
    }
    return null;
  }

  /// Ticking a component task puts the jar in the fridge (or freezer) stock; un-ticking takes it
  /// out again unless some of it was already used. The batch id is derived from the session and
  /// the batch key, so ticking twice never duplicates it.
  Future<void> _syncComponentBatch(PrepSession session, String taskKey, bool done, {DateTime? now}) async {
    if (batchKeyOfTask(taskKey) == null) return;
    final snap = MiseSnapshot.decode(await getSetting(db, miseSettingKey(session.id)));
    final b = snap.byTaskKey[taskKey];
    if (b == null) return;
    await _syncOneBatch(session, b, done, now: now);
    // A component cooked once and split into a fridge and a freezer part is one task: it makes both jars.
    if (!b.frozen) {
      for (final o in snap.batches) {
        if (o.frozen && o.componentId == b.componentId && o.session == b.session && o.isTopUp == b.isTopUp) await _syncOneBatch(session, o, done, now: now);
      }
    }
  }

  Future<void> _syncOneBatch(PrepSession session, PlannedBatch b, bool done, {DateTime? now}) async {
    final batchKey = b.key;
    final id = 'pb-${session.id}-$batchKey';
    final existing = await (db.select(db.prepBatches)..where((t) => t.id.equals(id))).getSingleOrNull();
    final stamp = Value(DateTime.now());
    if (done) {
      if (existing != null) {
        if (existing.deleted) {
          await (db.update(db.prepBatches)..where((t) => t.id.equals(id)))
              .write(PrepBatchesCompanion(deleted: const Value(false), status: const Value('active'), updatedAt: stamp));
        }
        return;
      }
      // Never a second jar of what an earlier session of the same week already made (a catch-up list that
      // still offers a ticked job): the same batch key in a sibling session counts as made.
      if (await _madeInSiblingSession(session, batchKey, b.componentId)) return;
      final madeOn = dateOnly(now ?? clock());
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
            id: id,
            updatedAt: stamp,
            componentId: b.componentId,
            name: b.name,
            madeOn: madeOn,
            useBy: b.useByWhenMadeOn(madeOn, session.day),
            qty: b.qty,
            qtyLeft: b.qty,
            unit: Value(b.unit),
            location: Value(b.location),
            sessionId: Value(session.id),
          ));
    } else if (existing != null && !existing.deleted && existing.qtyLeft >= existing.qty - 1e-6) {
      await (db.update(db.prepBatches)..where((t) => t.id.equals(id)))
          .write(PrepBatchesCompanion(deleted: const Value(true), updatedAt: stamp));
    }
  }

  Future<bool> _madeInSiblingSession(PrepSession session, String batchKey, String componentId) async {
    final week = prepWeekStart(session.day);
    final sessions = await (db.select(db.prepSessions)
          ..where((s) => s.deleted.equals(false) & s.day.isBiggerOrEqualValue(week) & s.day.isSmallerThanValue(DateTime(week.year, week.month, week.day + 7))))
        .get();
    final others = [for (final s in sessions) if (s.id != session.id) 'pb-${s.id}-$batchKey'];
    if (others.isEmpty) return false;
    final hit = await (db.select(db.prepBatches)..where((t) => t.id.isIn(others) & t.deleted.equals(false) & t.componentId.equals(componentId))).get();
    return hit.isNotEmpty;
  }

  /// Creates (once) the bag for a packed dinner: Mon-Thu -> freezer, Sat/Sun -> fridge.
  Future<String?> createBagForPack(String dishId, DateTime cookDay, {required DateTime packedOn}) async {
    final repo = FreezerRepository(db);
    final existing = await repo.findFor(dishId, cookDay);
    if (existing != null) return existing.id;
    // R8-U2: never a bag for a dinner that is already behind us: a cook day before the packing day, or a dinner already cooked.
    if (dateOnly(cookDay).isBefore(dateOnly(packedOn))) return null;
    final cooked = await (db.select(db.planEntries)
          ..where((e) => e.deleted.equals(false) & e.slot.equals('dinner') & e.dishId.equals(dishId) & e.day.equals(dateOnly(cookDay)) & e.status.equals('cooked')))
        .get();
    if (cooked.isNotEmpty) return null;
    final dish = await (db.select(db.dishes)..where((d) => d.id.equals(dishId))).getSingleOrNull();
    if (dish == null) return null;
    final comps = {
      for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
    };
    final items = atThawItemsFor(
      dishId: dish.id,
      proteinType: dish.proteinType,
      refs: decodeList(dish.componentsJson, DishComponentRef.fromJson),
      tasks: decodeList(dish.prepTasksJson, PrepTask.fromJson),
      freezer: FreezerInfo.parse(dish.freezerJson),
      components: comps,
      cookDay: cookDay,
      sessionDay: packedOn,
      ingredientNamesAr: await ingredientNamesAr(db),
    );
    final nb = buildBag(
      atThawOverride: atThawItemsNote(items),
      dishId: dish.id,
      dishName: dish.name,
      proteinType: dish.proteinType,
      splitNote: dish.splitNote,
      freezer: FreezerInfo.parse(dish.freezerJson),
      cookDay: cookDay,
      packedOn: packedOn,
    );
    final id = await repo.insertNew(nb);
    await guardedReminderRun(() => scheduleThawReminders(db), name: 'thaw');
    return id;
  }

  Future<void> removeBagForPack(String dishId, DateTime cookDay) async {
    final repo = FreezerRepository(db);
    final b = await repo.findFor(dishId, cookDay);
    if (b != null && b.status != 'used' && b.status != 'discarded') {
      await repo.softDelete(b.id);
      await guardedReminderRun(() => scheduleThawReminders(db), name: 'thaw');
    }
  }
}

/// Settings key of the plan fingerprint a session was built from.
String prepFingerprintKey(String sessionId) => 'prep.fp.$sessionId';

/// done_json of a rebuilt session: a reset marker plus the ticked tasks that are still in the timeline.
String _keptDoneJson(String old, Set<String> keys) {
  final now = DateTime.now().toUtc();
  final kept = <String, DoneEntry>{doneResetKey: DoneEntry(true, now)};
  for (final e in parseDoneEntries(old).entries) {
    if (e.key == doneResetKey || !e.value.v || !keys.contains(e.key)) continue;
    kept[e.key] = DoneEntry(true, now);
  }
  return encodeDoneEntries(kept);
}

/// Task key -> done flag. Reads both the timestamped and the old `{"key": true}` format.
Map<String, bool> decodeDone(String json) => doneFlags(json);

final prepRepoProvider = Provider<PrepRepository>((ref) => PrepRepository(ref.watch(dbProvider)));

/// Component id -> the day of the session that will make it before [cookDay]'s dinner (see [PrepRepository.scheduledBatchDays]).
final scheduledBatchDaysProvider = FutureProvider.autoDispose.family<Map<String, DateTime>, DateTime>((ref, cookDay) {
  ref.watch(prepBatchesProvider); // a ticked job makes a jar: re-read
  return ref.watch(prepRepoProvider).scheduledBatchDays(cookDay, now: ref.watch(todayProvider));
});

/// dishId -> name, for the per-dish view.
final dishNamesProvider = StreamProvider<Map<String, String>>((ref) {
  final db = ref.watch(dbProvider);
  return db.select(db.dishes).watch().map((rows) => {for (final d in rows) d.id: d.name});
});

/// dishId -> Arabic name (the English name when a dish has none), for the Arabic per-dish view (R3-U9).
final dishNamesArProvider = StreamProvider<Map<String, String>>((ref) {
  final db = ref.watch(dbProvider);
  return db.select(db.dishes).watch().map((rows) => {for (final d in rows) d.id: (d.nameAr ?? '').trim().isNotEmpty ? d.nameAr! : d.name});
});

/// True when a "boil ... eggs" job was ticked in a prep session that is on or before [day] and at most 5 days
/// earlier (boiled eggs keep about 5 days). Today shows "peel boiled eggs" only then.
final boiledEggsMadeProvider = StreamProvider.autoDispose.family<bool, DateTime>((ref, day) {
  final db = ref.watch(dbProvider);
  final d = dateOnly(day);
  // a stream on the sessions table: a tick in Prep re-runs it while Today is open (R3-B8)
  return (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.day.isSmallerOrEqualValue(d) & s.day.isBiggerOrEqualValue(addDays(d, -5)))).watch().map(boiledEggsTicked);
});

final _boilEggsRe = RegExp(r'boil.*eggs?|eggs?.*boil', caseSensitive: false);

/// True when one of [sessions] has a "boil ... eggs" job ticked.
bool boiledEggsTicked(Iterable<PrepSession> sessions) {
  for (final r in sessions) {
    final done = decodeDone(r.doneJson);
    for (final t in decodeList(r.timelineJson, ScheduledTask.fromJson)) {
      if ((done[t.key] ?? false) && _boilEggsRe.hasMatch(t.title)) return true;
    }
  }
  return false;
}

/// True while the week still has a planned dinner today or later (so the late catch-up session is worth showing).
final upcomingDinnersProvider = StreamProvider.autoDispose.family<bool, DateTime>((ref, week) {
  final db = ref.watch(dbProvider);
  final today = ref.watch(todayProvider);
  final from = dateOnly(week);
  return (db.select(db.planEntries)
        ..where((e) =>
            e.deleted.equals(false) &
            e.slot.equals('dinner') &
            e.dishId.isNotNull() &
            e.status.equals('planned') &
            e.day.isBiggerOrEqualValue(today) &
            e.day.isSmallerThanValue(addDays(from, 7))))
      .watch()
      .map((rows) => rows.isNotEmpty);
});

/// Hour of the day after which tonight's dinner no longer waits for prep work (R4-U2): a catch-up session that starts
/// in the evening cannot help a dinner that is cooked within the hour.
const catchUpDinnerCutoffHour = 16;

/// A planned, not yet cooked dinner that late prep work can still help: on a later day, or today before the cutoff.
final catchUpDinnersAheadProvider = StreamProvider.autoDispose.family<bool, DateTime>((ref, week) {
  final db = ref.watch(dbProvider);
  final now = ref.watch(clockProvider);
  final today = dateOnly(now);
  final fromDay = addDays(today, now.hour < catchUpDinnerCutoffHour ? 0 : 1);
  return (db.select(db.planEntries)
        ..where((e) =>
            e.deleted.equals(false) &
            e.slot.equals('dinner') &
            e.dishId.isNotNull() &
            e.status.equals('planned') &
            e.day.isBiggerOrEqualValue(fromDay) &
            e.day.isSmallerThanValue(addDays(dateOnly(week), 7))))
      .watch()
      .map((rows) => rows.isNotEmpty);
});
