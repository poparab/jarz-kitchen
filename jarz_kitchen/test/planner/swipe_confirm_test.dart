import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';

import 'helpers.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';

void main() {
  late AppDatabase db;
  final fri = DateTime(2026, 12, 4);
  DateTime day(int i) => DateTime(2026, 12, 4 + i);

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

  Future<void> entry(String id, DateTime d, String slot, String dish, {String status = 'planned'}) =>
      db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: id, day: d, slot: slot, dishId: Value(dish), status: Value(status)));

  Future<List<PlanEntry>> live() => SwipeRepository(db).weekEntries(fri);

  test('confirm keeps cooked entries, writes the week, stamps it and drops "never" dishes', () async {
    await entry('cooked-fri', day(0), 'dinner', 'fish0', status: 'cooked');
    await entry('old-sat', day(1), 'dinner', 'chk0');
    await entry('old-bf', day(2), 'breakfast', 'bfH');
    await entry('lunch', day(2), 'lunch', 'chk1');
    final dinners = {
      for (var i = 1; i < 7; i++) day(i): ['chk1', 'chk2', 'chk3', 'red0', 'redE0', 'shr0'][i - 1],
    };
    final bfs = {for (var i = 0; i < 7; i++) day(i): i.isEven ? 'bfH' : 'bfO'};
    final repo = SwipeRepository(db);
    final r = await repo.confirm(fri, dinners: dinners, breakfasts: bfs, carbDays: {day(1), day(3)}, neverIds: {'chk0'}, reminders: false);

    final es = await live();
    final d = es.where((e) => e.slot == 'dinner').toList();
    expect(d.length, 7); // 1 cooked + 6 new
    expect(d.firstWhere((e) => e.id == 'cooked-fri').status, 'cooked');
    expect(es.any((e) => e.id == 'old-sat'), isFalse);
    expect(d.where((e) => e.day == day(1)).single.dishId, 'chk1');
    expect(d.where((e) => e.carbDay).map((e) => e.day).toSet(), {day(1), day(3)});
    expect(es.where((e) => e.slot == 'breakfast').length, 7);
    expect(es.any((e) => e.id == 'lunch'), isTrue); // lunches untouched
    expect(r.dinners, 6);

    // the dropped dish
    expect((await (db.select(db.dishes)..where((t) => t.id.equals('chk0'))).getSingle()).status, 'drop');

    // confirm stamp matches the plan until it changes
    final stamp = ConfirmStamp.parse(await getSetting(db, confirmedKey(fri)));
    expect(stamp, isNotNull);
    expect(stamp!.hash, planHash(es));
    await repo.writeWeek(fri, dinners: {day(2): 'chk4'}, breakfasts: {}, carbDays: {});
    expect(planHash(await live()), isNot(stamp.hash));

    // prep sessions were built for the week
    expect(await db.select(db.prepSessions).get(), isNotEmpty);
  });

  test('a prep session with ticked tasks is left alone, an untouched one is rebuilt', () async {
    await db.into(db.prepSessions).insert(PrepSessionsCompanion.insert(
        id: 'started', day: fri, kind: 'friday', timelineJson: const Value('[{"marker":1}]'), doneJson: const Value('{"t1":true}')));
    final dinners = {for (var i = 0; i < 7; i++) day(i): ['chk1', 'chk2', 'chk3', 'red0', 'redE0', 'shr0', 'fish0'][i]};
    final r = await SwipeRepository(db).confirm(fri, dinners: dinners, breakfasts: {}, carbDays: {}, reminders: false);
    expect(r.keptSessions, ['friday']);
    expect(r.builtSessions, containsAll(['saturday', 'midweek']));
    final s = await (db.select(db.prepSessions)..where((t) => t.id.equals('started'))).getSingle();
    expect(s.timelineJson, '[{"marker":1}]');
    expect(s.doneJson, '{"t1":true}');
  });

  test('planHash ignores status and lunches', () async {
    await entry('a', day(0), 'dinner', 'chk0');
    final h1 = planHash(await live());
    await SwipeRepository(db).weekEntries(fri);
    await (db.update(db.planEntries)..where((t) => t.id.equals('a'))).write(const PlanEntriesCompanion(status: Value('cooked')));
    await entry('l', day(1), 'lunch', 'chk0');
    expect(planHash(await live()), h1);
  });
}
