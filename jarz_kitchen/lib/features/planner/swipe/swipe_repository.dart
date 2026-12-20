// Confirm step of "swipe to plan the week": writes the chosen week into the plan, then makes the
// shopping list and the prep sessions, and stamps the week as confirmed.
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/settings_repo.dart';
import '../../../core/db/database.dart';
import '../../../core/sync/done_merge.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../../freezer/freezer_repository.dart' show FreezerRepository, scheduleThawReminders;
import '../../library/library_repository.dart';
import '../../prep/prep_list.dart' show isAssembly;
import '../../prep/prep_reminders.dart' show guardedReminderRun;
import '../../prep/prep_repository.dart';
import '../../shop/shop_repository.dart';
import '../rules/auto_plan.dart' show pastDaysOf, planClock;
import '../rules/house_sauces.dart';

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Settings key of the confirm stamp of the week starting at [week] (shared between the devices).
String confirmedKey(DateTime week) => 'plan.confirmed.${_ymd(dateOnly(week))}';

/// Short hash (FNV-1a, 8 hex chars) of the week's breakfast and dinner dishes per day. Status,
/// carb flags and lunches are left out, so cooking a dinner does not "change" the plan.
String planHash(Iterable<PlanEntry> entries) {
  final lines = [
    for (final e in entries)
      if (!e.deleted && (e.slot == 'dinner' || e.slot == 'breakfast')) '${_ymd(e.day)}|${e.slot}|${e.dishId ?? ''}'
  ]..sort();
  var h = 0x811c9dc5;
  for (final c in utf8.encode(lines.join('\n'))) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

class ConfirmStamp {
  final DateTime at;
  final String hash;
  const ConfirmStamp(this.at, this.hash);

  String encode() => jsonEncode({'at': at.toIso8601String(), 'hash': hash});

  static ConfirmStamp? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final at = DateTime.tryParse('${j['at']}');
      final hash = j['hash'];
      return at == null || hash is! String ? null : ConfirmStamp(at, hash);
    } catch (_) {
      return null;
    }
  }
}

/// Live confirm stamp of a week (null = never confirmed).
final confirmStampProvider = Provider.family<ConfirmStamp?, DateTime>(
  (ref, week) => ConfirmStamp.parse(ref.watch(settingProvider(confirmedKey(week))).value),
);

class ConfirmResult {
  final int dinners;
  final int breakfasts;
  final int dropped;

  /// Prep sessions that were (re)built / left alone because they already have ticked tasks.
  final List<String> builtSessions;
  final List<String> keptSessions;
  const ConfirmResult(this.dinners, this.breakfasts, this.dropped, this.builtSessions, this.keptSessions);
}

class SwipeRepository {
  final AppDatabase db;
  SwipeRepository(this.db);

