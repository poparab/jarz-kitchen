// Stock of prepped components ("Prep fridge"): providers, FIFO use, and the cooked-dinner hook.
import 'dart:convert';

import 'package:drift/drift.dart' hide Component;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/serial_queue.dart';
import '../../core/providers.dart';
import '../freezer/freezer_repository.dart';
import '../library/library_repository.dart' show componentsProvider;
import 'prep_constants.dart';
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
///
/// With [needQty] the oldest batch that holds the whole amount wins; when none does, the batch with
/// the most left is returned so the line can say "only N g left, need M". Without it: the oldest.
PrepBatch? stockForPull(Iterable<PrepBatch> all, String componentId, DateTime day, {double? needQty}) {
  final usable = [
    for (final b in all)
      if (!b.deleted && b.status == 'active' && b.componentId == componentId && b.qtyLeft > _eps && !dateOnly(b.useBy).isBefore(dateOnly(day))) b,
  ]..sort((a, b) => a.useBy.compareTo(b.useBy));
  if (usable.isEmpty) return null;
  if (needQty == null || needQty <= 0) return usable.first;
  for (final b in usable) {
    if (b.qtyLeft + 1e-6 >= needQty) return b;
  }
  usable.sort((a, b) => b.qtyLeft.compareTo(a.qtyLeft));
  return usable.first;
}

/// R8-U6: all that is left of [componentId] on [day]: every active jar that is still good (the pull line counts the jars
/// together, as the stock takes them one after the other, not just the one it names).
double stockLeftFor(Iterable<PrepBatch> all, String componentId, DateTime day) {
  var sum = 0.0;
  for (final b in all) {
    if (!b.deleted && b.status == 'active' && b.componentId == componentId && b.qtyLeft > _eps && !dateOnly(b.useBy).isBefore(dateOnly(day))) sum += b.qtyLeft;
  }
  return sum;
}

/// Active batches that must be used within [days] days of [now] (use-by on or before that day).
/// Expired jars are never "use first": they are listed by [expiredBatches] ("Expired, bin it").
List<PrepBatch> useFirstBatches(Iterable<PrepBatch> all, DateTime now, {int days = useFirstDays}) {
  final today = dateOnly(now);
  final limit = addDays(today, days);
  return all
      .where((b) =>
          !b.deleted && b.status == 'active' && b.qtyLeft > _eps && !dateOnly(b.useBy).isBefore(today) && !dateOnly(b.useBy).isAfter(limit))
      .toList()
    ..sort((a, b) => a.useBy.compareTo(b.useBy));
}

