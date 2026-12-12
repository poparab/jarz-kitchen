import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/notifications/notifications.dart';
import '../../core/providers.dart';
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
  Future<void> restoreForUncooked(String dishId, DateTime day) async {
    final id = bagToRestoreOnUncook(await all(), dishId, day);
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

final freezerRepoProvider = Provider<FreezerRepository>((ref) => FreezerRepository(ref.watch(dbProvider)));
final freezerBagsProvider = StreamProvider<List<FreezerBag>>((ref) => ref.watch(freezerRepoProvider).watchAll());

/// Call on app start/resume, after a sync, and after bags or plans change: schedules a 21:00
/// notification on the evening before the cook day of every frozen bag (next 7 nights), plus the
/// breakfast "night before" steps of the next 7 mornings. Ids 1200-1299 (thaw) and 1800-1899
/// (breakfast); both ranges are cleared first, so it is idempotent and leaves nothing stale.
Future<void> scheduleThawReminders(AppDatabase db, {DateTime? now}) async {
  final n = NotificationsService.instance;
  final t = now ?? DateTime.now();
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
