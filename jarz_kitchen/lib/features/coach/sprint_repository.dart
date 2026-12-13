import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/clock.dart' show todayProvider;
import '../../core/providers.dart';
import '../../core/serial_queue.dart';
import '../library/library_repository.dart' show peopleProvider;
import '../track/track_repository.dart' show weighInsProvider;
import 'sprint.dart';
import 'sprint_review.dart';

/// The household's sprints (shared setting `sprint.list`; Sprint 01 until something is saved).
final sprintListProvider = Provider<List<Sprint>>((ref) => parseSprintList(ref.watch(settingProvider(sprintListKey)).value));

Future<List<Sprint>> loadSprints(AppDatabase db) async => parseSprintList(await getSetting(db, sprintListKey));

Future<void> saveSprints(AppDatabase db, List<Sprint> list) {
  final sorted = [...list]..sort((a, b) => a.start.compareTo(b.start));
  return setSetting(db, sprintListKey, encodeSprintList(sorted));
}

final _sprintQueue = SerialQueue();

/// Adds [s] (or replaces the sprint with the same id). Runs one at a time, so two quick adds both land.
Future<void> addSprint(AppDatabase db, Sprint s) => _sprintQueue.run(() async {
      final list = await loadSprints(db);
      await saveSprints(db, [for (final x in list) if (x.id != s.id) x, s]);
    });

/// Starts the next sprint by itself once the last one has ended (Sprint 02 on 16 Dec 2026): start = the day
/// after the previous end, goals = latest weigh-in minus 13 kg (him) / 3 kg (her), falling back to the start
/// weight, all editable later in Coach > Sprints. Does nothing while a sprint is running or planned.
/// Returns the sprint it added, or null.
Future<Sprint?> autoStartNextSprint(AppDatabase db, DateTime now) => _sprintQueue.run(() async {
      final all = await loadSprints(db);
      if (all.isEmpty || !needsNextSprint(now, all)) return null;
      final prev = all.reduce((a, b) => b.end.isAfter(a.end) ? b : a);
      Future<double?> latest(String p) async => (await (db.select(db.weighIns)
                ..where((t) => t.person.equals(p) & t.deleted.equals(false))
                ..orderBy([(t) => OrderingTerm.desc(t.day)])
                ..limit(1))
              .get())
          .firstOrNull
          ?.kg;
      final ppl = await (db.select(db.people)..where((t) => t.deleted.equals(false))).get();
      double? startOf(String id) => ppl.where((p) => p.id == id).firstOrNull?.startKg;
      final next = nextSprintDefaults(prev, all,
          latestHimKg: await latest(him), latestHerKg: await latest(her), startHimKg: startOf(him), startHerKg: startOf(her));
      var id = next.id;
      while (all.any((s) => s.id == id)) {
        id = '${id}x';
      }
      final s = Sprint(id: id, name: next.name, start: next.start, end: next.end, goalHimKg: next.goalHimKg, goalHerKg: next.goalHerKg);
      await saveSprints(db, [...all, s]);
      return s;
    });

/// Today watches this so the next sprint is running without anyone finding "Start next sprint".
final sprintAutoStartProvider = FutureProvider<void>((ref) async {
  final db = ref.watch(dbProvider);
  final now = ref.watch(todayProvider);
  await autoStartNextSprint(db, now);
});

Future<SprintReview> computeSprintReview(AppDatabase db, Sprint sprint, {DateTime? now}) async {
  final all = await loadSprints(db);
  return buildSprintReview(
    sprint: sprint,
    allSprints: all,
    today: now ?? DateTime.now(),
    weighIns: await (db.select(db.weighIns)..where((t) => t.deleted.equals(false))).get(),
    people: await (db.select(db.people)..where((t) => t.deleted.equals(false))).get(),
    plan: await (db.select(db.planEntries)..where((t) => t.deleted.equals(false))).get(),
    ratings: await (db.select(db.ratings)..where((t) => t.deleted.equals(false))).get(),
    dishes: await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get(),
    workouts: await (db.select(db.workoutSessions)..where((t) => t.deleted.equals(false))).get(),
    metrics: const [],
  );
}

/// Stores the review as a `coach_notes` row of kind `sprint` (never shown in the weekly history).
Future<void> saveSprintReviewNote(AppDatabase db, SprintReview r, {String? body}) async {
  final names = {for (final p in await (db.select(db.people)..where((t) => t.deleted.equals(false))).get()) p.id: p.name};
  await db.into(db.coachNotes).insertOnConflictUpdate(CoachNotesCompanion.insert(
          id: 'coach-sprint-${r.sprint.id}',
          weekStart: r.sprint.start,
          kind: 'sprint',
          title: '${r.sprint.name} review',
          body: body ?? r.toPlainText(names: names),
          payloadJson: Value(jsonEncode({'source': 'local', 'sprintId': r.sprint.id})),
          updatedAt: Value(DateTime.now()),
        ));
}

/// Review of one sprint; recomputed when a weigh-in changes.
final sprintReviewProvider = FutureProvider.family<SprintReview, String>((ref, id) async {
  ref.watch(weighInsProvider('him'));
  ref.watch(weighInsProvider('her'));
  ref.watch(peopleProvider);
  final sprint = ref.watch(sprintListProvider).where((s) => s.id == id).firstOrNull;
  if (sprint == null) throw StateError('Sprint not found');
  return computeSprintReview(ref.watch(dbProvider), sprint);
});

/// Saved sprint review notes by sprint id (to show "saved" state).
final sprintNotesProvider = StreamProvider<List<CoachNote>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.coachNotes)..where((n) => n.deleted.equals(false) & n.kind.equals('sprint'))).watch();
});
