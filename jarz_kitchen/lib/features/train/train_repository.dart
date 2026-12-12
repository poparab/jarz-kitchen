// Train module data access + Riverpod providers. No codegen.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart' as core_settings;
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/serial_queue.dart';
import '../coach/sprint_repository.dart' show sprintListProvider;
import '../track/track_repository.dart' show settingProvider;
import 'progression.dart';
import 'train_models.dart';

class TrainRepository {
  final AppDatabase db;
  TrainRepository(this.db);

  final _swapQueue = SerialQueue();

  /// Changes the "always" swaps map one change at a time, starting from what is stored now (not from a
  /// map a widget captured earlier), so two quick edits both persist.
  Future<Map<String, String>> updateSwaps(Map<String, String> Function(Map<String, String> current) change) =>
      _swapQueue.run(() async {
        final next = change({...decodeSwaps(await getSetting(kSettingSwaps))});
        await setSetting(kSettingSwaps, encodeSwaps(next));
        return next;
      });

  // ---- settings -------------------------------------------------------------------------------
  Future<String?> getSetting(String key) async =>
      (await (db.select(db.settings)..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  /// Goes through the shared helper so household keys (train.schedule) sync to the other device.
  Future<void> setSetting(String key, String value) => core_settings.setSetting(db, key, value);

  Stream<String?> watchSetting(String key) =>
      (db.select(db.settings)..where((t) => t.key.equals(key))).watchSingleOrNull().map((r) => r?.value);

  // ---- catalogue ------------------------------------------------------------------------------
  Stream<List<Exercise>> watchExercises() =>
      (db.select(db.exercises)..where((t) => t.deleted.equals(false))..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Stream<List<Program>> watchPrograms() =>
      (db.select(db.programs)..where((t) => t.deleted.equals(false))..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  /// Make [programId] the single active program of [person].
  Future<void> setActiveProgram(String person, String programId) async {
    final now = DateTime.now();
    await db.transaction(() async {
      await (db.update(db.programs)..where((t) => t.person.equals(person) & t.id.equals(programId).not()))
          .write(ProgramsCompanion(active: const Value(false), updatedAt: Value(now)));
      await (db.update(db.programs)..where((t) => t.id.equals(programId)))
          .write(ProgramsCompanion(active: const Value(true), updatedAt: Value(now)));
    });
  }

  // ---- sessions -------------------------------------------------------------------------------
  Stream<List<WorkoutSession>> watchSessions(String person) => (db.select(db.workoutSessions)
        ..where((t) => t.deleted.equals(false) & t.person.equals(person))
        ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
      .watch();

  Stream<List<WorkoutSet>> watchAllSets() =>
      (db.select(db.workoutSets)..where((t) => t.deleted.equals(false))).watch();

  Future<WorkoutSession?> getSession(String id) =>
      (db.select(db.workoutSessions)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<WorkoutSet>> setsOfSession(String sessionId) => (db.select(db.workoutSets)
        ..where((t) => t.deleted.equals(false) & t.sessionId.equals(sessionId))
        ..orderBy([(t) => OrderingTerm.asc(t.setIndex)]))
      .get();

  Future<String> createSession({required String person, required String mode, String? programId, int? dayIndex}) async {
    final id = newId();
    await db.into(db.workoutSessions).insert(WorkoutSessionsCompanion.insert(
          id: id,
          person: person,
          startedAt: DateTime.now(),
          mode: mode,
          programId: Value(programId),
          dayIndex: Value(dayIndex),
          updatedAt: Value(DateTime.now()),
        ));
    return id;
  }

  Future<void> finishSession(String id, {int? rpe, String? note}) =>
      (db.update(db.workoutSessions)..where((t) => t.id.equals(id))).write(WorkoutSessionsCompanion(
        endedAt: Value(DateTime.now()),
        rpe: Value(rpe),
        note: Value(note == null || note.trim().isEmpty ? null : note.trim()),
        updatedAt: Value(DateTime.now()),
      ));

  Future<void> deleteSession(String id) async {
    final now = DateTime.now();
    await (db.update(db.workoutSessions)..where((t) => t.id.equals(id)))
        .write(WorkoutSessionsCompanion(deleted: const Value(true), updatedAt: Value(now)));
    await (db.update(db.workoutSets)..where((t) => t.sessionId.equals(id)))
        .write(WorkoutSetsCompanion(deleted: const Value(true), updatedAt: Value(now)));
  }

  Future<String> addSet({
    required String sessionId,
    required String exerciseId,
    required int setIndex,
    int? reps,
    double? weightKg,
    int? rir,
    int? seconds,
    double? meters,
    bool completed = true,
  }) async {
    final id = newId();
    await db.into(db.workoutSets).insert(WorkoutSetsCompanion.insert(
          id: id,
          sessionId: sessionId,
          exerciseId: exerciseId,
          setIndex: setIndex,
          reps: Value(reps),
          weightKg: Value(weightKg),
          rir: Value(rir),
          seconds: Value(seconds),
          meters: Value(meters),
          completed: Value(completed),
          updatedAt: Value(DateTime.now()),
        ));
    return id;
  }

  Future<void> deleteSet(String id) => (db.update(db.workoutSets)..where((t) => t.id.equals(id)))
      .write(WorkoutSetsCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())));

  /// Earlier sessions of [exerciseId] by [person], newest first (finished sessions only).
  Future<List<List<SetResult>>> historyFor(String person, String exerciseId, {int limit = 4, String? excludeSessionId}) async {
    final q = db.select(db.workoutSets).join([
      innerJoin(db.workoutSessions, db.workoutSessions.id.equalsExp(db.workoutSets.sessionId)),
    ])
      ..where(db.workoutSets.exerciseId.equals(exerciseId) &
          db.workoutSets.deleted.equals(false) &
          db.workoutSessions.deleted.equals(false) &
          db.workoutSessions.person.equals(person) &
          db.workoutSessions.endedAt.isNotNull())
      ..orderBy([OrderingTerm.desc(db.workoutSessions.startedAt), OrderingTerm.asc(db.workoutSets.setIndex)]);
    final rows = await q.get();
    final bySession = <String, List<SetResult>>{};
    for (final r in rows) {
      final s = r.readTable(db.workoutSets);
      if (s.sessionId == excludeSessionId) continue;
      bySession.putIfAbsent(s.sessionId, () => []).add(SetResult(reps: s.reps, weightKg: s.weightKg, rir: s.rir, completed: s.completed));
    }
    return bySession.values.take(limit).toList();
  }

  /// Swim history for an exercise: planned vs done distance (or seconds) per finished session,
  /// newest first. Skipped sets are stored with completed=false and their target, so planned = all sets.
  Future<List<SwimResult>> swimHistory(String person, String exerciseId, {bool seconds = false, int limit = 6}) async {
    final q = db.select(db.workoutSets).join([
      innerJoin(db.workoutSessions, db.workoutSessions.id.equalsExp(db.workoutSets.sessionId)),
    ])
      ..where(db.workoutSets.exerciseId.equals(exerciseId) &
          db.workoutSets.deleted.equals(false) &
          db.workoutSessions.deleted.equals(false) &
          db.workoutSessions.person.equals(person) &
          db.workoutSessions.endedAt.isNotNull())
      ..orderBy([OrderingTerm.desc(db.workoutSessions.startedAt)]);
    final rows = await q.get();
    final per = <String, List<WorkoutSet>>{};
    for (final r in rows) {
      final s = r.readTable(db.workoutSets);
      per.putIfAbsent(s.sessionId, () => []).add(s);
    }
    return per.values.take(limit).map((sets) {
      double v(WorkoutSet s) => seconds ? (s.seconds ?? 0).toDouble() : (s.meters ?? 0);
      final done = sets.where((s) => s.completed).fold<double>(0, (a, s) => a + v(s));
      final all = sets.fold<double>(0, (a, s) => a + v(s));
      return SwimResult(plannedMeters: all, doneMeters: done, allCompleted: sets.every((s) => s.completed));
    }).toList();
  }

  /// Date of the person's first finished session (for week counting).
  Future<DateTime?> firstSessionDate(String person) async {
    final r = await (db.select(db.workoutSessions)
          ..where((t) => t.person.equals(person) & t.deleted.equals(false) & t.endedAt.isNotNull())
          ..orderBy([(t) => OrderingTerm.asc(t.startedAt)])
          ..limit(1))
        .getSingleOrNull();
    return r?.startedAt;
  }
}

// ---- providers --------------------------------------------------------------------------------
final trainRepositoryProvider = Provider<TrainRepository>((ref) => TrainRepository(ref.watch(dbProvider)));

final devicePersonProvider = StreamProvider<String>(
    (ref) => ref.watch(trainRepositoryProvider).watchSetting(kSettingDevicePerson).map((v) => v == her ? her : him));

final equipmentProvider = StreamProvider<EquipmentProfile>(
    (ref) => ref.watch(trainRepositoryProvider).watchSetting(kSettingEquipment).map(EquipmentProfile.fromJsonString));

final scheduleProvider = StreamProvider<TrainSchedule>(
    (ref) => ref.watch(trainRepositoryProvider).watchSetting(kSettingSchedule).map(TrainSchedule.fromJsonString));

/// Day 1 of the programme: a start date set by hand (Settings `train.programStart`), else the start of
/// the first sprint (shared by both phones, so Sprint 02 never resets the training week), else
/// 2026-09-15.
final programStartProvider = Provider<AsyncValue<DateTime>>((ref) {
  final raw = ref.watch(settingProvider(kSettingProgramStart));
  final sprints = ref.watch(sprintListProvider);
  return raw.whenData((v) {
    final d = v == null ? null : DateTime.tryParse(v.trim());
    if (d != null) return DateTime(d.year, d.month, d.day);
    return sprints.isEmpty ? kDefaultProgramStart : sprints.first.start;
  });
});

/// The phase the user dismissed the "month 2" prompt for (null = not dismissed).
final phaseAckProvider =
    StreamProvider<String?>((ref) => ref.watch(trainRepositoryProvider).watchSetting(kSettingPhaseAck));

final swapsProvider =
    StreamProvider<Map<String, String>>((ref) => ref.watch(trainRepositoryProvider).watchSetting(kSettingSwaps).map(decodeSwaps));

final safetyAckProvider =
    StreamProvider<bool>((ref) => ref.watch(trainRepositoryProvider).watchSetting(kSettingSafetyAck).map((v) => v == 'true'));

final exercisesProvider = StreamProvider<List<Exercise>>((ref) => ref.watch(trainRepositoryProvider).watchExercises());
final programsProvider = StreamProvider<List<Program>>((ref) => ref.watch(trainRepositoryProvider).watchPrograms());

final sessionsProvider = StreamProvider.family<List<WorkoutSession>, String>(
    (ref, person) => ref.watch(trainRepositoryProvider).watchSessions(person));

final allSetsProvider = StreamProvider<List<WorkoutSet>>((ref) => ref.watch(trainRepositoryProvider).watchAllSets());

/// Selected training mode on the Train screen (home | gym | swim). null = follow the schedule/active program.
class TrainModeNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? m) => state = m;
}

final trainModeProvider = NotifierProvider<TrainModeNotifier, String?>(TrainModeNotifier.new);

List<ProgramDay> daysOf(Program p) => decodeList(p.daysJson, ProgramDay.fromJson);

/// The program to show for [person] in [mode]: the active one if its mode matches, else the first
/// program of that person and mode.
Program? programFor(List<Program> all, String person, String mode) {
  final mine = all.where((p) => p.person == person && p.mode == mode).toList();
  if (mine.isEmpty) return null;
  return mine.firstWhere((p) => p.active, orElse: () => mine.first);
}

/// Mode to open by default: today's scheduled mode, else (from month 2 on) swim or gym when the
/// person has such a program, else the active program's mode, else home.
String defaultMode(List<Program> all, String person, TrainSchedule schedule, DateTime now, {TrainPhase? phase}) {
  final planned = schedule.modeFor(now.weekday);
  // From month 2 a schedule with no swim or gym day is the untouched month-1 default: do not let it
  // keep the Train tab on "Home".
  final staleHome = phase == TrainPhase.gymSwim && schedule.swimDays.isEmpty && schedule.gymDays.isEmpty;
  if (!staleHome && planned != null && programFor(all, person, planned) != null) return planned;
  if (phase == TrainPhase.gymSwim) {
    for (final m in const ['swim', 'gym']) {
      if (programFor(all, person, m) != null) return m;
    }
  }
  final active = all.where((p) => p.person == person && p.active).toList();
  if (active.isNotEmpty) return active.first.mode;
  return 'home';
}

/// Which program/day the next "new" workout screen should open (set by TrainScreen before navigating).
class PendingStart {
  final String mode;
  final String? programId;
  final int? dayIndex;
  const PendingStart(this.mode, this.programId, this.dayIndex);
}

class PendingStartNotifier extends Notifier<PendingStart?> {
  @override
  PendingStart? build() => null;
  void set(PendingStart? v) => state = v;
}

final pendingStartProvider = NotifierProvider<PendingStartNotifier, PendingStart?>(PendingStartNotifier.new);
