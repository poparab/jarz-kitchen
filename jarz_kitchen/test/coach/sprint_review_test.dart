import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/coach/sprint_repository.dart';

import '../planner/helpers.dart';

void main() {
  late AppDatabase db;
  final s01 = defaultSprintList.single;
  final today = DateTime(2026, 12, 12);

  setUp(() async {
    db = memDb();
    await addPeople(db);
    await (db.update(db.people)..where((p) => p.id.equals('him'))).write(const PeopleCompanion(startKg: Value(148)));
    await (db.update(db.people)..where((p) => p.id.equals('her'))).write(const PeopleCompanion(startKg: Value(74)));
    await seedPool(db);
  });
  tearDown(() => db.close());

  Future<void> wi(String p, DateTime d, double kg) => db.into(db.weighIns).insert(WeighInsCompanion.insert(id: 'wi-$p-${d.toIso8601String()}', person: p, day: d, kg: kg));

  test('late data: start weight falls back to people.start_kg, change and per-week rate', () async {
    await wi('him', DateTime(2026, 12, 9), 146.0);
    await wi('him', DateTime(2026, 12, 12), 144.5);
    final r = await computeSprintReview(db, s01, now: today);
    final him = r.people['him']!;
    expect(him.startKg, 148);
    expect(him.startFromProfile, isTrue);
    expect(him.latestKg, 144.5);
    expect(him.latestDay, DateTime(2026, 12, 12));
    expect(him.changeKg, -3.5);
    expect(him.changePct, -2.4);
    expect(him.kgPerWeek, -0.28); // -3.5 kg over 88 days
    expect(him.goalKg, 135);
    expect(him.goalProgress, closeTo(3.5 / 13, 0.001));
    expect(him.needsWeighIn, isFalse);
    expect(r.dataStart, DateTime(2026, 12, 9));
    expect(r.dataStartsLate, isTrue);
    final her = r.people['her']!;
    expect(her.startKg, 74);
    expect(her.latestKg, isNull);
    expect(her.changeKg, isNull);
    expect(her.needsWeighIn, isTrue);
  });

  test('a weigh-in right at the sprint start is the start weight, not the profile', () async {
    await wi('her', DateTime(2026, 9, 16), 74.5);
    await wi('her', DateTime(2026, 12, 10), 72.0);
    final r = await computeSprintReview(db, s01, now: today);
    final her = r.people['her']!;
    expect(her.startKg, 74.5);
    expect(her.startFromProfile, isFalse);
    expect(her.changeKg, -2.5);
    expect(r.dataStartsLate, isFalse);
  });

  test('empty database: no crash, data note absent, plain text summary', () async {
    final r = await computeSprintReview(db, s01, now: today);
    expect(r.dataStart, isNull);
    expect(r.dinnersPlanned, 0);
    expect(r.toPlainText(), contains('no weigh-in'));
  });

  test('later sprint without data before it has no profile fallback', () async {
    final s02 = nextSprintDefaults(s01, [s01]);
    await addSprint(db, s02);
    final r = await computeSprintReview(db, s02, now: DateTime(2026, 12, 20));
    expect(r.people['him']!.startKg, isNull);
  });

  test('dinners, rhythm, ratings, breakfasts, training and the saved sprint note', () async {
    Future<void> plan(String id, DateTime day, String dish, String status, {String slot = 'dinner'}) =>
        db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: id, day: day, slot: slot, dishId: Value(dish), status: Value(status)));
    final fri = DateTime(2026, 12, 4);
    await plan('p1', fri, 'chk0', 'cooked');
    await plan('p2', fri.add(const Duration(days: 1)), 'red0', 'cooked');
    await plan('p3', fri.add(const Duration(days: 2)), 'fish0', 'skipped');
    await plan('p4', fri.add(const Duration(days: 3)), 'chk1', 'eaten_out');
    Future<void> rate(String id, String dish, String verdict, int? stars) => db.into(db.ratings).insert(
        RatingsCompanion.insert(id: id, dishId: dish, person: 'him', day: DateTime(2026, 12, 6), verdict: verdict, stars: Value(stars)));
    await rate('r1', 'chk0', 'keep', 5);
    await rate('r2', 'red0', 'drop', 1);
    await rate('r3', 'bfH', 'keep', null);
    await db.into(db.workoutSessions).insert(WorkoutSessionsCompanion.insert(id: 'w1', person: 'him', startedAt: DateTime(2026, 12, 7, 7), mode: 'home'));
    await db.into(db.workoutSessions).insert(WorkoutSessionsCompanion.insert(id: 'w2', person: 'him', startedAt: DateTime(2026, 12, 8, 7), mode: 'swim'));
    final r = await computeSprintReview(db, s01, now: today);
    expect(r.dinnersPlanned, 4);
    expect(r.dinnersCooked, 2);
    expect(r.dinnersSkipped, 1);
    expect(r.dinnersEatenOut, 1);
    expect(r.weeks, 1);
    expect(r.weeksOnRhythm, 0);
    expect(r.protein['chicken'], 1);
    expect(r.top.map((e) => e.dishId), ['chk0', 'red0']);
    expect(r.bottom, isEmpty);
    expect(r.dropped, ['red0']);
    expect(r.breakfasts, {'bfH': 'keep'});
    expect(r.workouts['him'], 2);
    expect(r.swims['him'], 1);

    await saveSprintReviewNote(db, r);
    await saveSprintReviewNote(db, r);
    final notes = await (db.select(db.coachNotes)..where((n) => n.kind.equals('sprint'))).get();
    expect(notes.single.body, contains('Dinners in the app: 2 cooked of 4 planned'));
    // the weekly history only lists kind 'review'
    final history = await (db.select(db.coachNotes)..where((n) => n.kind.equals('review'))).get();
    expect(history, isEmpty);
  });

  Future<void> plan(String id, DateTime day, String dish, {String status = 'cooked'}) =>
      db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: id, day: day, slot: 'dinner', dishId: Value(dish), status: Value(status)));
  Future<void> rate(String id, String person, String dish, DateTime day) =>
      db.into(db.ratings).insert(RatingsCompanion.insert(id: id, dishId: dish, person: person, day: day, verdict: 'keep'));

  test('Top dinners count cooks, not ratings: one cook rated by both is "1x" (W3-09)', () async {
    await plan('p1', DateTime(2026, 12, 4), 'chk0');
    await rate('r1', 'him', 'chk0', DateTime(2026, 12, 4));
    await rate('r2', 'her', 'chk0', DateTime(2026, 12, 4));
    var r = await computeSprintReview(db, s01, now: today);
    expect(r.top.single.count, 1);
    await plan('p2', DateTime(2026, 12, 6), 'chk0');
    await rate('r3', 'him', 'chk0', DateTime(2026, 12, 6));
    r = await computeSprintReview(db, s01, now: today);
    expect(r.top.single.count, 2);
  });

  test('partial weeks at both ends are not "weeks on rhythm" candidates (W3-28)', () async {
    // 3 chicken + 2 red + 2 fish in the full week Fri 27 Nov to Thu 3 Dec ...
    Future<void> week(String tag, DateTime fri) async {
      final dishes = ['chk0', 'chk1', 'chk2', 'red0', 'red1', 'fish0', 'fish1'];
      for (var i = 0; i < dishes.length; i++) {
        await plan('$tag$i', fri.add(Duration(days: i)), dishes[i]);
      }
    }

    await week('full', DateTime(2026, 11, 27));
    // ... and the same menu in the last, partial week (Fri 11 Dec; the sprint ends Tue 15 Dec)
    await plan('end0', DateTime(2026, 12, 11), 'chk0');
    await plan('end1', DateTime(2026, 12, 12), 'chk1');
    final r = await computeSprintReview(db, s01, now: today);
    expect(r.weeks, 2);
    expect(r.rhythmWeeks, 1);
    expect(r.weeksOnRhythm, 1);
  });
}
