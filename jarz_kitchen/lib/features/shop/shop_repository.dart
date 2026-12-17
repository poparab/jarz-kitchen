import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import 'dart:convert';

import '../../core/data/settings_repo.dart' show getSetting, setSetting;
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/serial_queue.dart';
import '../freezer/freezer_repository.dart' show FreezerRepository;
import '../prep/prep_repository.dart';
import 'shopping_generator.dart';

/// Which prep week (Friday) the shop screen shows. On Thursday it jumps to the coming week.
class ShopWeekNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => planningWeekStart(ref.watch(todayProvider));

  void shift(int weeks) => state = addDays(state, 7 * weeks);
}

final shopWeekProvider = NotifierProvider<ShopWeekNotifier, DateTime>(ShopWeekNotifier.new);

class ShopUi {
  final bool hideChecked;
  final bool arabic;
  final bool buffer;
  const ShopUi({this.hideChecked = false, this.arabic = false, this.buffer = false});
  ShopUi copyWith({bool? hideChecked, bool? arabic, bool? buffer}) =>
      ShopUi(hideChecked: hideChecked ?? this.hideChecked, arabic: arabic ?? this.arabic, buffer: buffer ?? this.buffer);
}

class ShopUiNotifier extends Notifier<ShopUi> {
  @override
  ShopUi build() => const ShopUi();
  void setHideChecked(bool v) => state = state.copyWith(hideChecked: v);
  void setArabic(bool v) => state = state.copyWith(arabic: v);
  void setBuffer(bool v) => state = state.copyWith(buffer: v);
}

final shopUiProvider = NotifierProvider<ShopUiNotifier, ShopUi>(ShopUiNotifier.new);

final shopRepositoryProvider = Provider<ShopRepository>((ref) => ShopRepository(ref.watch(dbProvider)));

final shopItemsProvider = StreamProvider.family<List<ShoppingItem>, DateTime>(
    (ref, week) => ref.watch(shopRepositoryProvider).watchItems(week));

/// A hash of the week's plan rows that decide the shopping list (R6-P3): the Shop screen refreshes the list when it changes.
final shopPlanTickProvider = StreamProvider.autoDispose.family<int, DateTime>((ref, week) {
  final db = ref.watch(dbProvider);
  final from = dateOnly(week);
  final to = addDays(from, 9); // the week plus the next Friday's reheat entry
  return (db.select(db.planEntries)..where((e) => e.day.isBiggerOrEqualValue(from) & e.day.isSmallerThanValue(to)))
      .watch()
      .map((rows) => Object.hashAllUnordered([for (final r in rows) Object.hash(r.id, r.dishId, shopStatusOf(r.status), r.day, r.deleted, r.slot, r.note)]));
});

final pantryStocksProvider =
    StreamProvider<List<PantryStock>>((ref) => ref.watch(shopRepositoryProvider).watchPantry());

final shopIngredientsProvider = StreamProvider<List<Ingredient>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.ingredients)..where((t) => t.deleted.equals(false))).watch();
});

class RegenResult {
  final int inserted;
  final int updated;
  final int removed;
  final List<String> notes;
  const RegenResult(this.inserted, this.updated, this.removed, this.notes);
}

class ShopRepository {
  final AppDatabase db;
  ShopRepository(this.db);

  Stream<List<ShoppingItem>> watchItems(DateTime week) {
    final q = db.select(db.shoppingItems)
      ..where((t) => t.deleted.equals(false) & t.weekStart.equals(dateOnly(week)))
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch();
  }

  Stream<List<PantryStock>> watchPantry() {
    final q = db.select(db.pantryStocks)
      ..where((t) => t.deleted.equals(false))
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch();
  }

  Future<List<ShoppingItem>> _existing(DateTime week) =>
      (db.select(db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(dateOnly(week)))).get();

  /// R7-B3: the quantity, unit and shop the generator last wrote for each generated row of the week (row id to
  /// [shopRowSig]); a row that holds something else was edited by hand. One shared setting per week, so both phones agree.
  static String _genKey(DateTime week) => 'shop.gen.${dateOnly(week).toIso8601String()}';

  Future<Map<String, String>> _generatedSigs(DateTime week) async {
    final raw = await getSetting(db, _genKey(week));
    if (raw == null || raw.isEmpty) return {};
    try {
      return {for (final e in (jsonDecode(raw) as Map).entries) e.key as String: e.value as String};
    } catch (_) {
      return {};
    }
  }

