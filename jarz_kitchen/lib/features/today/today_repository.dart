// Providers and one-tap writes for the Today screen.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../freezer/freezer_logic.dart' show ThawWarning;
import '../freezer/freezer_repository.dart';
import '../prep/dish_status_service.dart';
import '../track/track_repository.dart' show saveRating;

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
Future<ThawWarning?> markBagMoved(AppDatabase db, String bagId, {DateTime? now, bool anyway = false}) =>
    FreezerRepository(db).moveToFridge(bagId, now: now, anyway: anyway);

/// planned | cooked | skipped | eaten_out. One implementation for every screen (prep/dish_status_service.dart):
/// marking cooked uses up the prepped components and the bag in one transaction, and moving away from
/// cooked gives back exactly what it took.
Future<void> setPlanStatus(AppDatabase db, String entryId, String status) => DishStatusService(db).setStatus(entryId, status);

/// Planned dinners from [from] for the next 8 days (dish id and day): what a spare bag could still be cooked for (R7-U2).
final upcomingDinnersProvider = StreamProvider.autoDispose.family<List<(String?, DateTime)>, DateTime>((ref, from) {
  final db = ref.watch(dbProvider);
  final start = DateTime(from.year, from.month, from.day);
  final end = DateTime(from.year, from.month, from.day + 8);
  return (db.select(db.planEntries)
        ..where((e) => e.deleted.equals(false) & e.slot.equals('dinner') & e.status.equals('planned') & e.day.isBiggerOrEqualValue(start) & e.day.isSmallerThanValue(end)))
      .watch()
      .map((rows) => [for (final r in rows) (r.dishId, r.day)]);
});

/// R8-U1: what rating tonight's / last night's dinner from Today does. A planned dinner that gets rated was eaten, so it is
/// marked cooked by the same path as Cook > Finish and Plan > Cooked. A skipped or eaten-out one needs [confirmedAte]
/// (the screen asks "you marked this as not cooked, did you eat it?"); without it nothing is written and false is returned.
Future<bool> rateDinnerEntry(AppDatabase db, PlanEntry entry, String person, String verdict, {bool confirmedAte = false, String? note}) async {
  final away = entry.status == 'skipped' || entry.status == 'eaten_out';
  if (away && !confirmedAte) return false;
  await saveRating(db, entry.dishId!, person, verdict, day: entry.day, note: note);
  if (entry.status != 'cooked') await DishStatusService(db).setStatus(entry.id, 'cooked');
  return true;
}
