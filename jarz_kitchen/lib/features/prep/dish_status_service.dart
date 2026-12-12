// The one place a dinner's status changes (planned | cooked | skipped | eaten_out). Today, Cook and the
// planner all call it. One transaction, one at a time: marking cooked uses up the prep batches and the
// bag and records exactly what it took; moving away from cooked gives exactly that back; a double tap
// consumes once.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import 'prep_stock.dart';

class DishStatusService {
  final AppDatabase db;
  DishStatusService(this.db);

  Future<void> setStatus(String entryId, String status) => stockQueue.run(() => db.transaction(() async {
        final before = await (db.select(db.planEntries)..where((t) => t.id.equals(entryId))).getSingleOrNull();
        if (before == null || before.status == status) return;
        await (db.update(db.planEntries)..where((t) => t.id.equals(entryId)))
            .write(PlanEntriesCompanion(status: Value(status), updatedAt: Value(DateTime.now())));
        final stock = PrepStockRepository(db);
        if (status == 'cooked') {
          await stock.consumeForEntryNow(before);
        } else if (before.status == 'cooked') {
          await stock.restoreForEntryNow(before);
        }
      }));
}

final dishStatusServiceProvider = Provider<DishStatusService>((ref) => DishStatusService(ref.watch(dbProvider)));
