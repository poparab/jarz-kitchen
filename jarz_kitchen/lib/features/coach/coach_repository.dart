import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../core/sync/backend.dart';
import '../planner/plan_repository.dart';
import 'weekly_review.dart';

class CoachRepository {
  CoachRepository(this.db, {this.callFunction});
  final AppDatabase db;
  final Future<Map<String, dynamic>> Function(String name, Map<String, dynamic> body)? callFunction;

  Future<WeeklyReview> compute(DateTime weekStart) async {
    final end = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
    final since = weekStart.subtract(const Duration(days: 120)); // enough history for the weight baseline
    final weighIns = await (db.select(db.weighIns)..where((w) => w.deleted.equals(false) & w.day.isBiggerOrEqualValue(since) & w.day.isSmallerThanValue(end))).get();
    final plan = await (db.select(db.planEntries)..where((p) => p.deleted.equals(false) & p.day.isBiggerOrEqualValue(weekStart) & p.day.isSmallerThanValue(end))).get();
    final ratings = await (db.select(db.ratings)..where((r) => r.deleted.equals(false) & r.day.isBiggerOrEqualValue(weekStart) & r.day.isSmallerThanValue(end))).get();
    final dishes = await (db.select(db.dishes)..where((d) => d.deleted.equals(false))).get();
    final workouts = await (db.select(db.workoutSessions)..where((w) => w.deleted.equals(false) & w.startedAt.isBiggerOrEqualValue(weekStart) & w.startedAt.isSmallerThanValue(end))).get();
    final metrics = await (db.select(db.dailyMetrics)..where((m) => m.deleted.equals(false) & m.day.isBiggerOrEqualValue(weekStart) & m.day.isSmallerThanValue(end))).get();
    return buildWeeklyReview(weekStart: weekStart, weighIns: weighIns, plan: plan, ratings: ratings, dishes: dishes, workouts: workouts, metrics: metrics);
  }

  static String _stamp(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// Stores (or refreshes) the local review note for the week.
  Future<void> saveLocal(WeeklyReview r) => db.into(db.coachNotes).insertOnConflictUpdate(CoachNotesCompanion.insert(
        id: 'coach-review-${_stamp(r.weekStart)}',
        weekStart: r.weekStart,
        kind: 'review',
        title: r.title,
        body: r.body,
        payloadJson: Value(jsonEncode({'source': 'local', ...r.toSummaryJson()})),
        updatedAt: Value(DateTime.now()),
      ));

  /// Sends the compact summary to the `weekly-review` function and stores the reply as a note.
  Future<void> askCoach(WeeklyReview r) async {
    if (callFunction == null) throw StateError('Connect backend in Settings');
    final res = await callFunction!('weekly-review', r.toSummaryJson());
    await db.into(db.coachNotes).insert(CoachNotesCompanion.insert(
      id: newId(),
      weekStart: r.weekStart,
      kind: 'review',
      title: (res['title'] ?? 'Coach review').toString(),
      body: (res['body'] ?? '').toString(),
      payloadJson: Value(jsonEncode({'source': 'ai', 'swaps': res['swaps'] ?? const [], 'focus': res['focus']})),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Stream<List<CoachNote>> watchHistory() => (db.select(db.coachNotes)
        ..where((n) => n.deleted.equals(false) & n.kind.equals('review'))
        ..orderBy([(n) => OrderingTerm.desc(n.weekStart), (n) => OrderingTerm.desc(n.updatedAt)])
        ..limit(30))
      .watch();
}

final coachRepositoryProvider = Provider<CoachRepository>((ref) {
  final ready = ref.watch(backendStatusProvider) == BackendStatus.ready;
  return CoachRepository(ref.watch(dbProvider), callFunction: ready ? (n, b) => invokeFunction(ref, n, b) : null);
});

final weeklyReviewProvider = FutureProvider.family<WeeklyReview, DateTime>((ref, week) => ref.watch(coachRepositoryProvider).compute(week));
final coachHistoryProvider = StreamProvider<List<CoachNote>>((ref) => ref.watch(coachRepositoryProvider).watchHistory());

/// Swap suggestions already applied to the plan week starting at the given Friday (note ids).
final appliedSwapsProvider = StreamProvider.family<Set<String>, DateTime>((ref, week) => ref.watch(planRepositoryProvider).watchAppliedSwaps(week));
