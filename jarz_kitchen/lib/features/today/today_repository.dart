// Providers and one-tap writes for the Today screen.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../freezer/freezer_repository.dart';
import '../prep/dish_status_service.dart';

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

/// Bag goes to the fridge. The one move-to-fridge path (the Freezer screen's too): the bag gets its thawed
/// use-by (raw fish +1 day, raw protein +2, cooked +3) and the thaw day, so "Thawed today" shows.
Future<void> markBagMoved(AppDatabase db, String bagId, {DateTime? now}) => FreezerRepository(db).moveToFridge(bagId, now: now);

/// planned | cooked | skipped | eaten_out. One implementation for every screen (prep/dish_status_service.dart):
/// marking cooked uses up the prepped components and the bag in one transaction, and moving away from
/// cooked gives back exactly what it took.
Future<void> setPlanStatus(AppDatabase db, String entryId, String status) => DishStatusService(db).setStatus(entryId, status);