  Future<List<PlanEntry>> weekEntries(DateTime week) {
    final fri = dateOnly(week);
    return (db.select(db.planEntries)
          ..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(fri) & t.day.isSmallerThanValue(addDays(fri, 7))))
        .get();
  }

  /// Replaces the week's PLANNED breakfast and dinner entries with the chosen ones. Cooked,
  /// skipped and eaten-out entries and lunches stay, and their slots are not overwritten.
  Future<void> writeWeek(
    DateTime week, {
    required Map<DateTime, String> dinners,
    required Map<DateTime, String> breakfasts,
    required Set<DateTime> carbDays,
    Map<DateTime, String> snacks = const {},
    DateTime? today,
  }) async {
    final fri = dateOnly(week);
    final now = DateTime.now();
    final past = pastDaysOf(fri, today ?? planClock());
    await db.transaction(() async {
      final entries = await weekEntries(fri);
      // past days of the week are never touched
      final stay = {for (final e in entries) if (e.status != 'planned' || past.contains(dateOnly(e.day))) '${_ymd(e.day)}|${e.slot}'};
      // A planned "cook once, eat twice" lunch whose dinner is no longer chosen would be an orphan.
      final keptDinners = {
        ...dinners.values,
        for (final e in entries)
          if (e.slot == 'dinner' && (e.status != 'planned' || past.contains(dateOnly(e.day)))) e.dishId
      };
      final old = [
        for (final e in entries)
          if (e.status == 'planned' &&
              !past.contains(dateOnly(e.day)) &&
              (e.slot == 'dinner' || e.slot == 'breakfast' || (e.slot == 'lunch' && !keptDinners.contains(e.dishId))))
            e.id
      ];
      if (old.isNotEmpty) {
        await (db.update(db.planEntries)..where((t) => t.id.isIn(old)))
            .write(PlanEntriesCompanion(deleted: const Value(true), updatedAt: Value(now)));
      }
      Future<void> put(String slot, Map<DateTime, String> m) async {
        for (final e in m.entries) {
          final day = dateOnly(e.key);
          if (day.isBefore(fri) || !day.isBefore(addDays(fri, 7))) continue;
          if (past.contains(day) || stay.contains('${_ymd(day)}|$slot')) continue;
          await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
                id: newId(),
                day: day,
                slot: slot,
                dishId: Value(e.value),
                carbDay: Value(slot == 'dinner' && carbDays.contains(day)),
                updatedAt: Value(now),
              ));
        }
      }

      await put('dinner', dinners);
      await put('breakfast', breakfasts);
      if (snacks.isNotEmpty) {
        // a snack chosen in the review replaces the planned snack of that day
        final oldSnacks = [
          for (final e in entries)
            if (e.slot == 'snack' && e.status == 'planned' && snacks.containsKey(dateOnly(e.day)) && !past.contains(dateOnly(e.day))) e.id
        ];
        if (oldSnacks.isNotEmpty) {
          await (db.update(db.planEntries)..where((t) => t.id.isIn(oldSnacks)))
              .write(PlanEntriesCompanion(deleted: const Value(true), updatedAt: Value(now)));
        }
        await put('snack', snacks);
      }
    });
  }

  /// Saves the house sauce set from the week's dinners when the week has none.
  Future<void> ensureHouseSet(DateTime week) async {
    final fri = dateOnly(week);
    final existing = await readHouseSet(db, fri);
    if (existing != null && existing.isNotEmpty) return;
    final entries = (await weekEntries(fri)).where((e) => e.slot == 'dinner' && e.dishId != null).toList();
    final ids = {for (final e in entries) e.dishId!};
    if (ids.isEmpty) return;
    final dishes = await (db.select(db.dishes)..where((t) => t.deleted.equals(false) & t.id.isIn(ids))).get();
    final comps = await (db.select(db.components)..where((t) => t.deleted.equals(false))).get();
    final cand = [
      for (final d in dishes)
        if (isAssembly(d)) HouseDish(d.id, [for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson)) r.componentId]),
    ];
    if (cand.isEmpty) return;
    final set = pickHouseSet(
      dishes: cand,
      sauceIds: {for (final c in comps) if (houseSauceRoles.contains(c.role)) c.id},
      extraIds: {for (final c in comps) if (houseExtraRoles.contains(c.role)) c.id},
    );
    if (set.isNotEmpty) await writeHouseSet(db, fri, set);
  }

  /// A session is "started" when any of its tasks is ticked.
  bool _started(PrepSession s) {
    return doneFlags(s.doneJson).values.any((v) => v);
  }

  Future<void> _stamp(DateTime week) async {
    final stamp = ConfirmStamp(DateTime.now(), planHash(await weekEntries(week)));
    await setSetting(db, confirmedKey(week), stamp.encode());
  }

  /// Regenerates the week's shopping list and re-stores the plan hash (the amber banner action).
  Future<RegenResult> refreshShopping(DateTime week, {bool includeBuffer = false}) async {
    final r = await ShopRepository(db).regenerate(dateOnly(week), includeBuffer: includeBuffer);
    await _stamp(week);
    return r;
  }

  /// The whole confirm: plan entries, carb flags, house sauces, "never" dishes dropped, shopping
  /// list, prep sessions (only those not started yet) and the confirm stamp.
  Future<ConfirmResult> confirm(
    DateTime week, {
    required Map<DateTime, String> dinners,
    required Map<DateTime, String> breakfasts,
    required Set<DateTime> carbDays,
    Map<DateTime, String> snacks = const {},
    Set<String> neverIds = const {},
    bool includeBuffer = false,
    bool reminders = true,
    DateTime? now,
  }) async {
    final fri = dateOnly(week);
    await writeWeek(fri, dinners: dinners, breakfasts: breakfasts, carbDays: carbDays, snacks: snacks);
    return _finish(fri, dinners: dinners.length, breakfasts: breakfasts.length, neverIds: neverIds, includeBuffer: includeBuffer, reminders: reminders, now: now);
  }

  /// Confirms the week as it is in the plan (a drafted week): house sauces, shopping list, prep
  /// sessions (only those not started yet) and the confirm stamp. The plan entries stay untouched.
  Future<ConfirmResult> confirmCurrent(DateTime week, {bool includeBuffer = false, bool reminders = true, DateTime? now}) async {
    final fri = dateOnly(week);
    final entries = await weekEntries(fri);
    return _finish(
      fri,
      dinners: entries.where((e) => e.slot == 'dinner' && e.dishId != null).length,
      breakfasts: entries.where((e) => e.slot == 'breakfast' && e.dishId != null).length,
      includeBuffer: includeBuffer,
      reminders: reminders,
      now: now,
    );
  }

  Future<ConfirmResult> _finish(
    DateTime fri, {
    required int dinners,
    required int breakfasts,
    Set<String> neverIds = const {},
    bool includeBuffer = false,
    bool reminders = true,
    DateTime? now,
  }) async {
    await ensureHouseSet(fri);
    // The bags follow the plan BEFORE shopping and prep read it: a bag of commissary stock is claimed by its
    // dinner now, whatever the reminders setting says (shopping skips that protein, prep skips that dish's work).
    final claimed = await FreezerRepository(db).reconcileWithPlan();
    if (reminders && claimed > 0) await guardedReminderRun(() => scheduleThawReminders(db), name: 'thaw');
    final lib = LibraryRepository(db);
    for (final id in neverIds) {
      await lib.setStatus(id, 'drop');
    }
    await ShopRepository(db).regenerate(fri, includeBuffer: includeBuffer);

    final prep = PrepRepository(db);
    final midweek = await prep.midweekIndex();
    final built = <String>[], kept = <String>[];
    final today = planClock();
    for (final kind in const ['friday', 'saturday', 'midweek']) {
      // A session whose day is past is not built live: the next session carries its work (catch-up).
      if (!isLiveSession(fri, kind, midweek, today)) continue;
      final s = await prep.sessionFor(sessionDayOf(fri, kind, midweek), kind);
      if (s != null && _started(s)) {
        kept.add(kind);
        continue;
      }
      await prep.buildAndSave(weekStart: fri, kind: kind, reminders: reminders, now: now);
      built.add(kind);
    }
    await _stamp(fri);
    return ConfirmResult(dinners, breakfasts, neverIds.length, built, kept);
  }
}

final swipeRepositoryProvider = Provider<SwipeRepository>((ref) => SwipeRepository(ref.watch(dbProvider)));
