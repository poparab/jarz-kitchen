import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';

import '../planner/helpers.dart';

void main() {
  late AppDatabase db;
  late PlanRepository repo;
  final fri = DateTime(2026, 12, 11);
  setUp(() async {
    db = memDb();
    await addPeople(db);
    await seedPool(db);
    repo = PlanRepository(db);
    Future<void> e(String id, int off, String dish, String status) => db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
        id: id, day: fri.add(Duration(days: off)), slot: 'dinner', dishId: Value(dish), status: Value(status), carbDay: Value(off == 1)));
    await e('a', 0, 'chk0', 'planned');
    await e('b', 1, 'chk0', 'planned');
    await e('c', 2, 'chk0', 'cooked');
    await e('d', 3, 'red0', 'planned');
    // next week's entry must stay
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'z', day: fri.add(const Duration(days: 8)), slot: 'dinner', dishId: const Value('chk0')));
  });
  tearDown(() => db.close());

  Future<List<PlanEntry>> live() => (db.select(db.planEntries)..where((t) => t.deleted.equals(false))).get();

  test('replaces planned entries only, keeps cooked and other weeks, marks accepted, keeps carb flag', () async {
    final n = await repo.applyCoachSwaps(fri, [(dropDishId: 'chk0', replacementId: 'chk1')]);
    expect(n, 2);
    final rows = await live();
    expect(rows.where((r) => r.dishId == 'chk1').length, 2);
    expect(rows.singleWhere((r) => r.day == fri.add(const Duration(days: 2))).dishId, 'chk0');
    expect(rows.singleWhere((r) => r.day == fri.add(const Duration(days: 2))).status, 'cooked');
    expect(rows.singleWhere((r) => r.id == 'z').dishId, 'chk0');
    expect(rows.singleWhere((r) => r.dishId == 'red0').status, 'planned');
    expect(rows.singleWhere((r) => r.day == fri.add(const Duration(days: 1))).carbDay, isTrue);
    final note = await (db.select(db.coachNotes)..where((t) => t.id.equals(coachSwapNoteId(fri, 'chk0', 'chk1')))).getSingle();
    expect(note.accepted, isTrue);
    expect(note.kind, 'plan_draft');
    expect(await repo.watchAppliedSwaps(fri).first, {note.id});
  });

  test('idempotent: a second apply changes nothing', () async {
    await repo.applyCoachSwaps(fri, [(dropDishId: 'chk0', replacementId: 'chk1')]);
    final before = (await live()).map((r) => '${r.id}${r.dishId}${r.status}').toSet();
    final n = await repo.applyCoachSwaps(fri, [(dropDishId: 'chk0', replacementId: 'chk1')]);
    expect(n, 0);
    expect((await live()).map((r) => '${r.id}${r.dishId}${r.status}').toSet(), before);
  });

  test('swap without replacement or without a planned match writes nothing and is not marked applied', () async {
    expect(await repo.applyCoachSwaps(fri, [(dropDishId: 'chk0', replacementId: null), (dropDishId: 'fish0', replacementId: 'fish1')]), 0);
    expect(await repo.watchAppliedSwaps(fri).first, isEmpty);
    expect((await live()).length, 5);
  });

  test('apply all: several swaps in one call', () async {
    final n = await repo.applyCoachSwaps(fri, [(dropDishId: 'chk0', replacementId: 'chk1'), (dropDishId: 'red0', replacementId: 'red1')]);
    expect(n, 3);
    expect((await repo.watchAppliedSwaps(fri).first).length, 2);
  });
}
