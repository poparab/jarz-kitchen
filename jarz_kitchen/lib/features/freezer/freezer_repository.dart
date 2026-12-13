import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/notifications/notifications.dart';
import '../../core/providers.dart';
import '../prep/at_thaw.dart';
import '../prep/prep_list.dart' show MiseComponent;
import '../prep/prep_reminders.dart' show guardedReminderRun;
import 'freezer_logic.dart';

/// Settings key holding the day a bag was thawed.
String thawedKey(String bagId) => 'freezer.thawed.$bagId';

class FreezerRepository {
  final AppDatabase db;
  FreezerRepository(this.db);

  Stream<List<FreezerBag>> watchAll() =>
      (db.select(db.freezerBags)
            ..where((b) => b.deleted.equals(false))
            ..orderBy([(b) => OrderingTerm.asc(b.cookDay), (b) => OrderingTerm.asc(b.packedOn)]))
          .watch();

  Future<List<FreezerBag>> all() =>
      (db.select(db.freezerBags)..where((b) => b.deleted.equals(false))).get();

  Future<FreezerBag?> byId(String id) =>
      (db.select(db.freezerBags)..where((b) => b.id.equals(id) & b.deleted.equals(false))).getSingleOrNull();

  Future<String> insertNew(NewBag n, {bool emergency = false}) async {
    final id = newId();
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: id,
          updatedAt: Value(DateTime.now()),
          dishId: Value(n.dishId),
          label: n.label,
          protein: Value(n.protein),
          treatment: Value(n.treatment),
          split: Value(n.split),
          cookDay: Value(n.cookDay),
          packedOn: n.packedOn,
          useBy: Value(n.useBy),
          location: Value(n.location),
          status: Value(n.status),
          atThaw: Value(n.atThaw),
          emergencyBuffer: Value(emergency),
        ));
    return id;
  }

  /// Bag already packed for this dish and cook day (so re-checking never duplicates).
  Future<FreezerBag?> findFor(String dishId, DateTime cookDay) async {
    final c = dateOnly(cookDay);
    final rows = await (db.select(db.freezerBags)..where((b) => b.dishId.equals(dishId) & b.deleted.equals(false))).get();
    for (final b in rows) {
      if (b.cookDay != null && dateOnly(b.cookDay!) == c) return b;
    }
    return null;
  }

  Future<void> _upd(String id, FreezerBagsCompanion c) =>
      (db.update(db.freezerBags)..where((b) => b.id.equals(id))).write(c.copyWith(updatedAt: Value(DateTime.now())));

  /// Takes a bag out of the freezer to thaw: it goes to the fridge with a short thaw use-by (never refrozen)
  /// The thaw day is kept under [thawedKey] for the card.
  Future<void> moveToFridge(String id, {DateTime? now}) async {
    final bag = await byId(id);
    final day = dateOnly(now ?? DateTime.now());
    await _upd(
      id,
      FreezerBagsCompanion(
        location: const Value('fridge'),
        status: const Value('thawing'),
        useBy: bag == null ? const Value.absent() : Value(thawedUseBy(bag, day)),
      ),
    );
    await setSetting(db, thawedKey(id), day.toIso8601String());
  }

  /// R2-M3: the bags follow the plan. A bag whose dinner was swapped, skipped, eaten out or cleared is
  /// re-linked to the same dish's new day when it moved, otherwise it becomes a spare bag that counts toward
  /// the emergency buffer. Returns how many bags changed.
  Future<int> reconcileWithPlan() async {
    final entries = await (db.select(db.planEntries)..where((e) => e.slot.equals('dinner') & e.dishId.isNotNull())).get();
    final bags = await all();
    final fixes = planBagFixes(bags, entries);
    if (fixes.isEmpty) return 0;
    final byId = {for (final b in bags) b.id: b};
    final comps = {
      for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
    };
    for (final f in fixes) {
      final b = byId[f.bagId]!;
      final label = bagLabelText(protein: b.protein, treatment: b.treatment ?? b.label, split: b.split, cookDay: f.newCookDay, packedOn: b.packedOn);
      if (f.isSpare) {
        await _upd(b.id, FreezerBagsCompanion(emergencyBuffer: const Value(true), cookDay: const Value(null), label: Value(label)));
        continue;
      }
      var atThaw = b.atThaw;
      final dish = b.dishId == null ? null : await (db.select(db.dishes)..where((d) => d.id.equals(b.dishId!))).getSingleOrNull();
      if (dish != null) {
        final items = atThawItemsFor(
          dishId: dish.id,
          proteinType: dish.proteinType,
          refs: decodeList(dish.componentsJson, DishComponentRef.fromJson),
          tasks: decodeList(dish.prepTasksJson, PrepTask.fromJson),
          freezer: FreezerInfo.parse(dish.freezerJson),
          components: comps,
          cookDay: f.newCookDay!,
          sessionDay: b.packedOn,
          ingredientNamesAr: await ingredientNamesAr(db),
        );
        atThaw = atThawItemsNote(items) ?? atThawNote(FreezerInfo.parse(dish.freezerJson), cookDay: f.newCookDay);
      }
      await _upd(b.id, FreezerBagsCompanion(cookDay: Value(dateOnly(f.newCookDay!)), label: Value(label), atThaw: Value(atThaw)));
    }
    return fixes.length;
  }

  Future<void> markUsed(String id) => _upd(id, const FreezerBagsCompanion(status: Value('used')));

  /// A dinner of [dishId] was cooked on [day]: its freezer/fridge bag(s) are used up.
  Future<int> markUsedForCooked(String dishId, DateTime day) async => (await markUsedForCookedIds(dishId, day)).length;

  /// Same, returning the ids of the bags used (so undoing the cook can give exactly those back).
  Future<List<String>> markUsedForCookedIds(String dishId, DateTime day) async {
    final ids = bagsUsedByCooking(await all(), dishId, day);
    for (final id in ids) {
      await markUsed(id);
    }
    return ids;
  }

  /// Cooked was undone: the latest used bag of that dish goes back to thawing/frozen.
  Future<void> restoreForUncooked(String dishId, DateTime day, {bool allowNear = true}) async {
    final id = bagToRestoreOnUncook(await all(), dishId, day, allowNear: allowNear);
    if (id != null) await restore(id);
  }

  Future<void> discard(String id) => _upd(id, const FreezerBagsCompanion(status: Value('discarded')));

  Future<void> restore(String id) async {
    final b = await byId(id);
    if (b == null) return;
    final fridge = b.location == 'fridge';
    await _upd(id, FreezerBagsCompanion(status: Value(fridge ? 'thawing' : 'frozen')));
  }

  Future<void> setBuffer(String id, bool on) => _upd(id, FreezerBagsCompanion(emergencyBuffer: Value(on)));

  Future<void> softDelete(String id) => _upd(id, const FreezerBagsCompanion(deleted: Value(true)));

  Future<void> edit(
    String id, {
    required String label,
    String? atThaw,
    DateTime? cookDay,
    DateTime? useBy,
    required String location,
  }) =>
      _upd(
        id,
        FreezerBagsCompanion(
          label: Value(label),
          atThaw: Value(atThaw == null || atThaw.isEmpty ? null : atThaw),
          cookDay: Value(cookDay),
          useBy: Value(useBy),
          location: Value(location),
          status: Value(location == 'freezer' ? 'frozen' : 'thawing'),
        ),
      );
}

