import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/notifications/notifications.dart';
import '../../core/providers.dart';
import '../planner/rules/auto_plan.dart' show planClock;
import '../prep/at_thaw.dart';
import '../prep/prep_constants.dart' show freezerShelfDays;
import '../prep/prep_list.dart' show MiseComponent, PrepList;
import '../prep/prep_repository.dart' show PrepRepository;
import '../prep/prep_reminders.dart' show guardedReminderRun, planSoakReminders, soakFirstId, soakLastId;
import 'freezer_logic.dart';

/// Settings key holding the day a bag was thawed.
String thawedKey(String bagId) => 'freezer.thawed.$bagId';

/// Note on a raw seafood bag whose dinner went: it keeps 1 day in the fridge, so it is frozen today.
const freezeTodayNote = 'Freeze it today: raw seafood keeps 1 day in the fridge';

/// Settings key holding the cook day a bag had when a plan edit turned it into a spare (R3-A1). A shared key
/// (`plan.spareFrom.*`, see `isSharedSettingKey`): the other phone sees the spare's origin and re-links it too (R4-B4).
String spareFromKey(String bagId) => 'plan.spareFrom.$bagId';

/// The key before round 4 (this phone only): still read, never written.
String _legacySpareFromKey(String bagId) => 'freezer.spareFrom.$bagId';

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

  /// Ids of the dishes whose bags hold a cooked dish (tag `braise`): they keep 3 days after thawing, not the raw 2.
  Future<Set<String>> cookedDishIds() async {
    final rows = await (db.select(db.dishes)..where((d) => d.deleted.equals(false))).get();
    return {
      for (final d in rows)
        if (decodeStrings(d.tagsJson).any((t) => t.trim().toLowerCase() == 'braise')) d.id,
    };
  }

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
  ///
  /// R7-B2: when the thawed use-by would fall before the bag's dinner, nothing is moved and the [ThawWarning] is
  /// returned (the bag stays frozen) unless [anyway] is true, which sets the use-by honestly: the chip and the dinner
  /// card then show the conflict. Null = moved.
  Future<ThawWarning?> moveToFridge(String id, {DateTime? now, bool anyway = false}) async {
    final bag = await byId(id);
    final day = dateOnly(now ?? DateTime.now());
    final cooked = bag == null ? const <String>{} : await cookedDishIds();
    if (bag != null && !anyway) {
      final warn = thawWarning(bag, day, cookedDishIds: cooked);
      if (warn != null) return warn;
    }
    await _upd(
      id,
      FreezerBagsCompanion(
        location: const Value('fridge'),
        status: const Value('thawing'),
        useBy: bag == null ? const Value.absent() : Value(thawedUseBy(bag, day, cookedDishIds: cooked)),
      ),
    );
    await setSetting(db, thawedKey(id), day.toIso8601String());
    return null;
  }

  /// Moves a wave of frozen bags to the fridge; returns how many moved without a thaw warning.
  Future<int> moveWaveToFridge(List<String> bagIds, {DateTime? now}) async {
    var moved = 0;
    for (final id in bagIds) {
      if (await byId(id) == null) continue;
      final warn = await moveToFridge(id, now: now);
      if (warn == null) moved++;
    }
    return moved;
  }

  /// Counts available commissary stock bags grouped by dish id.
  Future<Map<String, int>> commissaryStockCounts() async => countCommissaryStockByDish(await all());

  /// R2-M3: the bags follow the plan. A bag whose dinner was swapped, skipped, eaten out or cleared is
  /// re-linked to the same dish's new day when it moved, otherwise it becomes a spare bag that counts toward
  /// the emergency buffer. Returns how many bags changed.
  Future<int> reconcileWithPlan({DateTime? today}) async {
    final entries = await (db.select(db.planEntries)..where((e) => e.slot.equals('dinner') & e.dishId.isNotNull())).get();
    final bags = await all();
    final spareFrom = <String, DateTime>{};
    for (final b in bags) {
      if (!b.emergencyBuffer) continue;
      final v = await getSetting(db, spareFromKey(b.id)) ?? await getSetting(db, _legacySpareFromKey(b.id));
      final d = v == null ? null : DateTime.tryParse(v);
      if (d != null) spareFrom[b.id] = dateOnly(d);
    }
    final fixes = planBagFixes(bags, entries, today: today ?? planClock(), spareFrom: spareFrom);
    if (fixes.isEmpty) return 0;
    final byId = {for (final b in bags) b.id: b};
    final comps = {
      for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
    };
    for (final f in fixes) {
      final b = byId[f.bagId]!;
      final label = bagLabelText(protein: b.protein, treatment: b.treatment ?? b.label, split: b.split, cookDay: f.newCookDay, packedOn: b.packedOn);
      if (f.isSpare) {
        // R3-U2: a raw seafood bag in the fridge keeps 1 day: its use-by follows that, and it is told to be frozen today
        // (a bag thawed from the freezer has its own thaw use-by and is never refrozen)
        final thawedFromFreezer = await getSetting(db, thawedKey(b.id)) != null;
        final rawFridge = !thawedFromFreezer && isRawSeafood(b.protein) && (b.location == 'fridge' || b.status == 'thawing') && b.status != 'frozen';
        final oneDay = addDays(dateOnly(b.packedOn), 1);
        await _upd(
            b.id,
            FreezerBagsCompanion(
              emergencyBuffer: const Value(true),
              cookDay: const Value(null),
              label: Value(label),
              useBy: rawFridge && (b.useBy == null || b.useBy!.isAfter(oneDay)) ? Value(oneDay) : const Value.absent(),
              atThaw: rawFridge ? Value(oneDay.isBefore(dateOnly(today ?? planClock())) ? pastUseByNote : freezeTodayNote) : const Value.absent(),
            ));
        // remember the day it belonged to, so the dinner coming back takes it again (R3-A1)
        final from = f.spareFromDay ?? b.cookDay;
        if (from != null) await setSetting(db, spareFromKey(b.id), dateOnly(from).toIso8601String());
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
      await _upd(
        b.id,
        FreezerBagsCompanion(
          cookDay: Value(dateOnly(f.newCookDay!)),
          label: Value(label),
          atThaw: Value(atThaw),
          emergencyBuffer: f.fromSpare ? const Value(false) : const Value.absent(),
        ),
      );
      if (f.fromSpare) await _clearSpareFrom(b.id);
    }
    return fixes.length;
  }

  /// R3-U2: freeze a raw fridge bag today (never refrozen after a thaw): it goes to the freezer with the freezer's
  /// use-by and loses its "fridge" note.
  Future<void> freezeNow(String id, {DateTime? now}) async {
    final day = dateOnly(now ?? DateTime.now());
    final bag = await byId(id);
    // R4-B7: only a raw seafood spare that is still within its use-by goes to the freezer
    if (bag != null && isRawSeafood(bag.protein) && rawSeafoodAction(bag, day) != RawSeafoodAction.freeze) return;
    await _upd(
        id,
        FreezerBagsCompanion(
          location: const Value('freezer'),
          status: const Value('frozen'),
          useBy: Value(addDays(day, freezerShelfDays)),
          atThaw: bag?.atThaw == freezeTodayNote ? const Value(null) : const Value.absent(),
        ));
  }

  /// The spare's origin is only needed while the bag is a spare: it goes when the bag is used, discarded, deleted or re-linked.
  Future<void> _clearSpareFrom(String id) async {
    await removeSetting(db, spareFromKey(id));
    await removeSetting(db, _legacySpareFromKey(id));
  }

  Future<void> markUsed(String id) async {
    await _upd(id, const FreezerBagsCompanion(status: Value('used')));
    await _clearSpareFrom(id);
  }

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

  Future<void> discard(String id) async {
    await _upd(id, const FreezerBagsCompanion(status: Value('discarded')));
    await _clearSpareFrom(id);
  }

  Future<void> restore(String id) async {
    final b = await byId(id);
    if (b == null) return;
    final fridge = b.location == 'fridge';
    await _upd(id, FreezerBagsCompanion(status: Value(fridge ? 'thawing' : 'frozen')));
  }

  Future<void> setBuffer(String id, bool on) => _upd(id, FreezerBagsCompanion(emergencyBuffer: Value(on)));

  Future<void> softDelete(String id) async {
    await _upd(id, const FreezerBagsCompanion(deleted: Value(true)));
    await _clearSpareFrom(id);
  }

  /// Saves a manual edit. R7-B2: a fridge bag whose use-by is before its cook day is rejected (nothing written,
  /// false returned).
  Future<bool> edit(
    String id, {
    required String label,
    String? atThaw,
    DateTime? cookDay,
    DateTime? useBy,
    required String location,
  }) async {
    if (bagEditError(location: location, cookDay: cookDay, useBy: useBy) != null) return false;
    await _upd(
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
    return true;
  }
}

/// Call after any plan change (swap, new dish, skipped, moved day): re-links or frees the bags whose dinner
/// is gone, and re-plans the thaw reminders when something changed, so no 21:00 reminder fires for a
/// dinner that is no longer planned.
Future<void> syncBagsWithPlan(AppDatabase db) async {
  final changed = await FreezerRepository(db).reconcileWithPlan();
  if (changed > 0) await guardedReminderRun(() => scheduleThawReminders(db), name: 'thaw');
}

final freezerRepoProvider = Provider<FreezerRepository>((ref) => FreezerRepository(ref.watch(dbProvider)));
/// Dishes whose bags are cooked (braises): the thaw rules give them 3 days.
final cookedDishIdsProvider = FutureProvider<Set<String>>((ref) {
  ref.watch(freezerBagsProvider); // refresh when bags change
  return ref.watch(freezerRepoProvider).cookedDishIds();
});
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
  for (final r in planThawReminders(bags, t, nightNotes: await thawNightNotes(db, bags))) {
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
  // R3-U6: the 21:00 "soak the beans" reminder the night before a session that starts with a soak
  await n.cancelRange(soakFirstId, soakLastId);
  final prepRepo = PrepRepository(db);
  final cache = <DateTime, PrepList>{};
  final soaks = <DateTime, List<String>>{};
  for (var i = 0; i <= reminderNightsAhead; i++) {
    final night = DateTime(t.year, t.month, t.day + i);
    final notes = await prepRepo.soakNotesForNight(night, cache: cache);
    if (notes.isNotEmpty) soaks[night] = [for (final x in notes) x.name];
  }
  for (final r in planSoakReminders(soaks, t)) {
    await n.scheduleAt(r.id, r.at, r.title, r.body, payload: 'prep');
  }
}

/// The at-thaw text of the night-before reminder, per bag: the bag's own note, minus the cook-day items (the
/// citrus that goes on 2-4 h before cooking belongs to the cook day, R3-A5). Only bags whose dish has such
/// an item get an entry.
Future<Map<String, String>> thawNightNotes(AppDatabase db, Iterable<FreezerBag> bags) async {
  final out = <String, String>{};
  final todo = [for (final b in bags) if (!b.deleted && b.status == 'frozen' && b.dishId != null && b.cookDay != null) b];
  if (todo.isEmpty) return out;
  final comps = {
    for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
  };
  final namesAr = await ingredientNamesAr(db);
  final dishes = <String, Dish?>{};
  for (final b in todo) {
    final dish = dishes[b.dishId!] ??= await (db.select(db.dishes)..where((d) => d.id.equals(b.dishId!))).getSingleOrNull();
    if (dish == null) continue;
    final items = atThawItemsFor(
      dishId: dish.id,
      proteinType: dish.proteinType,
      refs: decodeList(dish.componentsJson, DishComponentRef.fromJson),
      tasks: decodeList(dish.prepTasksJson, PrepTask.fromJson),
      freezer: FreezerInfo.parse(dish.freezerJson),
      components: comps,
      cookDay: b.cookDay!,
      sessionDay: b.packedOn,
      ingredientNamesAr: namesAr,
    );
    if (!items.any((i) => i.onCookDay)) continue;
    out[b.id] = atThawItemsNote([for (final i in items) if (!i.onCookDay) i]) ?? '';
  }
  return out;
}

/// Arabic text of a bag card (R3-U7): the title from the dish's Arabic name and the protein, and the at-thaw note
/// from the dish's at-thaw items in Arabic. A null field means there is no Arabic version (hand-made bag): the
/// stored text is shown as it is.
class BagArabic {
  final String? title, note;

  /// The dish's Arabic name alone, and its Arabic split note (R8-U6: library dishes too); null without one.
  final String? dishName, split;
  const BagArabic(this.title, this.note, {this.dishName, this.split});
}

const _proteinAr = {
  'chicken': 'فراخ',
  'beef': 'لحمة بقري',
  'lamb': 'ضاني',
  'fish': 'سمك',
  'shrimp': 'جمبري',
  'seafood': 'مأكولات بحرية',
  'eggs': 'بيض',
};

/// The Arabic title of a bag from its dish: "جمبري · <Arabic dish name>"; null without an Arabic dish name.
String? bagTitleArabic(FreezerBag bag, Dish? dish) {
  final name = (dish?.nameAr ?? '').trim();
  if (name.isEmpty) return null;
  final prot = proteinArabic(bag.protein ?? dish?.proteinType);
  return [if (prot != null) prot, name].join(' · ');
}

String? proteinArabic(String? protein) => _proteinAr[(protein ?? '').toLowerCase()];

final bagArabicProvider = FutureProvider.autoDispose.family<BagArabic, FreezerBag>((ref, bag) async {
  final db = ref.watch(dbProvider);
  if (bag.dishId == null) return const BagArabic(null, null);
  final dish = await (db.select(db.dishes)..where((d) => d.id.equals(bag.dishId!))).getSingleOrNull();
  if (dish == null) return const BagArabic(null, null);
  final title = bagTitleArabic(bag, dish);
  String? note;
  if (bag.cookDay != null && (bag.atThaw ?? '').isNotEmpty) {
    final items = await atThawItemsForDish(db, dish, bag.cookDay!);
    note = atThawItemsNote(items, arabic: true);
  }
  // R4-U5: no at-thaw items, so the bag's note is the dish's storage note: its Arabic version
  if ((note == null || note.isEmpty) && (bag.atThaw ?? '').isNotEmpty) {
    final fz = FreezerInfo.parse(dish.freezerJson);
    if ((fz.labelNoteAr ?? '').isNotEmpty && fz.labelNote != null && bag.atThaw!.startsWith(fz.labelNote!.split(' · ').first)) note = fz.labelNoteAr;
  }
  // The split note on the bag is the dish's own split note: its Arabic version is on the service card
  final svc = ServiceCard.parse(dish.serviceJson);
  final split = (bag.split == null || bag.split == dish.splitNote) && (svc.splitNoteAr ?? '').isNotEmpty ? svc.splitNoteAr : null;
  final nm = (dish.nameAr ?? '').trim();
  return BagArabic(title, note, dishName: nm.isEmpty ? null : nm, split: split);
});
