// Stock of prepped components ("Prep fridge"): providers, FIFO use, and the cooked-dinner hook.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../freezer/freezer_repository.dart';
import 'prep_list.dart';

/// Amounts left under this are treated as empty.
const _eps = 0.5;

/// Pure FIFO: takes [qty] from [batches] (oldest use-by first, only those still good on [day]).
/// Returns batch id -> new qtyLeft for every batch that was touched.
Map<String, double> fifoConsume(List<PrepBatch> batches, double qty, DateTime day) {
  final out = <String, double>{};
  var need = qty;
  final usable = batches
      .where((b) => !b.deleted && b.status == 'active' && b.qtyLeft > 0 && !dateOnly(b.useBy).isBefore(dateOnly(day)))
      .toList()
    ..sort((a, b) => a.useBy.compareTo(b.useBy));
  for (final b in usable) {
    if (need <= 1e-9) break;
    final take = b.qtyLeft < need ? b.qtyLeft : need;
    out[b.id] = b.qtyLeft - take;
    need -= take;
  }
  return out;
}

/// The batch a dinner on [day] pulls for [componentId]: the active batch with the oldest use-by
/// that is still good on [day] and has something left. The one lookup shared by Today's "From the
/// fridge" list and Cook mode's Pull list.
PrepBatch? stockForPull(Iterable<PrepBatch> all, String componentId, DateTime day) {
  PrepBatch? best;
  for (final b in all) {
    if (b.deleted || b.status != 'active' || b.componentId != componentId || b.qtyLeft <= _eps) continue;
    if (dateOnly(b.useBy).isBefore(dateOnly(day))) continue;
    if (best == null || b.useBy.isBefore(best.useBy)) best = b;
  }
  return best;
}

/// Active batches that must be used within [days] days of [now] (use-by on or before that day).
List<PrepBatch> useFirstBatches(Iterable<PrepBatch> all, DateTime now, {int days = 2}) {
  final limit = dateOnly(now).add(Duration(days: days));
  return all
      .where((b) => !b.deleted && b.status == 'active' && b.qtyLeft > _eps && !dateOnly(b.useBy).isAfter(limit))
      .toList()
    ..sort((a, b) => a.useBy.compareTo(b.useBy));
}

final prepBatchesProvider = StreamProvider<List<PrepBatch>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.prepBatches)
        ..where((t) => t.deleted.equals(false) & t.status.equals('active'))
        ..orderBy([(t) => OrderingTerm.asc(t.useBy)]))
      .watch();
});

final prepStockRepoProvider = Provider<PrepStockRepository>((ref) => PrepStockRepository(ref.watch(dbProvider)));

class PrepStockRepository {
  final AppDatabase db;
  PrepStockRepository(this.db);

  Future<void> setStatus(String id, String status) => (db.update(db.prepBatches)..where((t) => t.id.equals(id)))
      .write(PrepBatchesCompanion(status: Value(status), updatedAt: Value(DateTime.now())));

  /// Hand-set the amount left (e.g. after eyeballing the jar).
  Future<void> setQtyLeft(String id, double qty) => (db.update(db.prepBatches)..where((t) => t.id.equals(id))).write(
      PrepBatchesCompanion(qtyLeft: Value(qty < 0 ? 0 : qty), status: Value(qty <= _eps ? 'used' : 'active'), updatedAt: Value(DateTime.now())));

  /// Cooking a dish uses its components: decrements `qtyLeft` FIFO by each component ref's qty
  /// (x [scale]). Dishes that are not assemblies, and refs without a known amount, do nothing.
  Future<void> consumeForDish(String dishId, {double scale = 1, DateTime? now}) async {
    final dish = await (db.select(db.dishes)..where((t) => t.id.equals(dishId))).getSingleOrNull();
    if (dish == null || !isAssembly(dish)) return;
    final day = dateOnly(now ?? DateTime.now());
    final comps = {for (final c in await db.select(db.components).get()) c.id: c};
    for (final ref in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
      final qty = (ref.qty ?? comps[ref.componentId]?.yieldQty ?? 0) * scale;
      if (qty <= 0) continue;
      final batches = await (db.select(db.prepBatches)
            ..where((t) => t.componentId.equals(ref.componentId) & t.deleted.equals(false) & t.status.equals('active')))
          .get();
      final changes = fifoConsume(batches, qty, day);
      for (final e in changes.entries) {
        await (db.update(db.prepBatches)..where((t) => t.id.equals(e.key))).write(PrepBatchesCompanion(
          qtyLeft: Value(e.value),
          status: Value(e.value <= _eps ? 'used' : 'active'),
          updatedAt: Value(DateTime.now()),
        ));
      }
    }
  }

  /// Entries that just became `cooked`: uses up their components. A "cook once, eat twice" dinner
  /// (a reheat lunch planned the next day) uses 4/3 of the amounts.
  Future<void> consumeForCookedEntries(Iterable<PlanEntry> entries, {DateTime? now}) async {
    for (final e in entries) {
      if (e.dishId == null || e.slot == 'lunch' && isReheatEntry(e)) continue;
      // The dinner's freezer/fridge bag is used up too (covers Today, Cook mode and the planner).
      if (e.slot == 'dinner') await FreezerRepository(db).markUsedForCooked(e.dishId!, e.day);
      var scale = 1.0;
      final next = dateOnly(e.day).add(const Duration(days: 1));
      final reheats = await (db.select(db.planEntries)
            ..where((t) =>
                t.deleted.equals(false) &
                t.dishId.equals(e.dishId!) &
                t.note.equals(reheatNote) &
                t.day.equals(DateTime(next.year, next.month, next.day))))
          .get();
      if (reheats.isNotEmpty) scale += reheatShare;
      await consumeForDish(e.dishId!, scale: scale, now: now);
    }
  }
}

/// A prep batch as a [FreezerBag] so the freezer label card (name, made, use-by, QR) can print it.
FreezerBag labelBagFor({
  required String id,
  required String name,
  required String qtyText,
  required DateTime madeOn,
  required DateTime useBy,
  required String location,
  String? container,
  String? atThaw,
}) =>
    FreezerBag(
      id: id,
      updatedAt: DateTime.now(),
      deleted: false,
      dishId: null,
      label: name,
      protein: qtyText,
      treatment: name,
      split: container,
      cookDay: null,
      packedOn: madeOn,
      useBy: useBy,
      location: location,
      status: location == 'freezer' ? 'frozen' : 'thawing',
      atThaw: atThaw,
      emergencyBuffer: false,
    );