/// Call after any plan change (swap, new dish, skipped, moved day): re-links or frees the bags whose dinner
/// is gone, and re-plans the thaw reminders when something changed, so no 21:00 reminder fires for a
/// dinner that is no longer planned.
Future<void> syncBagsWithPlan(AppDatabase db) async {
  final changed = await FreezerRepository(db).reconcileWithPlan();
  if (changed > 0) await guardedReminderRun(() => scheduleThawReminders(db), name: 'thaw');
}

final freezerRepoProvider = Provider<FreezerRepository>((ref) => FreezerRepository(ref.watch(dbProvider)));
final freezerBagsProvider = StreamProvider<List<FreezerBag>>((ref) => ref.watch(freezerRepoProvider).watchAll());

/// Call on app start/resume, after a sync, and after bags or plans change: schedules a 21:00
/// notification on the evening before the cook day of every frozen bag (next 7 nights), plus the
/// breakfast "night before" steps of the next 7 mornings. Ids 1200-1299 (thaw) and 1800-1899
/// (breakfast); both ranges are cleared first, so it is idempotent and leaves nothing stale.
Future<void> scheduleThawReminders(AppDatabase db, {DateTime? now}) async {
  final n = NotificationsService.instance;
  final t = now ?? DateTime.now();
  // Reminders read the current plan: bags of dinners that are gone are re-linked or freed first.
  await FreezerRepository(db).reconcileWithPlan();
  await n.cancelRange(thawReminderFirstId, thawReminderLastId);
  await n.cancelRange(breakfastReminderFirstId, breakfastReminderLastId);
  final bags = await FreezerRepository(db).all();
  for (final r in planThawReminders(bags, t)) {
    await n.scheduleAt(r.id, r.at, r.title, r.body, payload: 'freezer:${r.bagId}');
  }
  final first = DateTime(t.year, t.month, t.day + 1);
  final end = DateTime(t.year, t.month, t.day + reminderNightsAhead + 1);
  final entries = await (db.select(db.planEntries)
        ..where((e) =>
            e.deleted.equals(false) &
            e.slot.equals('breakfast') &
            e.day.isBiggerOrEqualValue(first) &
            e.day.isSmallerThanValue(end) &
            e.dishId.isNotNull()))
      .get();
  final stepsByMorning = <DateTime, List<String>>{};
  final serviceCache = <String, List<String>>{};
  for (final e in entries) {
    final id = e.dishId!;
    if (!serviceCache.containsKey(id)) {
      final d = await (db.select(db.dishes)..where((x) => x.id.equals(id))).getSingleOrNull();
      serviceCache[id] = d == null ? const [] : ServiceCard.parse(d.serviceJson).nightBefore.map((b) => b.text).toList();
    }
    stepsByMorning.putIfAbsent(DateTime(e.day.year, e.day.month, e.day.day), () => []).addAll(serviceCache[id]!);
  }
  for (final r in planBreakfastReminders(stepsByMorning, t)) {
    await n.scheduleAt(r.id, r.at, r.title, r.body, payload: 'breakfast');
  }
}
