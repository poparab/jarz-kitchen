// "Fill and confirm my week": fills every empty dinner and breakfast slot of a prep week (the starter menu for
// the first two weeks, the automatic draft after that) and confirms it through the same path as the Confirm
// button (SwipeRepository.confirmCurrent). Filled, cooked, skipped, eaten-out and past slots are never touched.
import 'package:drift/drift.dart';

import '../../core/data/settings_repo.dart';
import '../../core/data/shared_id.dart';
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import 'plan_repository.dart';
import 'rules/auto_plan.dart';
import 'rules/breakfast_rules.dart';
import 'rules/fridge_life.dart';
import 'starter_menu.dart';
import 'swipe/swipe_repository.dart';

typedef EmptySlot = ({DateTime day, String slot});

class QuickFillResult {
  final DateTime week;

  /// Slots filled by this run.
  final int dinners;
  final int breakfasts;

  /// Dinner and breakfast slots from today on that are still empty.
  final List<EmptySlot> empty;

  /// 1 or 2 when the starter menu was used, null for the automatic draft.
  final int? starterWeek;

  /// False only when the week holds no dish at all, so there was nothing to confirm.
  final bool confirmed;
  const QuickFillResult({required this.week, required this.dinners, required this.breakfasts, required this.empty, this.starterWeek, required this.confirmed});
}

final _inFlight = Expando<Map<DateTime, Future<QuickFillResult>>>();

/// Runs once per week at a time: a second call while one is running gets the same future.
Future<QuickFillResult> fillAndConfirmWeek(
  AppDatabase db,
  DateTime week, {
  StarterMenu? menu,
  bool includeBuffer = false,
  bool reminders = true,
  DateTime? today,
}) {
  final fri = dateOnly(week);
  final running = _inFlight[db] ??= {};
  return running[fri] ??= _fill(db, fri, menu: menu, includeBuffer: includeBuffer, reminders: reminders, today: today ?? planClock())
      // braces: returning the removed future would make this wait on itself
      .whenComplete(() {
    running.remove(fri);
  });
}

bool _isFilled(PlanEntry e) => e.dishId != null || (e.freeText ?? '').trim().isNotEmpty || e.status != 'planned';

String _slotKey(DateTime day, String slot) => '${dateOnly(day).toIso8601String()}|$slot';

/// Settings key (shared between the devices) of the starter week, 1 or 2, that the week starting at [week] used.
String starterKey(DateTime week) => 'plan.starter.${_ymd(week)}';

String _ymd(DateTime d) => dateOnly(d).toIso8601String().substring(0, 10);

/// The starter week for [week]: the one it already used, else the next unused one. Weeks planned by hand or
/// before the starter menu existed do not count.
Future<int> _starterNumber(AppDatabase db, DateTime week) async {
  final rows = await (db.select(db.settings)..where((t) => t.key.like('plan.starter.%'))).get();
  final used = {for (final r in rows) r.key: int.tryParse(r.value) ?? 0};
  return used[starterKey(week)] ?? used.values.fold<int>(0, (a, b) => a > b ? a : b) + 1;
}

