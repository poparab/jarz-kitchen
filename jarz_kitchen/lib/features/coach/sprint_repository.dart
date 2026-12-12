import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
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
Future<void> saveSprintReviewNote(AppDatabase db, SprintReview r, {String? body}) =>
    db.into(db.coachNotes).insertOnConflictUpdate(CoachNotesCompanion.insert(
          id: 'coach-sprint-${r.sprint.id}',
          weekStart: r.sprint.start,
          kind: 'sprint',
          title: '${r.sprint.name} review',
          body: body ?? r.toPlainText(),
          payloadJson: Value(jsonEncode({'source': 'local', 'sprintId': r.sprint.id})),
          updatedAt: Value(DateTime.now()),
        ));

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
