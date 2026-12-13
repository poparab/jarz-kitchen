// The one place a dinner's status changes (planned | cooked | skipped | eaten_out). Today, Cook and the
// planner all call it. One transaction, one at a time: marking cooked uses up the prep batches and the
// bag and records exactly what it took; moving away from cooked gives exactly that back; a double tap
// consumes once.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../freezer/freezer_repository.dart' show syncBagsWithPlan;
import 'prep_stock.dart';

class DishStatusService {
  final AppDatabase db;
  DishStatusService(this.db);

  /// [now] is the moment jars are checked against (tests; the dinner's own day by default).
  Future<void> setStatus(String entryId, String status, {DateTime? now}) async {
    final changed = await stockQueue.run(() => _setStatusNow(entryId, status, now));
    // A dinner skipped or eaten out leaves its bag behind: re-link or free it, re-plan the thaw reminders.
    if (changed && (status == 'skipped' || status == 'eaten_out' || status == 'planned')) await syncBagsWithPlan(db);
  }

  Future<bool> _setStatusNow(String entryId, String status, DateTime? now) => db.transaction(() async {
        final before = await (db.select(db.planEntries)..where((t) => t.id.equals(entryId))).getSingleOrNull();
        if (before == null || before.status == status) return false;
        await (db.update(db.planEntries)..where((t) => t.id.equals(entryId)))
            .write(PlanEntriesCompanion(status: Value(status), updatedAt: Value(DateTime.now())));
        final stock = PrepStockRepository(db);
        if (status == 'cooked') {
          await stock.consumeForEntryNow(before, now: now);
        } else if (before.status == 'cooked') {
          await stock.restoreForEntryNow(before);
        }
        return true;
      });
}

final dishStatusServiceProvider = Provider<DishStatusService>((ref) => DishStatusService(ref.watch(dbProvider)));