Future<QuickFillResult> _fill(
  AppDatabase db,
  DateTime fri, {
  required StarterMenu? menu,
  required bool includeBuffer,
  required bool reminders,
  required DateTime today,
}) async {
  final swipe = SwipeRepository(db);
  final past = pastDaysOf(fri, today);
  final days = [for (var i = 0; i < 7; i++) addDays(fri, i)];
  List<EmptySlot> openSlots(List<PlanEntry> entries) {
    final filled = {for (final e in entries) if (_isFilled(e)) _slotKey(e.day, e.slot)};
    return [
      for (final d in days)
        if (!past.contains(d))
          for (final s in const ['breakfast', 'dinner'])
            if (!filled.contains(_slotKey(d, s))) (day: d, slot: s),
    ];
  }

  final before = await swipe.weekEntries(fri);
  final open = openSlots(before);
  int? starterWeek;
  if (open.isNotEmpty) {
    final kept = [for (final e in before) if (_isFilled(e)) e];
    final lockedIds = {for (final e in kept) e.id};
    final filled = {for (final e in kept) _slotKey(e.day, e.slot)};
    final number = await _starterNumber(db, fri);
    // A week that is already under way (Sunday or later) missed its Friday prep: the automatic draft fills its last
    // days, and the starter week waits for a whole week.
    final starter = past.length > 1 ? null : menu?.weekNumber(number);
    final seed = fri.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final List<PlanEntriesCompanion> draft;
    if (starter == null) {
      draft = await draftWeek(db, fri, lockedIds: lockedIds, seed: seed, today: today);
    } else {
      starterWeek = number;
      draft = await _starterDraft(db, fri, starter, kept: kept, open: open, seed: seed, today: today);
    }
    // never over a filled slot, never on a past day
    final fresh = [
      for (final c in draft)
        if (!filled.contains(_slotKey(c.day.value, c.slot.value)) && !past.contains(dateOnly(c.day.value)))
          c.copyWith(id: Value(await sharedRowId(db, 'plan_entries', 'plan-${_ymd(c.day.value)}-${c.slot.value}')))
    ];
    await PlanRepository(db).applyDraft(fresh, lockedIds: lockedIds);
    if (starterWeek != null) await setSetting(db, starterKey(fri), '$starterWeek');
  }

  final after = await swipe.weekEntries(fri);
  final empty = openSlots(after);
  int filledNow(String slot) => open.where((o) => o.slot == slot).length - empty.where((o) => o.slot == slot).length;
  final confirmable = after.any((e) => e.dishId != null && (e.slot == 'dinner' || e.slot == 'breakfast'));
  if (confirmable) await swipe.confirmCurrent(fri, includeBuffer: includeBuffer, reminders: reminders);
  return QuickFillResult(
    week: fri,
    dinners: filledNow('dinner'),
    breakfasts: filledNow('breakfast'),
    empty: empty,
    starterWeek: starterWeek,
    confirmed: confirmable,
  );
}

/// The starter week's dishes on the open slots; a dish that is missing, deleted, dropped, blocked by a hard
/// household rule, needs a missing appliance, would outlive its fridge life or is already in the week leaves
/// its slot to the automatic draft. The starter dishes ignore the new-dish and difficulty limits.
Future<List<PlanEntriesCompanion>> _starterDraft(
  AppDatabase db,
  DateTime fri,
  List<StarterDay> starter, {
  required List<PlanEntry> kept,
  required List<EmptySlot> open,
  required int seed,
  required DateTime today,
}) async {
  final ctx = await loadDraftContext(db, fri, lockedIds: {for (final e in kept) e.id}, persistHouseSet: false, today: today);
  final byId = {for (final d in ctx.dishes) d.id: d};
  final appliances = parseAppliances(await getSetting(db, appliancesKey));
  final planned = {for (final e in kept) if (e.slot == 'dinner' && e.dishId != null) e.dishId!};
  final dinners = <DateTime, String>{};
  final breakfasts = <DateTime, String>{};
  for (final o in open) {
    final i = daysBetweenDates(fri, o.day);
    final id = o.slot == 'dinner' ? starter[i].dinner : starter[i].breakfast;
    final d = byId[id];
    if (d == null || !ctx.allowedIds.contains(d.id) || d.mealType != o.slot) continue;
    if (o.slot == 'dinner') {
      if (planned.contains(d.id) || !fridgeLifeOk(d, o.day, fri)) continue;
      dinners[o.day] = d.id;
    } else {
      if (!applianceAvailable(ServiceCard.parse(d.serviceJson), appliances)) continue;
      breakfasts[o.day] = d.id;
    }
  }
  final input = ctx.input;
  final rest = chooseWeek(
    input.withPools(
      dinners: input.dinners,
      breakfasts: input.breakfasts,
      lockedDinnerDish: {...input.lockedDinnerDish, ...dinners},
      lockedBreakfastDays: {...input.lockedBreakfastDays, ...breakfasts.keys},
      lockedBreakfasts: {...input.lockedBreakfasts, for (final e in breakfasts.entries) e.key: byId[e.value]!},
    ),
    seed: seed,
  );
  final allDinners = {...rest.dinners, ...dinners};
  final carb = pickCarbDays(input, allDinners);
  return [
    for (final e in allDinners.entries)
      PlanEntriesCompanion.insert(id: newId(), day: e.key, slot: 'dinner', dishId: Value(e.value), carbDay: Value(carb.contains(e.key))),
    for (final e in {...rest.breakfasts, ...breakfasts}.entries)
      PlanEntriesCompanion.insert(id: newId(), day: e.key, slot: 'breakfast', dishId: Value(e.value)),
  ];
}
