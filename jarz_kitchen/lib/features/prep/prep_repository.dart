
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/sync/done_merge.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/serial_queue.dart';
import '../freezer/freezer_logic.dart';
import '../freezer/freezer_repository.dart';
import 'at_thaw.dart';
import 'prep_constants.dart';
import 'prep_list.dart';
import 'prep_reminders.dart';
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
  const BuiltSession(this.row, this.result);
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
  const LiveSession(this.result, this.list, this.planned, this.caughtUp);
}

/// One at a time: every tick and untick is a read-modify-write of the session's done list.
final _doneQueue = SerialQueue();

class PrepRepository {
  final AppDatabase db;
  PrepRepository(this.db);

  /// Dishes planned in the prep week starting at [weekStart] (a Friday).
  Future<List<PlannedDish>> plannedForWeek(DateTime weekStart) async {
    final from = dateOnly(weekStart);
    final to = from.add(const Duration(days: 7));
    final entries = await (db.select(db.planEntries)
          ..where((e) =>
              e.deleted.equals(false) &
              e.day.isBiggerOrEqualValue(from) &
              e.day.isSmallerThanValue(to) &
              e.status.isNotIn(const ['skipped', 'eaten_out']) &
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
  Future<PrepList> computePrepList(DateTime weekStart, {bool ignoreOwnWeekBatches = true}) async {
    final from = dateOnly(weekStart);
    final to = from.add(const Duration(days: 7));
    final entries = await (db.select(db.planEntries)
          ..where((e) => e.deleted.equals(false) & e.day.isBiggerOrEqualValue(from.subtract(const Duration(days: 1))) & e.day.isSmallerThanValue(to.add(const Duration(days: 1)))))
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
    return fitPrepList(
      weekStart: from,
      needs: needsFromPlan(weekStart: from, entries: entries, dishes: dishes, components: comps),
      components: comps,
      planned: await plannedForWeek(from),
      stock: stock,
      midweekIndex: await midweekIndex(),
    ).list;
  }

  Stream<PrepSession?> watchSession(DateTime day, String kind) =>
      (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.kind.equals(kind) & s.day.equals(dateOnly(day))))
          .watchSingleOrNull();

  Future<PrepSession?> sessionFor(DateTime day, String kind) =>
      (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.kind.equals(kind) & s.day.equals(dateOnly(day))))
          .getSingleOrNull();

  /// The session [kind] of the week of [weekStart] as the live plan builds it. When the week is opened
  /// after a session's day (Thursday planning is fine; Saturday planning is not), that past session's
  /// unticked work moves to the next session that is not past (E17).
  Future<LiveSession> liveSession(DateTime weekStart, String kind, {DateTime? now, int burners = 4}) async {
    final week = dateOnly(weekStart);
    final mi = await midweekIndex();
    final day = sessionDayOf(week, kind, mi);
    final planned = await plannedForWeek(week);
    final list = await computePrepList(week);
    final today = dateOnly(now ?? DateTime.now());
    final order = [for (final k in sessionKinds) (k, sessionDayOf(week, k, mi))]..sort((a, b) => a.$2.compareTo(b.$2));
    final next = order.where((e) => !e.$2.isBefore(today)).firstOrNull;
    final past = <PastSession>[];
    if (next != null && next.$1 == kind) {
      for (final e in order) {
        if (!e.$2.isBefore(today) || e.$1 == kind) continue;
        final row = await sessionFor(e.$2, e.$1);
        final done = row == null ? const <String, bool>{} : decodeDone(row.doneJson);
        past.add(PastSession(e.$1, e.$2, doneKeys: {for (final x in done.entries) if (x.value) x.key}));
      }
    }
    final merged = past.isEmpty ? list : withCatchUp(list, kind, past);
    final later = [for (final b in list.batches) if (b.role == 'marinade' && !b.atThaw && !b.frozen && b.session != 'friday') b];
    final result = scheduleWeekSession(
      kind: kind,
      sessionDay: day,
      planned: planned,
      list: merged,
      burners: burners,
      extra: past.isEmpty ? const [] : catchUpTasks(past: past, planned: planned, later: later),
    );
    return LiveSession(result, merged, planned, past);
  }

  /// Runs the scheduler for the week's planned dishes, saves the session and sets reminders.
  Future<BuiltSession> buildAndSave({
    required DateTime weekStart,
    required String kind,
    DateTime? startAt,
    int burners = 4,
    bool reminders = true,
    DateTime? now,
  }) async {
    final day = sessionDayOf(weekStart, kind, await midweekIndex());
    final live = await liveSession(weekStart, kind, now: now, burners: burners);
    final planned = live.planned;
    final mise = live.list;
    // The shop walk belongs to Friday only.
    final result = live.result;
    final start = startAt ?? defaultStart(day, kind);
    final json = encodeList(result.tasks);
    final existing = await sessionFor(day, kind);
    final id = existing?.id ?? newId();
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
        doneJson: Value(freshDoneJson(DateTime.now())),
        startAt: Value(start),
        updatedAt: Value(DateTime.now()),
      ));
    }
    if (reminders) {
      await guardedReminderRun(() => schedulePrepReminders(startAt: start, kind: kind, planned: planned));
    }
    final row = (await sessionFor(day, kind))!;
    await setSetting(
      db,
      miseSettingKey(row.id),
      MiseSnapshot(
        mise.forSession(kind),
        mise.flags,
        moved: [for (final m in mise.moved) if (m.from == kind || m.to == kind) m],
        hints: overrunOf(kind, result) > 0 ? overrunHints(kind, result, mise, planned) : const [],
        atThaw: mise.atThawFor(kind),
      ).encode(),
    );
    return BuiltSession(row, result);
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
        final id = await createBagForPack(pack.dishId, pack.cookDay, packedOn: session.day);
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
        if (o.frozen && o.componentId == b.componentId && o.session == b.session) await _syncOneBatch(session, o, done, now: now);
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
      final madeOn = dateOnly(now ?? DateTime.now());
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

  /// Creates (once) the bag for a packed dinner: Mon-Thu -> freezer, Sat/Sun -> fridge.
  Future<String?> createBagForPack(String dishId, DateTime cookDay, {required DateTime packedOn}) async {
    final repo = FreezerRepository(db);
    final existing = await repo.findFor(dishId, cookDay);
    if (existing != null) return existing.id;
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

/// Task key -> done flag. Reads both the timestamped and the old `{"key": true}` format.
Map<String, bool> decodeDone(String json) => doneFlags(json);

final prepRepoProvider = Provider<PrepRepository>((ref) => PrepRepository(ref.watch(dbProvider)));

/// dishId -> name, for the per-dish view.
final dishNamesProvider = StreamProvider<Map<String, String>>((ref) {
  final db = ref.watch(dbProvider);
  return db.select(db.dishes).watch().map((rows) => {for (final d in rows) d.id: d.name});
});
