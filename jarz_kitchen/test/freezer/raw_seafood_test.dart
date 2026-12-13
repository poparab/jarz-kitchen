// R3-U2: raw fish, shrimp and calamari keep 1 day in the fridge.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';

void main() {
  final fri = DateTime(2026, 12, 18);

  test('storage: a seafood dinner more than 1 day after packing is frozen, even when the dish says it keeps 3 days', () {
    for (final protein in ['seafood', 'shrimp', 'fish']) {
      final sat = planStorage(proteinType: protein, packedOn: fri, cookDay: DateTime(2026, 12, 19), keepsDaysFridge: 3);
      expect((sat.location, sat.status), ('fridge', 'thawing'), reason: '$protein Saturday');
      expect(sat.useBy, DateTime(2026, 12, 19));
      final sun = planStorage(proteinType: protein, packedOn: fri, cookDay: DateTime(2026, 12, 20), keepsDaysFridge: 3);
      expect((sun.location, sun.status), ('freezer', 'frozen'), reason: '$protein Sunday');
    }
    // chicken keeps its 2 days
    expect(planStorage(proteinType: 'chicken', packedOn: fri, cookDay: DateTime(2026, 12, 20)).location, 'fridge');
  });

  FreezerBag raw({bool buffer = true, String location = 'fridge', String status = 'thawing'}) => FreezerBag(
      id: 'b', updatedAt: DateTime(2026, 12, 18), deleted: false, label: 'x', protein: 'Seafood', packedOn: fri, location: location, status: status, emergencyBuffer: buffer);

  test('a raw seafood fridge tub is never counted as an emergency dinner; a frozen one is', () {
    expect(bufferCount([raw()]), 0);
    expect(bufferCount([raw(location: 'freezer', status: 'frozen')]), 1);
  });

  test('a skipped dinner\'s raw fridge tub becomes a spare that says "Freeze it today", and Freeze it today puts it in the freezer', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'soup', name: 'Seafood soup', mealType: 'dinner', proteinType: const Value('seafood')));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e', day: DateTime(2026, 12, 19), slot: 'dinner', dishId: const Value('soup'), status: const Value('skipped')));
    final repo = FreezerRepository(db);
    final id = await repo.insertNew(NewBag(
        dishId: 'soup', label: 'Seafood · Seafood soup', protein: 'Seafood', treatment: 'Seafood soup', cookDay: DateTime(2026, 12, 19), packedOn: fri, useBy: DateTime(2026, 12, 21), location: 'fridge', status: 'thawing'));
    expect(await repo.reconcileWithPlan(today: fri), 1);
    var b = (await repo.byId(id))!;
    expect(b.emergencyBuffer, isTrue);
    expect(b.atThaw, freezeTodayNote);
    expect(b.useBy, DateTime(2026, 12, 19), reason: 'use-by follows the 1 day fridge life');
    expect(bufferCount(await repo.all()), 0);
    await repo.freezeNow(id, now: fri);
    b = (await repo.byId(id))!;
    expect((b.location, b.status, b.atThaw), ('freezer', 'frozen', null));
    expect(bufferCount(await repo.all()), 1);
  });
}
