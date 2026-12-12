// Providers and one-tap writes for the Today screen.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../freezer/freezer_repository.dart';
import '../prep/prep_stock.dart';

DateTime _nextDay(DateTime d) => DateTime(d.year, d.month, d.day + 1);

/// Every plan entry of one day (all slots).
final planDayProvider = StreamProvider.family<List<PlanEntry>, DateTime>((ref, day) {
  final db = ref.watch(dbProvider);
  final d = dateOnly(day);
  return (db.select(db.planEntries)
        ..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(d) & t.day.isSmallerThanValue(_nextDay(d))))
      .watch();
});

/// Frozen bags planned to be cooked on [day] (to move to the fridge the night before).
final frozenBagsForDayProvider = StreamProvider.family<List<FreezerBag>, DateTime>((ref, day) {
  final db = ref.watch(dbProvider);
  final d = dateOnly(day);
  return (db.select(db.freezerBags)
        ..where((t) =>
            t.deleted.equals(false) &
            t.status.equals('frozen') &
            t.cookDay.isBiggerOrEqualValue(d) &
            t.cookDay.isSmallerThanValue(_nextDay(d))))
      .watch();
});

/// Bag goes to the fridge: status thawing, location fridge.
Future<void> markBagMoved(AppDatabase db, String bagId) =>
    (db.update(db.freezerBags)..where((t) => t.id.equals(bagId))).write(
      FreezerBagsCompanion(status: const Value('thawing'), location: const Value('fridge'), updatedAt: Value(DateTime.now())),
    );

/// planned | cooked | skipped | eaten_out. Marking a dinner cooked uses up its prepped components.
Future<void> setPlanStatus(AppDatabase db, String entryId, String status) async {
  final before = await (db.select(db.planEntries)..where((t) => t.id.equals(entryId))).getSingleOrNull();
  await (db.update(db.planEntries)..where((t) => t.id.equals(entryId))).write(
    PlanEntriesCompanion(status: Value(status), updatedAt: Value(DateTime.now())),
  );
  if (status == 'cooked' && before != null && before.status != 'cooked') {
    await PrepStockRepository(db).consumeForCookedEntries([before]); // also uses up the freezer bag
  } else if (status == 'planned' && before != null && before.status == 'cooked' && before.dishId != null) {
    await FreezerRepository(db).restoreForUncooked(before.dishId!, before.day);
  }
}