  static String _planKey(DateTime week) => 'shop.planStamp.${dateOnly(week).toIso8601String()}';

  /// A stamp of the plan rows that decide the week's list (dish, day, slot, status): what the list was last made from.
  Future<String> planStamp(DateTime week) async {
    final from = dateOnly(week);
    final rows = await (db.select(db.planEntries)..where((e) => e.day.isBiggerOrEqualValue(from) & e.day.isSmallerThanValue(addDays(from, 9)))).get();
    final lines = [for (final r in rows) '${r.id}|${r.day.toIso8601String()}|${r.slot}|${r.dishId}|${shopStatusOf(r.status)}|${r.deleted}|${r.note ?? ''}']..sort();
    var h = 0x811c9dc5;
    for (final c in lines.join('\n').codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16);
  }

  /// R6-P3: the plan changed since this week's list was last generated. False when the list was never generated here
  /// (hand-made rows are left alone).
  Future<bool> planChangedSinceList(DateTime week) async {
    final saved = await getSetting(db, _planKey(week));
    return saved != null && saved != await planStamp(week);
  }

  /// Rebuild the generated part of the week's list from the plan; manual items and ticks stay.
  Future<RegenResult> regenerate(DateTime week, {bool includeBuffer = false}) async {
    final weekStart = dateOnly(week);
    // the stamp of the plan this list is made from, taken before reading it (an edit made during the run stays "unseen")
    final stampBefore = await planStamp(weekStart);
    final entries = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false))).get();
    final dishes = await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get();
    final comps = await (db.select(db.components)..where((t) => t.deleted.equals(false))).get();
    final ings = await (db.select(db.ingredients)..where((t) => t.deleted.equals(false))).get();
    final pantry = await (db.select(db.pantryStocks)..where((t) => t.deleted.equals(false))).get();
    final bags = await FreezerRepository(db).all();
    // Component batches of the week's prep list (net of the active prep stock) for assembly dishes.
    final prep = await PrepRepository(db).computePrepList(weekStart, ignoreOwnWeekBatches: true);
    final gen = generateNeeds(ShoppingInputs(
      // A component the prep engine could not place in any session (its fridge life is too short for that day) is flagged
      // on Prep: its ingredients stay on the list (one batch), so the household can still make it fresh.
      componentLines: [
        for (final b in prep.batches) ...b.lines,
        for (final c in comps)
          if (prep.flags.any((f) => f.componentId == c.id)) ...decodeList(c.ingredientsJson, IngredientLine.fromJson),
      ],
      weekStart: weekStart,
      entries: entries,
      dishes: {for (final d in dishes) d.id: d},
      components: {for (final c in comps) c.id: c},
      ingredients: ings,
      pantry: pantry,
      freezerBags: bags,
      includeBuffer: includeBuffer,
    ));
    final existing = await _existing(weekStart);
    final sigs = await _generatedSigs(weekStart);
    final plan = planMerge(existing, gen.needs, generated: sigs);
    final now = DateTime.now();
    final newSigs = <String, String>{};
    await db.transaction(() async {
      for (final n in plan.toInsert) {
        final id = newId();
        newSigs[id] = shopRowSig(n.qty, n.unit.isEmpty ? null : n.unit, n.shop);
        await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(
              id: id,
              weekStart: weekStart,
              name: n.name,
              shop: n.shop,
              ingredientId: Value(n.ingredientId),
              qty: Value(n.qty),
              unit: Value(n.unit.isEmpty ? null : n.unit),
              note: Value(n.after ? addedAfterShoppingNote : null),
              updatedAt: Value(now),
            ));
      }
      for (final e in plan.toUpdate.entries) {
        newSigs[e.key] = shopRowSig(e.value.qty, e.value.unit.isEmpty ? null : e.value.unit, e.value.shop);
        await (db.update(db.shoppingItems)..where((t) => t.id.equals(e.key))).write(ShoppingItemsCompanion(
          qty: Value(e.value.qty),
          unit: Value(e.value.unit.isEmpty ? null : e.value.unit),
          shop: Value(e.value.shop),
          note: Value(e.value.after ? addedAfterShoppingNote : null),
          updatedAt: Value(now),
        ));
      }
      for (final id in plan.toDelete) {
        await (db.update(db.shoppingItems)..where((t) => t.id.equals(id)))
            .write(ShoppingItemsCompanion(deleted: const Value(true), updatedAt: Value(now)));
      }
    });
    if (newSigs.isNotEmpty || plan.toDelete.isNotEmpty) {
      final live = {for (final i in existing) i.id} ..removeAll(plan.toDelete);
      final merged = {for (final e in sigs.entries) if (live.contains(e.key)) e.key: e.value, ...newSigs};
      await setSetting(db, _genKey(weekStart), jsonEncode(merged));
    }
    await setSetting(db, _planKey(weekStart), stampBefore);
    return RegenResult(plan.toInsert.length, plan.toUpdate.length, plan.toDelete.length, gen.notes);
  }

  Future<void> addManual(DateTime week,
      {required String name, double? qty, String? unit, required String shop, double? price}) async {
    await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(
          id: newId(),
          weekStart: dateOnly(week),
          name: name.trim(),
          shop: shop,
          qty: Value(qty),
          unit: Value(unit),
          priceEgp: Value(price),
          manual: const Value(true),
          updatedAt: Value(DateTime.now()),
        ));
  }

  Future<void> update(String id,
      {String? name, double? qty, String? unit, String? shop, double? price, bool clearQty = false, bool clearPrice = false}) {
    return (db.update(db.shoppingItems)..where((t) => t.id.equals(id))).write(ShoppingItemsCompanion(
      name: name == null ? const Value.absent() : Value(name),
      qty: clearQty ? const Value<double?>(null) : (qty == null ? const Value.absent() : Value(qty)),
      unit: unit == null ? const Value.absent() : Value(unit.isEmpty ? null : unit),
      shop: shop == null ? const Value.absent() : Value(shop),
      priceEgp: clearPrice ? const Value<double?>(null) : (price == null ? const Value.absent() : Value(price)),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<void> setChecked(String id, bool v) => (db.update(db.shoppingItems)..where((t) => t.id.equals(id)))
      .write(ShoppingItemsCompanion(checked: Value(v), updatedAt: Value(DateTime.now())));

  Future<void> delete(String id) => (db.update(db.shoppingItems)..where((t) => t.id.equals(id)))
      .write(ShoppingItemsCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())));

  /// "We have this": remember it in the pantry (enough, no quantity) and take it off the list.
  Future<void> markHave(ShoppingItem item, {String location = 'pantry'}) async {
    await upsertPantry(name: item.name, ingredientId: item.ingredientId, location: location, unit: item.unit);
    if (item.manual) {
      await setChecked(item.id, true);
    } else {
      await delete(item.id);
    }
  }

  /// Pantry writes run one at a time: two quick taps on "We have this" used to each find no row
  /// yet and each insert one.
  static final _pantryQueue = SerialQueue();

  Future<void> upsertPantry(
          {required String name, String? ingredientId, String location = 'pantry', double? qty, String? unit}) =>
      _pantryQueue.run(() => _upsertPantryNow(name: name, ingredientId: ingredientId, location: location, qty: qty, unit: unit));

  Future<void> _upsertPantryNow(
      {required String name, String? ingredientId, String location = 'pantry', double? qty, String? unit}) async {
    final all = await (db.select(db.pantryStocks)..where((t) => t.deleted.equals(false))).get();
    final key = ingredientId ?? 'n:${normName(name)}';
    final hit = all.where((s) => (s.ingredientId ?? 'n:${normName(s.name)}') == key && s.location == location).firstOrNull;
    final now = DateTime.now();
    if (hit != null) {
      await (db.update(db.pantryStocks)..where((t) => t.id.equals(hit.id))).write(
          PantryStocksCompanion(qty: Value(qty), unit: Value(unit), updatedAt: Value(now)));
    } else {
      await db.into(db.pantryStocks).insert(PantryStocksCompanion.insert(
            id: newId(),
            name: name.trim(),
            location: location,
            ingredientId: Value(ingredientId),
            qty: Value(qty),
            unit: Value(unit),
            updatedAt: Value(now),
          ));
    }
  }

  Future<void> removePantry(String id) => (db.update(db.pantryStocks)..where((t) => t.id.equals(id)))
      .write(PantryStocksCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())));
}
