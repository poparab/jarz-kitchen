import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/household_rules.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  final fri = DateTime(2026, 12, 4);
  setUp(() async {
    db = memDb();
    planClock = () => DateTime(2026, 12, 4); // the week under test has not started yet
    await addPeople(db);
    await seedPool(db);
  });
  tearDown(() {
    planClock = today;
    return db.close();
  });

  Future<Map<String, Dish>> dishMap() async => {for (final d in await db.select(db.dishes).get()) d.id: d};

  test('drafts 7 dinners that satisfy the rhythm and day rules', () async {
    final draft = await draftWeek(db, fri, seed: 3);
    final dinners = draft.where((c) => c.slot.value == 'dinner').toList();
    expect(dinners.length, 7);
    expect({for (final d in dinners) d.day.value}.length, 7);
    final dm = await dishMap();
    final types = dinners.map((c) => dm[c.dishId.value]!.proteinType).toList();
    expect(types.where((t) => t == 'chicken').length, 3);
    expect(types.where((t) => t == 'beef' || t == 'lamb').length, 2);
    expect(types.where((t) => t == 'fish').length, 1);
    expect(types.where((t) => t == 'shrimp').length, 1);
    // no repeats, no week warnings except possibly info
    expect(dinners.map((c) => c.dishId.value).toSet().length, 7);
    // weeknights easy, Friday cooks itself
    for (final c in dinners) {
      final d = dm[c.dishId.value]!;
      final wd = c.day.value.weekday;
      if (wd != DateTime.friday && wd != DateTime.saturday) expect(d.difficulty, 'easy');
      if (wd == DateTime.friday) expect(cooksItself(d), isTrue);
    }
  });

  test('deterministic for a seed, different across seeds', () async {
    List<String> run(List<PlanEntriesCompanion> l) => [for (final c in l) '${c.day.value}${c.slot.value}${c.dishId.value}'];
    final a = run(await draftWeek(db, fri, seed: 7));
    final b = run(await draftWeek(db, fri, seed: 7));
    expect(a, b);
    final others = [for (var s = 8; s < 14; s++) run(await draftWeek(db, fri, seed: s))];
    expect(others.any((o) => o.join() != a.join()), isTrue);
  });

  test('breakfasts: office on Sun-Thu, home on Fri/Sat', () async {
    final draft = await draftWeek(db, fri, seed: 1);
    final bf = draft.where((c) => c.slot.value == 'breakfast').toList();
    expect(bf.length, 7);
    for (final c in bf) {
      final wd = c.day.value.weekday;
      expect(c.dishId.value, (wd == DateTime.friday || wd == DateTime.saturday) ? 'bfH' : 'bfO');
    }
  });

  test('excluded, dropped and recent dishes are not chosen; want_to_try at most once', () async {
    await addIng(db, 'ing-okra', 'Okra', flags: ['her_excluded']);
    await addDish(db, 'chkBad', protein: 'chicken', ingredients: [
      {'ingredientId': 'ing-okra', 'name': 'okra'}
    ]);
    await addDish(db, 'chkDrop', protein: 'chicken', status: 'drop');
    for (var i = 0; i < 3; i++) {
      await addDish(db, 'wt$i', protein: 'chicken', status: 'want_to_try');
    }
    // chk0 was cooked last week
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), 
        day: fri.subtract(const Duration(days: 5)), slot: 'dinner', dishId: const Value('chk0'), status: const Value('cooked')));
    for (var s = 0; s < 8; s++) {
      final ids = (await draftWeek(db, fri, seed: s)).where((c) => c.slot.value == 'dinner').map((c) => c.dishId.value!).toList();
      expect(ids, isNot(contains('chkBad')));
      expect(ids, isNot(contains('chkDrop')));
      expect(ids, isNot(contains('chk0')));
      expect(ids.where((i) => i.startsWith('wt')).length, lessThanOrEqualTo(1));
    }
  });

  test('ratings weight picks: a 5-star dish beats 1-star ones', () async {
    // only 2 fish dishes; give fish0 5 stars and fish1 1 star
    await db.into(db.ratings).insert(RatingsCompanion.insert(id: newId(), dishId: 'fish0', person: 'him', day: fri, verdict: 'keep', stars: const Value(5)));
    await db.into(db.ratings).insert(RatingsCompanion.insert(id: newId(), dishId: 'fish1', person: 'him', day: fri, verdict: 'drop', stars: const Value(1)));
    for (var s = 0; s < 6; s++) {
      final ids = (await draftWeek(db, fri, seed: s)).map((c) => c.dishId.value);
      expect(ids, contains('fish0'));
      expect(ids, isNot(contains('fish1')));
    }
  });

  test('locked entries are kept and counted', () async {
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
        id: 'lock1', day: fri.add(const Duration(days: 2)), slot: 'dinner', dishId: const Value('chk0')));
    final draft = await draftWeek(db, fri, lockedIds: {'lock1'}, seed: 2);
    final dinners = draft.where((c) => c.slot.value == 'dinner').toList();
    expect(dinners.length, 6);
    expect(dinners.any((c) => c.day.value == fri.add(const Duration(days: 2))), isFalse);
    expect(dinners.any((c) => c.dishId.value == 'chk0'), isFalse);
    final dm = await dishMap();
    expect(dinners.where((c) => dm[c.dishId.value]!.proteinType == 'chicken').length, 2);
  });

  test('carb days follow swim days from settings (2-3, on/after swim day)', () async {
    await db.into(db.settings).insert(SettingsCompanion.insert(
        key: trainScheduleKey, value: jsonEncode({'swimDays': [1, 3, 6], 'gymDays': [], 'homeDays': []})));
    final draft = await draftWeek(db, fri, seed: 5);
    final carb = draft.where((c) => c.slot.value == 'dinner' && c.carbDay.value).map((c) => c.day.value).toList();
    expect(carb.length, inInclusiveRange(2, 3));
    for (final d in carb) {
      final prev = d.weekday == 1 ? 7 : d.weekday - 1;
      expect([1, 3, 6].contains(d.weekday) || [1, 3, 6].contains(prev), isTrue);
    }
  });

  test('no schedule -> 2-3 spread carb days', () async {
    final draft = await draftWeek(db, fri, seed: 5);
    final n = draft.where((c) => c.slot.value == 'dinner' && c.carbDay.value).length;
    expect(n, inInclusiveRange(2, 3));
  });

  test('applyDraft replaces open slots and keeps locked', () async {
    final repo = PlanRepository(db);
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
        id: 'lock1', day: fri.add(const Duration(days: 2)), slot: 'dinner', dishId: const Value('chk0')));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), day: fri, slot: 'dinner', dishId: const Value('chk1')));
    final draft = await draftWeek(db, fri, lockedIds: {'lock1'}, seed: 2);
    await repo.applyDraft(draft, lockedIds: {'lock1'});
    final live = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get();
    expect(live.length, 7);
    expect(live.any((e) => e.id == 'lock1'), isTrue);
    expect(live.any((e) => e.dishId == 'chk1' && e.day == fri), isFalse);
  });

  group('coach plan_draft', () {
    test('replaces planned slots, keeps cooked ones, marks accepted', () async {
      final repo = PlanRepository(db);
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), day: fri, slot: 'dinner', dishId: const Value('chk0')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), 
          day: fri.add(const Duration(days: 1)), slot: 'dinner', dishId: const Value('red0'), status: const Value('cooked')));
      await db.into(db.coachNotes).insert(CoachNotesCompanion.insert(
          id: 'n1',
          weekStart: fri,
          kind: 'plan_draft',
          title: 't',
          body: 'b',
          payloadJson: Value(jsonEncode({
            'entries': [
              {'day': '2026-12-04', 'slot': 'dinner', 'dishId': 'fish0'},
              {'day': '2026-12-05', 'slot': 'dinner', 'dishId': 'fish1'},
              {'day': '2026-12-06', 'slot': 'breakfast', 'dishId': 'bfO'},
            ]
          }))));
      final note = await (db.select(db.coachNotes)..where((t) => t.id.equals('n1'))).getSingle();
      final n = await repo.applyCoachDraft(note);
      expect(n, 2);
      final live = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false))).get();
      expect(live.where((e) => e.day == fri).single.dishId, 'fish0');
      expect(live.where((e) => e.day == fri.add(const Duration(days: 1))).single.dishId, 'red0');
      expect(live.where((e) => e.slot == 'breakfast').single.dishId, 'bfO');
      final after = await (db.select(db.coachNotes)..where((t) => t.id.equals('n1'))).getSingle();
      expect(after.accepted, isTrue);
    });
  });

  test('draft passes checkWeek with no warnings beyond info', () async {
    final draft = await draftWeek(db, fri, seed: 4);
    final repo = PlanRepository(db);
    await repo.applyDraft(draft);
    final entries = await db.select(db.planEntries).get();
    final issues = checkWeek(entries, (await dishMap()).values.toList());
    expect(issues.where((i) => i.severity != Severity.info), isEmpty, reason: '$issues');
  });
}
