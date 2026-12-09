import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../freezer/freezer_logic.dart';
import '../freezer/freezer_repository.dart';
import 'prep_reminders.dart';
import 'scheduler.dart';
import 'session_builder.dart';

/// Default session start (local): Friday 17:00, Saturday 10:00.
DateTime defaultStart(DateTime day, String kind) =>
    DateTime(day.year, day.month, day.day, kind == 'friday' ? 17 : 10);

/// The session window used for the overrun warning (Friday 17:00-20:30; Saturday <= 1 h
/// of prep plus the chef's-night cook).
int windowMinutes(String kind) => kind == 'friday' ? 210 : 60;

class BuiltSession {
  final PrepSession row;
  final ScheduleResult result;
  const BuiltSession(this.row, this.result);
}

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
      ));
    }
    return out;
  }

  Stream<PrepSession?> watchSession(DateTime day, String kind) =>
      (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.kind.equals(kind) & s.day.equals(dateOnly(day))))
          .watchSingleOrNull();

  Future<PrepSession?> sessionFor(DateTime day, String kind) =>
      (db.select(db.prepSessions)..where((s) => s.deleted.equals(false) & s.kind.equals(kind) & s.day.equals(dateOnly(day))))
          .getSingleOrNull();

  /// Runs the scheduler for the week's planned dishes, saves the session and sets reminders.
  Future<BuiltSession> buildAndSave({
    required DateTime weekStart,
    required String kind,
    DateTime? startAt,
    int burners = 4,
    bool reminders = true,
  }) async {
    final day = kind == 'friday' ? dateOnly(weekStart) : dateOnly(weekStart).add(const Duration(days: 1));
    final planned = await plannedForWeek(weekStart);
    final tasks = buildSessionTasks(kind: kind, sessionDay: day, planned: planned);
    final result = scheduleSession(tasks, config: SchedulerConfig(burners: burners));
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
            startAt: Value(start),
          ));
    } else {
      await (db.update(db.prepSessions)..where((s) => s.id.equals(id))).write(PrepSessionsCompanion(
        timelineJson: Value(json),
        doneJson: const Value('{}'),
        startAt: Value(start),
        updatedAt: Value(DateTime.now()),
      ));
    }
    if (reminders) {
      await schedulePrepReminders(startAt: start, kind: kind, planned: planned);
    }
    final row = (await sessionFor(day, kind))!;
    return BuiltSession(row, result);
  }

  Future<void> setStart(String sessionId, DateTime startAt) =>
      (db.update(db.prepSessions)..where((s) => s.id.equals(sessionId)))
          .write(PrepSessionsCompanion(startAt: Value(startAt), updatedAt: Value(DateTime.now())));

  /// Sets one task's done flag; "Pack & label" tasks also create/remove the freezer bag.
  Future<void> setDone(PrepSession session, String key, bool done) async {
    final fresh = await (db.select(db.prepSessions)..where((s) => s.id.equals(session.id))).getSingleOrNull();
    final map = decodeDone((fresh ?? session).doneJson);
    if (done) {
      map[key] = true;
    } else {
      map.remove(key);
    }
    await (db.update(db.prepSessions)..where((s) => s.id.equals(session.id)))
        .write(PrepSessionsCompanion(doneJson: Value(jsonEncode(map)), updatedAt: Value(DateTime.now())));
    final pack = parsePackKey(key);
    if (pack != null) {
      if (done) {
        await createBagForPack(pack.dishId, pack.cookDay, packedOn: session.day);
      } else {
        await removeBagForPack(pack.dishId, pack.cookDay);
      }
    }
  }

  /// Creates (once) the bag for a packed dinner: Mon-Thu -> freezer, Sat/Sun -> fridge.
  Future<String?> createBagForPack(String dishId, DateTime cookDay, {required DateTime packedOn}) async {
    final repo = FreezerRepository(db);
    final existing = await repo.findFor(dishId, cookDay);
    if (existing != null) return existing.id;
    final dish = await (db.select(db.dishes)..where((d) => d.id.equals(dishId))).getSingleOrNull();
    if (dish == null) return null;
    final nb = buildBag(
      dishId: dish.id,
      dishName: dish.name,
      proteinType: dish.proteinType,
      splitNote: dish.splitNote,
      freezer: FreezerInfo.parse(dish.freezerJson),
      cookDay: cookDay,
      packedOn: packedOn,
    );
    final id = await repo.insertNew(nb);
    await scheduleThawReminders(db);
    return id;
  }

  Future<void> removeBagForPack(String dishId, DateTime cookDay) async {
    final repo = FreezerRepository(db);
    final b = await repo.findFor(dishId, cookDay);
    if (b != null && b.status != 'used' && b.status != 'discarded') {
      await repo.softDelete(b.id);
      await scheduleThawReminders(db);
    }
  }
}

Map<String, bool> decodeDone(String json) {
  try {
    final raw = jsonDecode(json);
    if (raw is Map) return {for (final e in raw.entries) e.key.toString(): e.value == true};
  } catch (_) {}
  return {};
}

final prepRepoProvider = Provider<PrepRepository>((ref) => PrepRepository(ref.watch(dbProvider)));

/// dishId -> name, for the per-dish view.
final dishNamesProvider = StreamProvider<Map<String, String>>((ref) {
  final db = ref.watch(dbProvider);
  return db.select(db.dishes).watch().map((rows) => {for (final d in rows) d.id: d.name});
});