/// Active jars whose use-by day is already past: shown once as "Expired, bin it", never in stock.
List<PrepBatch> expiredBatches(Iterable<PrepBatch> all, DateTime now) {
  final today = dateOnly(now);
  return all.where((b) => !b.deleted && b.status == 'active' && b.qtyLeft > _eps && dateOnly(b.useBy).isBefore(today)).toList()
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

/// Every stock change (cook a dinner, undo it, a hand edit) runs through this queue, one at a time, so two
/// quick taps cannot both read the same "left" and both write it.
final stockQueue = SerialQueue();

/// Settings key of what cooking [entryId] used up (batches and grams, bags), so undoing it gives it back.
String consumedKey(String entryId) => 'cook.consumed.$entryId';

/// What cooking one dinner used: grams taken from each prep batch and the bag ids marked used.
class ConsumeRecord {
  final Map<String, double> batches;
  final List<String> bags;
  const ConsumeRecord(this.batches, this.bags);
  static const empty = ConsumeRecord({}, []);
  bool get isEmpty => batches.isEmpty && bags.isEmpty;
  String encode() => jsonEncode({'batches': batches, 'bags': bags});
  static ConsumeRecord decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return empty;
      return ConsumeRecord(
        {for (final e in (m['batches'] as Map? ?? const {}).entries) e.key.toString(): (e.value as num).toDouble()},
        [for (final b in (m['bags'] as List? ?? const [])) b.toString()],
      );
    } catch (_) {
      return empty;
    }
  }
}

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
  /// One transaction, one at a time with every other stock change.
  Future<void> consumeForDish(String dishId, {double scale = 1, DateTime? now}) =>
      stockQueue.run(() => db.transaction(() => consumeForDishNow(dishId, scale: scale, now: now)));

  /// [consumeForDish] without the queue (for callers that already run inside [stockQueue]). Returns the
  /// grams taken from each batch.
  Future<Map<String, double>> consumeForDishNow(String dishId, {double scale = 1, DateTime? now}) async {
    final taken = <String, double>{};
    final dish = await (db.select(db.dishes)..where((t) => t.id.equals(dishId))).getSingleOrNull();
    if (dish == null || !isAssembly(dish)) return taken;
    final day = dateOnly(now ?? DateTime.now());
    final comps = {for (final c in await db.select(db.components).get()) c.id: c};
    for (final ref in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
      final qty = (ref.qty ?? comps[ref.componentId]?.yieldQty ?? 0) * scale;
      if (qty <= 0) continue;
      final batches = await (db.select(db.prepBatches)
            ..where((t) => t.componentId.equals(ref.componentId) & t.deleted.equals(false) & t.status.equals('active')))
          .get();
      final byId = {for (final b in batches) b.id: b};
      final changes = fifoConsume(batches, qty, day);
      for (final e in changes.entries) {
        taken[e.key] = (taken[e.key] ?? 0) + (byId[e.key]!.qtyLeft - e.value);
        await (db.update(db.prepBatches)..where((t) => t.id.equals(e.key))).write(PrepBatchesCompanion(
          qtyLeft: Value(e.value),
          status: Value(e.value <= _eps ? 'used' : 'active'),
          updatedAt: Value(DateTime.now()),
        ));
      }
    }
    return taken;
  }

  /// Entries that just became `cooked`: uses up their components. A "cook once, eat twice" dinner
  /// (a reheat lunch planned the next day) uses 4/3 of the amounts.
  Future<void> consumeForCookedEntries(Iterable<PlanEntry> entries, {DateTime? now}) =>
      stockQueue.run(() => db.transaction(() async {
            for (final e in entries) {
              await consumeForEntryNow(e, now: now);
            }
          }));

  /// Uses up one cooked entry (queue-free): components FIFO, the dinner's bag, and records what was taken
  /// under [consumedKey] so [restoreForEntryNow] can give it back.
  Future<ConsumeRecord> consumeForEntryNow(PlanEntry e, {DateTime? now}) async {
    if (e.dishId == null || e.slot == 'lunch' && isReheatEntry(e)) return ConsumeRecord.empty;
    // The dinner's freezer/fridge bag is used up too (covers Today, Cook mode and the planner).
    final bags = e.slot == 'dinner' ? await FreezerRepository(db).markUsedForCookedIds(e.dishId!, e.day) : <String>[];
    var scale = 1.0;
    final next = addDays(dateOnly(e.day), 1);
    final reheats = await (db.select(db.planEntries)
          ..where((t) =>
              t.deleted.equals(false) &
              t.dishId.equals(e.dishId!) &
              t.note.equals(reheatNote) &
              t.day.equals(DateTime(next.year, next.month, next.day))))
        .get();
    if (reheats.isNotEmpty) scale += reheatShare;
    // The jars must be good on the day the dinner was cooked (not on the day someone ticked it).
    final taken = await consumeForDishNow(e.dishId!, scale: scale, now: now ?? e.day);
    final rec = ConsumeRecord(taken, bags);
    // Always written (an empty record too): "cooked, nothing used" must not look like "cooked on an older
    // version" when it is undone, or a neighbour's bag would be given back.
    await setSetting(db, consumedKey(e.id), rec.encode());
    return rec;
  }

  /// Gives back what cooking [e] used: the grams to each batch and the bags to their place. Without a
  /// record (cooked on an older version) only the dinner's bag goes back.
  Future<void> restoreForEntryNow(PlanEntry e) async {
    final raw = await getSetting(db, consumedKey(e.id));
    if (raw == null) {
      // No record = cooked on an older version (or on another phone): only a bag with exactly this cook day.
      if (e.slot == 'dinner' && e.dishId != null) await FreezerRepository(db).restoreForUncooked(e.dishId!, e.day, allowNear: false);
      return;
    }
    final rec = ConsumeRecord.decode(raw);
    for (final entry in rec.batches.entries) {
      final b = await (db.select(db.prepBatches)..where((t) => t.id.equals(entry.key))).getSingleOrNull();
      if (b == null || b.deleted) continue;
      final back = (b.qtyLeft + entry.value).clamp(0.0, b.qty).toDouble();
      await (db.update(db.prepBatches)..where((t) => t.id.equals(entry.key))).write(PrepBatchesCompanion(
        qtyLeft: Value(back),
        status: Value(back > _eps ? 'active' : 'used'),
        updatedAt: Value(DateTime.now()),
      ));
    }
    for (final id in rec.bags) {
      await FreezerRepository(db).restore(id);
    }
    await removeSetting(db, consumedKey(e.id));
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

/// The name of a prepped jar in the language of the screen (R4-U5): the component's Arabic name when it has one and the
/// jar still carries the component's own name (a jar named for a variant keeps its own name).
String jarName(PrepBatch b, Map<String, String> comps, Map<String, String> compsAr, bool arabic) {
  if (!arabic) return b.name;
  final ar = compsAr[b.componentId];
  final en = comps[b.componentId];
  if (ar == null || ar.isEmpty || en == null) return b.name;
  if (b.name == en) return ar;
  if (b.name.startsWith(en)) return '$ar${b.name.substring(en.length)}';
  return b.name;
}

/// component id -> English and Arabic names, for [jarName].
final componentNamesProvider = Provider<({Map<String, String> en, Map<String, String> ar})>((ref) {
  final rows = ref.watch(componentsProvider).value ?? const <Component>[];
  return (en: {for (final c in rows) c.id: c.name}, ar: {for (final c in rows) if (c.nameAr != null) c.id: c.nameAr!});
});
