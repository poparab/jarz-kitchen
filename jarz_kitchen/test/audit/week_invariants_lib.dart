// Week-invariant audit: runs the REAL planner, prep, shopping, freezer and cook logic over hundreds of
// generated weeks (the app's own auto-plan for many seeds, random valid picks, and edge weeks) and checks
// the rules that must always hold. Violations are collected per rule with concrete examples, so one run
// shows every failing rule instead of stopping at the first.
//
// Run: bash tool/check.sh test test/audit/week_invariants_a_test.dart (and _b, _c)
// Optional: AUDIT_REPORT_JSON=<path> writes every rule's examples as JSON to <path>.part<N>.json per slice (used for the audit report).
//
// A rule listed in [knownFailing] is skipped (with its reason) so the suite stays green while the bug is
// open; delete the entry when the bug is fixed and the rule then guards it for good.
// Shared body of the three week_invariants_{a,b,c}_test.dart files: each runs every rule over its own slice
// (index % parts == part) of the generated weeks; the slices together are the full set.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/cook/cook_dedupe.dart';
import 'package:jarz_kitchen/features/cook/doneness.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart' show PullNeed, pullNeedFor;
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/household_rules.dart';
import 'package:jarz_kitchen/features/planner/rules/plates.dart';
import 'package:jarz_kitchen/features/planner/rules/protein_fix.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/prep/at_thaw_repo.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart' show SessionTask;
import 'package:jarz_kitchen/features/planner/rules/fridge_life.dart' show fridgeLifeOk;
import 'package:jarz_kitchen/features/prep/session_fit.dart' show consumerSessionIndex, midweekCapFor, taskUsesProteinJar;
import 'package:jarz_kitchen/features/shop/shop_aisles.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

// ---------------------------------------------------------------------------------------------
// Rules: id -> (severity, title). Order = report order.
// ---------------------------------------------------------------------------------------------
const rules = <String, (String, String)>{
  'prep_header_vs_next_up': ('P2', '"N of N done" and "Nothing left" disagree: Next up must list exactly the counted tasks that are not ticked (R5-B1)'),
  'dinner_lost_protein_prep': ('P2', 'A dinner lost the coat / bag / trim task it needs before the next session (the fitter dropped or moved it, R5-B3)'),
  'dinner_component_missing': ('P2', 'A component a dinner pulls is made in no session before that dinner, is not in stock and not flagged (R7-U1)'),
  'jar_without_consumer_task': ('P2', 'A marinade or rub jar is made although every task that uses it was removed (R5-B3)'),
  'midweek_over_cap_after_edit': ('P2', 'After a plan edit the session that carries the work runs over its cap with sauce or catch-up work still in it (R3-U4)'),
  // components
  'component_used_before_made': ('P2', 'A dish task coats with a marinade or rub that a later session makes (R3-U1)'),
  'raw_seafood_fridge_over_1_day': ('P1', 'Raw seafood is packed in the fridge for a dinner more than 1 day after it was packed (R3-U2)'),
  'comp_need_uncovered': ('P1', 'A component a dinner needs is neither prepped nor flagged'),
  'comp_second_batch_no_reason': ('P2', 'A second batch of a component has no visible reason'),
  'comp_second_batch_unneeded': ('P2', 'A second batch is made although the first one keeps long enough'),
  'comp_twice_in_session': ('P3', 'The same component is made twice in one session (fridge and freezer portion)'),
  'comp_made_by_dish_task_and_batch': ('P2', 'A dish task makes a component that a prep batch of the same session also makes'),
  'task_title_duplicate_across_dishes': ('P3', 'Two dishes of one session each carry the same "make ..." task'),
  // acid marinades
  'acid_frozen_in_bag': ('P1', 'An acid marinade is frozen into a bag (house rule: acid goes on at thaw)'),
  'acid_marinade_frozen_batch': ('P1', 'A frozen prep batch of an acid marinade'),
  'acid_beyond_window': ('P1', 'A marinate step in ANY session (Friday, Saturday, mid-week) runs longer than its stated hour window'),
  'atthaw_no_cookday_note': ('P2', 'An at-thaw marinade produces no cook-day note'),
  'atthaw_batch_without_note': ('P2', 'The prep list marks a marinade at-thaw but the cook-day note logic disagrees'),
  'atthaw_pull_flagged_missing': ('P2', 'Cook page flags an at-thaw marinade as "No prepped batch in stock"'),
  'acid_at_thaw_dish_no_note': ('P2', 'Dish says acid at thaw and its bag is frozen, but Today has no cook-day note'),
  'pull_component_not_prepped': ('P2', 'Cook page pull list names a component no prep session makes ("No prepped batch in stock")'),
  // sessions
  'friday_overrun_unnamed': ('P2', 'Friday overruns 17:00-20:30 and names no job to move'),
  'saturday_overrun_unnamed': ('P2', 'Saturday overruns 60 min and names no job to move'),
  'midweek_overrun_unnamed': ('P2', 'Mid-week overruns its 2 h cap and names no job to move'),
  'saturday_empty_today_claims_hour': ('P2', 'The summary Today reads for Saturday disagrees with the saved session (empty vs routine jobs)'),
  'midweek_minutes_mismatch': ('P2', 'The summary Today reads for mid-week differs from the saved timeline, or goes stale after a plan edit without the rebuild flag'),
  'job_in_exactly_one_session_after_rebuild': ('P2', 'After a plan edit and a rebuild of one session, a scheduled job is in no saved session, or in two (R5-U1); and after a rebuild once the Friday session is over, every unticked job is in a session that is still live, none stays in the past one (R8-U3)'),
  'job_for_past_or_cooked_dinner': ('P2', 'A prep job (dish task, bag or jar) is offered on the live path for a dinner that is already cooked, skipped, eaten out or in the past (R8-U2)'),
  'plan_edit_orphan_bag': ('P1', 'After a plan edit (swap, skip, move) a live bag or a thaw reminder points at a dinner that is gone'),
  'catchup_reoffers_done': ('P1', 'The catch-up session offers a job that was already ticked, or ticking it makes a second jar'),
  'buffer_not_consumed': ('P2', 'Cooking an emergency-buffer dinner does not use the buffer bag up'),
  'topup_missing': ('P2', 'A ticked component whose need grew is neither topped up nor flagged'),
  'midweek_start_batch_in_past_session': ('P1', 'Starting late in the week leaves a batch in a session that is already past'),
  'arabic_prep_english': ('P2', 'Arabic prep text (task titles, at-thaw lines) is missing or contains an English word or a raw id'),
  'schedule_unplaced': ('P1', 'The scheduler could not place a task'),
  'her_on_burner': ('P1', 'A burner or oven task is given to her'),
  'task_no_owner': ('P2', 'A scheduled task has no owner (him / her)'),
  'task_no_minutes': ('P2', 'A task has zero or negative minutes'),
  'task_dep_dangling': ('P3', 'A task depends on a task that is not in the same session'),
  'task_dep_cycle': ('P1', 'Task dependencies form a cycle'),
  'task_key_duplicate': ('P1', 'Two tasks of one session share a key (one tick would match both)'),
  // pack and label
  'pack_missing': ('P1', 'A dinner stored on Friday has no pack-and-label tick'),
  'pack_duplicate': ('P1', 'A dinner has more than one pack-and-label tick'),
  'pack_standalone_despite_hands': ('P3', 'Pack & label is a separate task although the dish has a hands step to merge into'),
  'bag_label_incomplete': ('P2', 'A bag label misses protein, treatment, split, cook day or packed date'),
  'bag_fields_wrong': ('P2', 'A bag row has the wrong cook day, packed date or storage place'),
  'bag_acid_note_missing': ('P2', 'A frozen bag of an acid-at-thaw dish carries no at-thaw note'),
  'buffer_bag_clobbered': ('P1', 'Packing a dinner touched the emergency-buffer bag'),
  'bag_useby_before_dinner_unwarned': ('P2', 'A fridge bag expires before its dinner and nothing warned: an early thaw moved it silently, or the chip / dinner card predicate misses it (R7-B2)'),
  // shopping
  'shop_always_there_row': ('P3', 'Tap water (an always_there ingredient) is a row on the shopping list (R5-B6)'),
  'shop_missing_ingredient': ('P1', 'A dinner ingredient (marinade and components included) is not on the shopping list'),
  'shop_bad_qty': ('P1', 'A shopping row has a zero or negative quantity'),
  'shop_duplicate_row': ('P2', 'The same ingredient and unit appears in two shopping rows'),
  'shop_no_aisle': ('P3', 'A shopping item has no aisle (meat, poultry and seafood fall into Other)'),
  'shop_same_ingredient_two_units': ('P3', 'One ingredient is on the shopping list in two rows with different units'),
  // cook pages
  'cook_no_doneness': ('P2', 'A meat or fish dinner has no doneness card'),
  'cook_temp_disagrees': ('P1', 'A step temperature disagrees with the doneness card'),
  'cook_step_cards_sum_groups': ('P2', 'A step quantity card adds the same ingredient across groups'),
  'cook_checklist_duplicate': ('P2', 'The cook checklist lists one ingredient twice'),
  'cook_checklist_two_units': ('P3', 'The cook checklist lists one ingredient in two rows with different units'),
  // protein rhythm
  'rhythm_auto_breaks_promise': ('P1', 'The auto-plan breaks its own protein rhythm or day rules'),
  'protein_short_in_auto_plan': ('P3', 'The auto-plan leaves a protein-shortfall warning'),
  'protein_fix_none': ('P2', 'A protein-shortfall warning has no Fix to offer'),
  'protein_fix_not_clearing': ('P2', 'The protein Fix (up to 3 taps) does not clear its warning'),
};

/// Rules that fail today. Each maps to the reason it is skipped; remove an entry when the bug is fixed.
const knownFailing = <String, String>{};

// ---------------------------------------------------------------------------------------------
// Collector
// ---------------------------------------------------------------------------------------------
class Hit {
  final String week;
  final String detail;
  const Hit(this.week, this.detail);
}

final hits = <String, List<Hit>>{};
final weeksPerRule = <String, Set<String>>{};
final weekNames = <String>[];
final weekGroups = <String, String>{};
final stats = <String, int>{};

void bump(String k, [int n = 1]) => stats[k] = (stats[k] ?? 0) + n;

void fail(String rule, String week, String detail) {
  assert(rules.containsKey(rule), 'unknown rule $rule');
  (hits[rule] ??= []).add(Hit(week, detail));
  (weeksPerRule[rule] ??= {}).add(week);
}

// ---------------------------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------------------------
final friday = DateTime(2026, 12, 18);
DateTime dayOf(int i) => DateTime(friday.year, friday.month, friday.day + i);
const dayLabel = ['Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu'];
final _dayFmt = DateFormat('EEE d MMM');
final _shortFmt = DateFormat('d MMM');

final acidRe = RegExp(r'lemon|lime|vinegar|orange|pomegranate|citrus|tamarind', caseSensitive: false);
bool isAcid(IngredientLine l) => isAcidLine(l);

class WeekCase {
  final String name;
  final String group;
  final Map<int, String> dinners;
  final Map<int, String> breakfasts;
  final int midweekWeekday;
  final bool auto;
  final String? bufferDish;
  WeekCase(this.name, this.group, this.dinners, this.breakfasts, this.midweekWeekday, {this.auto = false, this.bufferDish});
}

/// The app builds each session from its own fitted prep list; fitting is the slow part, so within one
/// simulated week the list is computed once and shared (the plan does not change between the calls).
class FitOnceRepo extends PrepRepository {
  FitOnceRepo(super.db, {super.clock});
  final _cache = <String, PrepList>{};
  @override
  Future<PrepList> computePrepList(DateTime weekStart, {bool ignoreOwnWeekBatches = true, DateTime? today}) async =>
      _cache['$weekStart|$today'] ??= await super.computePrepList(weekStart, ignoreOwnWeekBatches: false, today: today);
}

final phaseMs = <String, int>{};
Future<T> timed<T>(String phase, Future<T> Function() f) async {
  final sw = Stopwatch()..start();
  try {
    return await f();
  } finally {
    phaseMs[phase] = (phaseMs[phase] ?? 0) + sw.elapsedMilliseconds;
  }
}

late AppDatabase db;
late Map<String, Dish> dishes;
late Map<String, Component> compRows;
late Map<String, MiseComponent> comps;
late Map<String, Ingredient> ings;
late List<Person> people;

Future<String?> _fileLoader(String f) async {
  final file = File('assets/seed/$f');
  return file.existsSync() ? file.readAsString() : null;
}

Future<void> resetWeek() async {
  await db.delete(db.planEntries).go();
  await db.delete(db.prepSessions).go();
  await db.delete(db.prepBatches).go();
  await db.delete(db.freezerBags).go();
  await db.delete(db.shoppingItems).go();
  await db.customStatement("DELETE FROM settings WHERE key LIKE 'prep.mise.%' OR key LIKE 'plan.house.%' OR key = 'prep.midweekDay'");
}

Future<void> insertEntry(int offset, String slot, String dishId) => db.into(db.planEntries).insert(
    PlanEntriesCompanion.insert(id: newId(), day: dayOf(offset), slot: slot, dishId: Value(dishId)));

final _drafts = <int, List<PlanEntriesCompanion>>{};
Future<List<PlanEntriesCompanion>> _draft(int seed) async => _drafts[seed] ??= await draftWeek(db, friday, seed: seed);

Future<Map<int, String>> _draftDinners(int seed) async {
  final draft = await _draft(seed);
  return {
    for (final c in draft)
      if (c.slot.value == 'dinner' && c.dishId.value != null) c.day.value.difference(friday).inDays: c.dishId.value!,
  };
}

Future<Map<int, String>> _draftBreakfasts(int seed) async {
  final draft = await _draft(seed);
  return {
    for (final c in draft)
      if (c.slot.value == 'breakfast' && c.dishId.value != null) c.day.value.difference(friday).inDays: c.dishId.value!,
  };
}

bool _isSeafood(Dish d) => const {'fish', 'shrimp', 'seafood'}.contains(d.proteinType);

Future<List<WeekCase>> generateWeeks() async {
  final out = <WeekCase>[];
  final rng = Random(20261218);
  const midweekChoices = [DateTime.tuesday, DateTime.tuesday, DateTime.sunday, DateTime.monday, DateTime.wednesday];
  int mid() => midweekChoices[rng.nextInt(midweekChoices.length)];

  final dinnerPool = [
    for (final d in dishes.values)
      if (d.mealType == 'dinner' &&
          const {'active', 'keep', 'tweak', 'want_to_try'}.contains(d.status) &&
          !hasBlock(checkDish(d, people: people, ingredients: ings, components: compRows)))
        d
  ]..sort((a, b) => a.id.compareTo(b.id));
  List<Dish> of(bool Function(Dish) f) => [for (final d in dinnerPool) if (f(d)) d];
  final chicken = of((d) => d.proteinType == 'chicken');
  final red = of((d) => d.proteinType == 'beef' || d.proteinType == 'lamb');
  final seafood = of(_isSeafood);
  final bfPool = [
    for (final d in dishes.values)
      if (d.mealType == 'breakfast' &&
          const {'active', 'keep', 'tweak', 'want_to_try'}.contains(d.status) &&
          !decodeStrings(d.tagsJson).contains('him_only'))
        d
  ]..sort((a, b) => a.id.compareTo(b.id));
  Map<int, String> breakfasts() {
    final home = bfPool.where((d) => decodeStrings(d.tagsJson).contains('home')).toList();
    final office = bfPool.where((d) => decodeStrings(d.tagsJson).contains('office')).toList();
    final h = home.isEmpty ? bfPool : home;
    final o = office.isEmpty ? bfPool : office;
    return {for (var i = 0; i < 7; i++) i: (i < 2 ? h : o)[rng.nextInt((i < 2 ? h : o).length)].id};
  }

  T pick<T>(List<T> l) => l[rng.nextInt(l.length)];
  Map<int, String> distinct(List<Dish> picks) => {for (var i = 0; i < picks.length; i++) i: picks[i].id};
  List<Dish> sample(List<Dish> pool, int n, Set<String> used) {
    final res = <Dish>[];
    var guard = 0;
    while (res.length < n && guard++ < 500) {
      final d = pick(pool);
      if (used.add(d.id)) res.add(d);
    }
    return res;
  }

  // 1. the app's own auto-plan ("Let the app choose"), many seeds
  for (var s = 0; s < 140; s++) {
    out.add(WeekCase('auto-$s', 'auto', await _draftDinners(s), await _draftBreakfasts(s), mid(), auto: true));
  }
  // 2. random valid picks: any 7 distinct dinners that pass the household exclusions, in random order
  for (var s = 0; s < 60; s++) {
    final picks = sample(dinnerPool, 7, {});
    out.add(WeekCase('random-$s', 'random', distinct(picks), breakfasts(), mid()));
  }
  // 2b. random picks that respect the day rules (Friday cooks itself, easy weeknights)
  final easy = of((d) => d.difficulty == 'easy' && (d.activeMin ?? 99) <= 20);
  final itself = of(cooksItself);
  for (var s = 0; s < 30; s++) {
    final used = <String>{};
    final m = <int, String>{};
    for (var i = 0; i < 7; i++) {
      final pool = i == 0 ? itself : (i == 1 ? dinnerPool : easy);
      final d = sample(pool, 1, used);
      if (d.isNotEmpty) m[i] = d.first.id;
    }
    out.add(WeekCase('random-rules-$s', 'random', m, breakfasts(), mid()));
  }
  // 3. edge weeks
  for (var s = 0; s < 10; s++) {
    out.add(WeekCase('all-chicken-$s', 'edge', distinct(sample(chicken, 7, {})), breakfasts(), mid()));
  }
  for (var s = 0; s < 10; s++) {
    final used = <String>{};
    final sea = sample(seafood, 3, used);
    final rest = [...sample(chicken, 2, used), ...sample(red, 2, used)]..shuffle(rng);
    final all = [...sea, ...rest]..shuffle(rng);
    out.add(WeekCase('three-seafood-$s', 'edge', distinct(all), breakfasts(), mid()));
  }
  for (var s = 0; s < 10; s++) {
    final d = await _draftDinners(300 + s);
    d[1] = 'dish-b2'; // lamb chops, Saturday (chef's night)
    out.add(WeekCase('lamb-chops-sat-$s', 'edge', d, await _draftBreakfasts(300 + s), mid(), auto: false));
  }
  for (var s = 0; s < 10; s++) {
    final d = await _draftDinners(400 + s);
    d.removeWhere((k, v) => v == 'dish-a3');
    d[4] = 'dish-a3'; // shish tawook, Tuesday
    out.add(WeekCase('tawook-tue-$s', 'edge', d, await _draftBreakfasts(400 + s), mid()));
  }
  for (var s = 0; s < 15; s++) {
    final d = await _draftDinners(500 + s);
    final a = rng.nextInt(7);
    var b = rng.nextInt(7);
    if (b == a) b = (a + 3) % 7;
    final t = d[a];
    final u = d[b];
    if (t != null) d[b] = t; else d.remove(b);
    if (u != null) d[a] = u; else d.remove(a);
    out.add(WeekCase('moved-$s', 'edge', d, await _draftBreakfasts(500 + s), mid()));
  }
  for (var s = 0; s < 10; s++) {
    final d = await _draftDinners(600 + s);
    out.add(WeekCase('buffer-$s', 'edge', d, await _draftBreakfasts(600 + s), mid(), bufferDish: d[5]));
  }
  for (var s = 0; s < 14; s++) {
    final d = await _draftDinners(700 + s);
    d.remove(s % 7); // one empty day, each weekday twice
    out.add(WeekCase('empty-day-${dayLabel[s % 7]}-$s', 'edge', d, await _draftBreakfasts(700 + s), mid()));
  }
  out.add(WeekCase('empty-week', 'edge', {}, {}, DateTime.tuesday));
  out.add(WeekCase('breakfast-only', 'edge', {}, await _draftBreakfasts(1), DateTime.tuesday));
  return out;
}

// ---------------------------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------------------------
String dishLabel(String id) => '${dishes[id]?.name ?? id} ($id)';

bool _hasCycle(Map<String, List<String>> g) {
  final state = <String, int>{};
  bool visit(String k) {
    final s = state[k];
    if (s == 1) return true;
    if (s == 2) return false;
    state[k] = 1;
    for (final d in g[k] ?? const <String>[]) {
      if (g.containsKey(d) && visit(d)) return true;
    }
    state[k] = 2;
    return false;
  }

  return g.keys.any(visit);
}

bool _isAcidComponent(MiseComponent c) => c.lines.any(isAcid);

// ---------------------------------------------------------------------------------------------
// One week
// ---------------------------------------------------------------------------------------------
Future<void> analyzeWeek(WeekCase wc) async {
  final w = wc.name;
  await resetWeek();
  await setSetting(db, midweekDaySettingKey, '${wc.midweekWeekday}');
  for (final e in wc.dinners.entries) {
    await insertEntry(e.key, 'dinner', e.value);
  }
  for (final e in wc.breakfasts.entries) {
    await insertEntry(e.key, 'breakfast', e.value);
  }
  if (wc.bufferDish != null) {
    final d = dishes[wc.bufferDish!]!;
    await FreezerRepository(db).insertNew(
        buildBag(
            dishId: d.id,
            dishName: d.name,
            proteinType: d.proteinType,
            splitNote: d.splitNote,
            freezer: FreezerInfo.parse(d.freezerJson),
            cookDay: friday,
            packedOn: friday.subtract(const Duration(days: 14))),
        emergency: true);
    // an emergency-buffer bag has no fixed cook day
    await (db.update(db.freezerBags)..where((t) => t.dishId.equals(d.id))).write(const FreezerBagsCompanion(cookDay: Value(null)));
  }

  // The simulated Friday evening is when the ticks happen: a bag is "packed" on the day its task is ticked.
  final repo = FitOnceRepo(db, clock: () => friday);
  final planned = await repo.plannedForWeek(friday);
  final mi = await repo.midweekIndex();
  final list = await timed('fit', () => repo.computePrepList(friday));
  final built = <String, BuiltSession>{};
  await timed('sessions', () async {
    for (final k in sessionKinds) {
      built[k] = await repo.buildAndSave(weekStart: friday, kind: k, reminders: false, now: friday.subtract(const Duration(days: 1)));
    }
  });
  final entries = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false))).get();
  final dinnerEntries = [for (final e in entries) if (e.slot == 'dinner' && e.dishId != null && dishes.containsKey(e.dishId)) e];

  _checkComponents(w, list, dinnerEntries);
  await timed('check', () => _checkSessions(w, wc, planned, list, built, mi));
  // Shopping first: it is generated before anything is ticked (ticked batches count as stock).
  if (weekIndex++ % 4 == 0) await timed('shop', () => _checkShopping(w, list, dinnerEntries));
  await timed('pack', () => _checkPackAndBags(w, wc, repo, built['friday']!, dinnerEntries));
  await timed('acid', () => _checkAcidAndCookDay(w, list, built, dinnerEntries));
  _checkProtein(w, wc, entries);
  _checkArabic(w, built, dinnerEntries);
  // Real-life paths (plan edits after prep, catch-up, buffer, top-up, late start) on a fresh copy of the week;
  // every 3rd week keeps the run time in bounds, the weeks cover every protein rhythm.
  if (weekIndex % 3 == 1) await timed('live', () => _checkLivePaths(w, wc));
}

var weekIndex = 0;

// ---- components --------------------------------------------------------------------------------
void _checkComponents(String w, PrepList list, List<PlanEntry> dinners) {
  final needs = needsFromPlan(
    weekStart: friday,
    entries: dinners,
    dishes: dishes,
    components: comps,
  );
  for (final n in needs) {
    final di = dayIndex(friday, n.day);
    final covered = list.batches.any((b) => b.componentId == n.componentId && b.firstNeedDay <= di && b.lastNeedDay >= di && b.forDishes.contains(n.dishName));
    final flagged = list.flags.any((f) => f.componentId == n.componentId && f.dishName == n.dishName);
    if (!covered && !flagged) {
      fail('comp_need_uncovered', w, '${n.dishName} on ${dayLabel[di]} needs ${n.componentId} (${n.qty.round()} g): no batch covers it');
    }
  }
  final byComp = <String, List<PlannedBatch>>{};
  for (final b in list.batches) {
    (byComp[b.componentId] ??= []).add(b);
  }
  byComp.forEach((cid, bs) {
    final fridge = bs.where((b) => !b.frozen).toList()..sort((a, b) => sessionKinds.indexOf(a.session).compareTo(sessionKinds.indexOf(b.session)));
    for (var i = 1; i < fridge.length; i++) {
      if (fridge[i].why == null) {
        fail('comp_second_batch_no_reason', w, '$cid second batch in ${fridge[i].session} has no "why"');
      }
      // would the first batch have reached this batch's last need? then it was not needed.
      final first = fridge.first;
      final c = comps[cid]!;
      final reach = dayIndex(friday, first.useBy);
      if (fridge[i].lastNeedDay <= reach && first.session != fridge[i].session && !fridge[i].atThaw) {
        fail('comp_second_batch_unneeded', w,
            '$cid: ${first.session} batch keeps ${c.fridgeDays} d (to ${dayLabel[reach.clamp(0, 6)]}) but a ${fridge[i].session} batch is made for ${dayLabel[fridge[i].firstNeedDay.clamp(0, 6)]}');
      }
    }
    // one cook = one task: a component split into a fridge and a freezer part is still one row
    for (final s in sessionKinds) {
      final tasks = miseSessionTasks(PrepList(bs.where((b) => b.session == s).toList(), const []), s).where((t) => t.task.id.startsWith('cmp-$cid@') && !t.task.id.endsWith('~rest')).toList();
      if (tasks.length > 1) fail('comp_twice_in_session', w, '$cid is made ${tasks.length}x in $s (${tasks.map((t) => t.task.id).join(', ')})');
    }
  });
}

// ---- sessions ----------------------------------------------------------------------------------
Future<void> _checkSessions(String w, WeekCase wc, List<PlannedDish> planned, PrepList list, Map<String, BuiltSession> built, int mi) async {
  // R3-U1: no dish task coats with a component that a later session makes
  // a dinner already past its own fridge life is a plan the household rules warn about; the rule judges the rest
  final inLife = [for (final p in planned) if (dishes[p.dishId] == null || fridgeLifeOk(dishes[p.dishId]!, p.day, friday)) p];
  consumerSessionIndex(inLife, comps).forEach((cid, idx) {
    for (final b in list.batches.where((b) => b.componentId == cid && !b.frozen && !b.atThaw)) {
      if (sessionKinds.indexOf(b.session) > idx) {
        fail('component_used_before_made', w, '${b.name} is made in ${b.session} but a ${sessionKinds[idx]} dish task coats with it');
      }
    }
  });
  // R4-B5: the same rule read straight from the dishes' own tasks (no shared helper, no id list): any session task
  // that coats / kneads / threads / brines a dish with a marinade or rub component
  final work = RegExp(r'\b(coat|rub|marinat\w*|knead\w*|thread|brine|skewer\w*|slice)\b', caseSensitive: false);
  for (final p in inLife) {
    final dish = dishes[p.dishId];
    if (dish == null) continue;
    for (final t in decodeList(dish.prepTasksJson, PrepTask.fromJson)) {
      final idx = sessionKinds.indexOf(t.when);
      if (idx < 0 || !work.hasMatch(t.title)) continue;
      for (final r in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
        final role = comps[r.componentId]?.role;
        if (role != 'marinade' && role != 'rub') continue;
        for (final b in list.batches.where((b) => b.componentId == r.componentId && !b.frozen && !b.atThaw)) {
          if (sessionKinds.indexOf(b.session) > idx) {
            fail('component_used_before_made', w, '${dish.name}: "${t.title}" (${t.when}) uses ${b.name}, made in ${b.session}');
          }
        }
      }
    }
  }
  for (final k in sessionKinds) {
    final day = sessionDayOf(friday, k, mi);
    final tasks = [...buildSessionTasks(kind: k, sessionDay: day, planned: planned), ...miseSessionTasks(list, k)];
    final keys = <String>{};
    for (final t in tasks) {
      if (!keys.add(t.key)) fail('task_key_duplicate', w, '$k: ${t.key}');
      if (t.task.minutes <= 0) fail('task_no_minutes', w, '$k: ${t.key} (${t.task.minutes} min)');
    }
    final titles = <String, String>{};
    for (final t in tasks) {
      if (t.dishId == 'component' || t.dishId == 'session') continue;
      final title = t.task.title.toLowerCase();
      if (!RegExp(r'^(make|mix|whisk|blend|prepare|cook|roast|grind|boil)\b').hasMatch(title)) continue;
      for (final b in list.forSession(k)) {
        final n = b.name.toLowerCase().replaceAll(RegExp(r'\(.*?\)'), '').trim();
        if (n.length >= 4 && title.contains(n)) {
          fail('comp_made_by_dish_task_and_batch', w, '$k: ${dishLabel(t.dishId)} task "${t.task.title}" and batch ${b.key} both make $n');
        }
      }
      final prev = titles[title];
      if (prev != null && prev != t.dishId) {
        fail('task_title_duplicate_across_dishes', w, '$k: "${t.task.title}" in ${dishLabel(prev)} and ${dishLabel(t.dishId)}');
      }
      titles[title] = t.dishId;
    }
    final graph = <String, List<String>>{};
    for (final t in tasks) {
      String depKey(String d) => d.contains(':') ? d : '${t.dishId}:$d';
      graph[t.key] = [for (final d in t.task.dependsOn) depKey(d)];
      for (final d in t.task.dependsOn) {
        if (!keys.contains(depKey(d))) {
          fail('task_dep_dangling', w, '$k: ${t.key} "${t.task.title}" depends on "$d" which is not in this session');
        }
      }
    }
    if (_hasCycle(graph)) fail('task_dep_cycle', w, k);

    final r = built[k]!.result;
    _checkNextUp(w, 'saved $k', r.tasks);
    for (final u in r.unscheduled) {
      fail('schedule_unplaced', w, '$k: $u');
    }
    for (final t in r.tasks) {
      if (t.who != 'him' && t.who != 'her') fail('task_no_owner', w, '$k: ${t.key} who=${t.who}');
      if (t.who == 'her' && (t.kind == 'burner' || t.kind == 'oven')) fail('her_on_burner', w, '$k: ${t.key} "${t.title}"');
      if (t.endMin <= t.startMin) fail('task_no_minutes', w, '$k: scheduled ${t.key} $t.startMin-${t.endMin}');
    }
    final over = overrunOf(k, r);
    if (over > 0) {
      bump('overrun_$k');
      stats['overrun_${k}_max'] = max(stats['overrun_${k}_max'] ?? 0, over);
      // the saved session names the jobs to move (component batches and dish tasks alike)
      final snap = MiseSnapshot.decode(await getSetting(db, miseSettingKey(built[k]!.row.id)));
      final named = snap.hints.isNotEmpty || snap.moved.isNotEmpty;
      if (!named) {
        final rule = switch (k) { 'friday' => 'friday_overrun_unnamed', 'saturday' => 'saturday_overrun_unnamed', _ => 'midweek_overrun_unnamed' };
        fail(rule, w, '$k makespan ${r.makespan} min vs window ${sessionWindowMin(k)} (+$over), no moved/named jobs');
      }
    }
    bump('sessions_$k');
    if (k == 'saturday') {
      // Saturday carries the routine jobs of the plan (E3): chickpea snack, labneh, Sunday's office box.
      final sunday = day.add(const Duration(days: 1));
      final qualifies = planned.any((p) =>
          p.componentIds.contains('cmp-roasted-spiced-chickpeas') ||
          p.componentIds.contains('cmp-labneh') ||
          (p.slot == 'breakfast' && DateTime(p.day.year, p.day.month, p.day.day) == sunday && p.tags.contains('office')));
      final routine = r.tasks.any((t) => t.key.startsWith('session:sat-'));
      if (qualifies && !routine) fail('saturday_empty_today_claims_hour', w, 'Saturday has a qualifying item (chickpeas, labneh or Sunday office box) but no routine task');
      // What Today reads (prepSummaryProvider) must agree with the saved session: empty only when it has no tasks.
      final sum = await _todaySummary('saturday');
      final expectEmpty = summarizeSession(r.tasks).taskCount == 0;
      if (sum == null || sum.isEmpty != expectEmpty) {
        fail('saturday_empty_today_claims_hour', w, 'Today summary isEmpty=${sum?.isEmpty} but the saved Saturday has ${summarizeSession(r.tasks).taskCount} task(s)');
      }
      if (qualifies && (sum == null || sum.isEmpty || sum.handsMin <= 0)) fail('saturday_empty_today_claims_hour', w, 'Today summary says no prep although a routine job exists');
    }
    if (k == 'midweek') {
      // Today and the Prep header both read the saved timeline through the provider.
      final row = built[k]!.row;
      final saved = summarizeSession(decodeList(row.timelineJson, ScheduledTask.fromJson));
      final sum = await _todaySummary('midweek');
      if (sum == null || sum.handsMin != saved.handsMin || sum.makespanMin != saved.makespanMin || sum.taskCount != saved.taskCount) {
        fail('midweek_minutes_mismatch', w, 'Today summary ${sum?.handsMin}/${sum?.makespanMin} min vs saved timeline ${saved.handsMin}/${saved.makespanMin} min');
      }
    }
  }
}

/// The summary Today / Prep read for [kind] of the test week, through the real provider.
Future<PrepSummary?> _todaySummary(String kind) async {
  final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(db), clockProvider.overrideWith(() => _FixedClock(friday.subtract(const Duration(days: 1))))]);
  try {
    // A StreamProvider's .future never completes for a provider nobody listens to, so listen first.
    c.listen(settingProvider(midweekDaySettingKey), (_, __) {});
    await c.read(settingProvider(midweekDaySettingKey).future).timeout(const Duration(seconds: 20));
    c.listen(midweekIndexProvider, (_, __) {});
    final k = (fridayOfWeek: friday, kind: kind);
    c.listen(prepSummaryProvider(k), (_, __) {});
    return await c.read(prepSummaryProvider(k).future).timeout(const Duration(seconds: 20));
  } on TimeoutException {
    return null;
  } finally {
    c.dispose();
  }
}

class _FixedClock extends ClockNotifier {
  _FixedClock(this.t);
  final DateTime t;
  @override
  DateTime now() => t;
}

// ---- pack & label, bags ------------------------------------------------------------------------
Future<void> _checkPackAndBags(String w, WeekCase wc, PrepRepository repo, BuiltSession fri, List<PlanEntry> dinners) async {
  final tasks = fri.result.tasks;
  final expectedPacks = <String, PlanEntry>{};
  for (final e in dinners) {
    final cook = dateOnly(e.day);
    if (cook == friday || e.status == 'skipped' || e.status == 'eaten_out') continue;
    expectedPacks.putIfAbsent('${e.dishId}:${packTaskId(cook)}', () => e);
  }
  for (final entry in expectedPacks.entries) {
    final n = tasks.where((t) => t.key == entry.key).length;
    if (n == 0) fail('pack_missing', w, '${dishLabel(entry.value.dishId!)} ${dayLabel[dayIndex(friday, entry.value.day)]}: no ${entry.key}');
    if (n > 1) fail('pack_duplicate', w, '${entry.key} x$n');
  }
  // a dish planned twice still gets one pack per cook day, and no stray extra pack-like titles
  final packLike = tasks.where((t) => RegExp(r'pack\s*&\s*label', caseSensitive: false).hasMatch(t.title)).toList();
  final perDish = <String, int>{};
  for (final t in packLike) {
    perDish[t.dishId] = (perDish[t.dishId] ?? 0) + 1;
  }
  perDish.forEach((dish, n) {
    final want = expectedPacks.keys.where((k) => k.startsWith('$dish:')).length;
    if (n > want) fail('pack_duplicate', w, '${dishLabel(dish)}: $n pack-and-label tasks for $want cook days');
  });
  for (final t in packLike) {
    if (t.title.startsWith('Pack & label')) {
      final d = dishes[t.dishId];
      final hasHands = d != null && decodeList(d.prepTasksJson, PrepTask.fromJson).any((p) => p.when == 'friday' && p.kind == 'hands');
      if (hasHands) fail('pack_standalone_despite_hands', w, '${dishLabel(t.dishId)}: "${t.title}"');
    }
  }

  // Tick every pack task like the app does and check the bag and its label.
  final frozenAcid = <String>[];
  for (final entry in expectedPacks.entries) {
    final e = entry.value;
    final d = dishes[e.dishId]!;
    final cook = dateOnly(e.day);
    final label = await repo.setDone(fri.row, entry.key, true);
    final bag = await FreezerRepository(db).findFor(d.id, cook);
    if (label == null || bag == null) {
      fail('bag_fields_wrong', w, '${entry.key}: ticking created no bag');
      continue;
    }
    // R3-U2: raw fish / shrimp / seafood sits in the fridge 1 day at most: a later dinner is frozen flat
    if (isRawSeafood(d.proteinType) && bag.location == 'fridge' && daysBetweenDates(bag.packedOn, cook) > 1) {
      fail('raw_seafood_fridge_over_1_day', w, '${dishLabel(d.id)} packed ${_dayFmt.format(bag.packedOn)} for ${_dayFmt.format(cook)} sits in the fridge (use by ${bag.useBy == null ? '-' : _dayFmt.format(bag.useBy!)})');
    }
    final miss = <String>[];
    final protein = proteinLabel(d.proteinType);
    if (protein.isNotEmpty && !bag.label.contains(protein)) miss.add('protein "$protein"');
    if (!bag.label.contains(d.name)) miss.add('treatment');
    if ((d.splitNote ?? '').isNotEmpty && !bag.label.contains(d.splitNote!)) miss.add('table split');
    if (!bag.label.contains('cook ${_dayFmt.format(cook)}')) miss.add('cook day');
    if (!bag.label.contains('packed ${_shortFmt.format(friday)}')) miss.add('packed date');
    if (miss.isNotEmpty) fail('bag_label_incomplete', w, '${dishLabel(d.id)}: label "${bag.label}" misses ${miss.join(', ')}');
    final plan = planStorage(proteinType: d.proteinType, packedOn: friday, cookDay: cook, keepsDaysFridge: FreezerInfo.parse(d.freezerJson).keepsDaysFridge);
    if (bag.useBy != null && dateOnly(bag.useBy!).isBefore(cook)) {
      fail('bag_fields_wrong', w, '${dishLabel(d.id)}: bag use-by ${bag.useBy} is before its cook day $cook');
    }
    if (bag.cookDay == null || dateOnly(bag.cookDay!) != cook || dateOnly(bag.packedOn) != friday || bag.location != plan.location) {
      fail('bag_fields_wrong', w, '${dishLabel(d.id)}: bag cook=${bag.cookDay} packed=${bag.packedOn} at ${bag.location}, expected $cook / $friday / ${plan.location}');
    }
    final info = FreezerInfo.parse(d.freezerJson);
    if (info.acidAtThaw && bag.location == 'freezer' && (bag.atThaw ?? '').trim().isEmpty) {
      fail('bag_acid_note_missing', w, dishLabel(d.id));
    }
    if (bag.location == 'freezer') frozenAcid.add(d.id);
  }
  if (wc.bufferDish != null) {
    final bufs = await (db.select(db.freezerBags)..where((t) => t.dishId.equals(wc.bufferDish!) & t.emergencyBuffer.equals(true) & t.deleted.equals(false))).get();
    if (bufs.length != 1 || bufs.first.status == 'used' || bufs.first.cookDay != null) {
      fail('buffer_bag_clobbered', w, '${dishLabel(wc.bufferDish!)}: buffer bag rows after packing = ${bufs.map((b) => '${b.status}/cook ${b.cookDay}').toList()}');
    }
  }
}

// ---- acid marinades, at-thaw, cook-day stock ---------------------------------------------------
Future<void> _checkAcidAndCookDay(String w, PrepList list, Map<String, BuiltSession> built, List<PlanEntry> dinners) async {
  // marinade batches the week makes
  for (final b in list.batches) {
    final c = comps[b.componentId];
    // a freezable marinade never carries its acid: the batch lists none and the acid is held for thaw
    if (c != null && c.role == 'marinade' && c.freezable && _isAcidComponent(c)) {
      if (b.lines.any(isAcid)) {
        fail('acid_marinade_frozen_batch', w, '${c.id} batch ${b.key} still lists ${b.lines.where(isAcid).map((l) => l.name).join(', ')} for ${b.forDishes.join(', ')}');
      } else if (b.atThawLines.isEmpty) {
        fail('acid_marinade_frozen_batch', w, '${c.id} batch ${b.key} drops its acid but holds none for thaw');
      }
    }
  }
  // simulate the stock after every prep task was ticked: one batch per planned (non at-thaw) batch
  final mi = await PrepRepository(db).midweekIndex();
  final now = DateTime.now();
  for (final b in list.batches) {
    if (b.atThaw) continue;
    final made = sessionDayOf(friday, b.session, mi);
    await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'sim-${b.key}',
          updatedAt: Value(now),
          componentId: b.componentId,
          name: b.name,
          madeOn: made,
          useBy: b.useBy,
          qty: b.qty,
          qtyLeft: b.qty,
          unit: Value(b.unit),
          location: Value(b.location),
        ));
  }
  final stock = await db.select(db.prepBatches).get();
  final atThawBatchIds = <String, Set<String>>{}; // dish name -> component ids planned at thaw
  for (final b in list.batches.where((b) => b.atThaw)) {
    for (final dn in b.forDishes) {
      (atThawBatchIds[dn] ??= {}).add(b.componentId);
    }
  }
  final seen = <String>{};
  for (final e in dinners) {
    final d = dishes[e.dishId]!;
    final cook = dateOnly(e.day);
    if (!seen.add('${d.id}|$cook')) continue;
    final tasks = decodeList(d.prepTasksJson, PrepTask.fromJson);
    final refs = decodeList(d.componentsJson, DishComponentRef.fromJson);
    final marinades = atThawMarinades(tasks: tasks, refs: refs, components: comps, cookDay: cook, sessionDay: friday);
    final note = await atThawNoteFor(db, d, cook);
    final plan = planStorage(proteinType: d.proteinType, packedOn: friday, cookDay: cook, keepsDaysFridge: FreezerInfo.parse(d.freezerJson).keepsDaysFridge);
    final label = '${dishLabel(d.id)} ${dayLabel[dayIndex(friday, cook)]}';
    final cid = marinades.map((c) => c.id).toSet();
    if (cid.isNotEmpty && note == null) fail('atthaw_no_cookday_note', w, label);
    for (final id in atThawBatchIds[d.name] ?? const <String>{}) {
      if (!cid.contains(id)) {
        final b = list.batches.firstWhere((b) => b.componentId == id && b.atThaw);
        final moved = list.moved.where((m) => m.name == b.name).map((m) => '${m.from}->${m.to}').join(',');
        fail('atthaw_batch_without_note', w,
            '$label: prep list puts $id in the ${b.session} session as "at thaw" (no task) but the cook-day logic sees no at-thaw marinade (note=${note ?? 'none'}; fitter moved: ${moved.isEmpty ? 'no' : moved})');
      }
    }
    // acid inside a frozen bag
    if (cook != friday && plan.location == 'freezer') {
      for (final r in refs) {
        final c = comps[r.componentId];
        if (c == null || c.role != 'marinade' || !_isAcidComponent(c)) continue;
        if (cid.contains(c.id) || (atThawBatchIds[d.name] ?? const {}).contains(c.id)) continue;
        // the Friday coat-and-freeze step puts the made marinade into the bag: its acid must be held for thaw
        final coats = tasks.any((t) => t.when == 'friday' && RegExp(r'marinade|coat', caseSensitive: false).hasMatch(t.title));
        final held = atThawItemsFor(
            dishId: d.id, proteinType: d.proteinType, refs: refs, tasks: tasks, freezer: FreezerInfo.parse(d.freezerJson), components: comps, cookDay: cook, sessionDay: friday);
        final acidWord = c.lines.where(isAcid).map((l) => l.name.toLowerCase().split(RegExp(r'[ ,]')).first);
        // the dish's own at-thaw step (no component id) counts when it names the acid
        final covered = held.any((i) => i.componentId == c.id || (i.componentId.isEmpty && acidWord.any((w) => i.textEn.toLowerCase().contains(w))));
        if (coats && !covered) {
          fail('acid_frozen_in_bag', w, '$label: ${c.id} (${c.lines.where(isAcid).map((l) => l.name).join(', ')}) goes into a frozen bag with no at-thaw item');
        }
      }
      final info = FreezerInfo.parse(d.freezerJson);
      if (info.acidAtThaw && note == null) fail('acid_at_thaw_dish_no_note', w, '$label (bag label says "${info.labelNote}")');
    }
    // marinate steps longer than their stated hours, in EVERY session (regex independent of the app's own)
    for (final k in sessionKinds) {
      final sd = sessionDayOf(friday, k, await PrepRepository(db).midweekIndex());
      for (final st in built[k]!.result.tasks.where((t) => t.dishId == d.id)) {
        if (st.title.startsWith('Portion the ') || !RegExp(r'marinat|coat', caseSensitive: false).hasMatch(st.title)) continue;
        final m = RegExp(r'(?:up to\s*)?(?:\d+\s*[-–]\s*)?(\d+)\s*h\b', caseSensitive: false).firstMatch(st.title);
        if (m == null) continue;
        final win = int.parse(m.group(1)!);
        final hrs = DateTime(cook.year, cook.month, cook.day).difference(DateTime(sd.year, sd.month, sd.day)).inHours;
        if (hrs > win) fail('acid_beyond_window', w, '$label: "${st.title}" in the $k session is ${hrs}h before dinner (window $win h)');
      }
    }
    // cook page stock check
    final card = ServiceCard.parse(d.serviceJson);
    for (final p in card.pull.where((p) => p.componentId != null)) {
      final id = p.componentId!;
      final inStock = stockForPull(stock, id, cook) != null;
      if (inStock) continue;
      // what the Cook page and Today actually do with a pull line that has no batch (W3-01)
      final need = pullNeedFor(item: p, dish: d, components: comps, cookDay: cook, plannedOnCookDay: true);
      if (cid.contains(id) || (atThawBatchIds[d.name] ?? const {}).contains(id)) {
        if (need == PullNeed.fromPrep) fail('atthaw_pull_flagged_missing', w, '$label: pull "${p.text}" -> "No prepped batch in stock" although it is mixed at thaw');
      } else if (!list.flags.any((f) => f.componentId == id)) {
        final mine = [for (final b in list.batches) if (b.componentId == id) '${b.key} to ${dayLabel[dayIndex(friday, b.useBy).clamp(0, 6)]}'];
        fail('pull_component_not_prepped', w, '$label: pull "${p.text}" ($id) has no usable batch on the cook day (batches: ${mine.isEmpty ? 'none' : mine.join(', ')}, and no flag on Prep)');
      }
    }
  }
}

// ---- shopping ----------------------------------------------------------------------------------
Future<void> _checkShopping(String w, PrepList list, List<PlanEntry> dinners) async {
  await ShopRepository(db).regenerate(friday);
  final items = await (db.select(db.shoppingItems)..where((t) => t.deleted.equals(false))).get();
  final ids = {for (final i in items) if (i.ingredientId != null) i.ingredientId!};
  final names = {for (final i in items) normName(i.name)};
  for (final i in items) {
    final ing1 = i.ingredientId == null ? null : ings[i.ingredientId];
    if (ing1 != null && decodeStrings(ing1.flagsJson).contains(alwaysThereFlag)) fail('shop_always_there_row', w, '${i.name} is on the list');
  }
  final byName = <String, Ingredient>{};
  for (final i in ings.values) {
    byName.putIfAbsent(normName(i.nameEn), () => i);
  }
  bool covered(IngredientLine l) {
    if (l.ingredientId != null && ids.contains(l.ingredientId)) return true;
    if (names.contains(normName(l.name))) return true;
    final byN = byName[normName(l.name)];
    if (byN != null && ids.contains(byN.id)) return true;
    // the generator keys by ingredient id when the name resolves to one
    return false;
  }

  final seen = <String>{};
  for (final e in dinners) {
    final d = dishes[e.dishId]!;
    if (e.status == 'skipped' || e.status == 'eaten_out' || !seen.add(d.id)) continue;
    final lines = <IngredientLine>[
      ...decodeList(d.ingredientsJson, IngredientLine.fromJson),
      for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson))
        ...?compRows[r.componentId] == null ? null : decodeList(compRows[r.componentId]!.ingredientsJson, IngredientLine.fromJson),
    ];
    final missing = <String>{};
    for (final l in lines) {
      if (l.name.trim().isEmpty || normUnit(l.unit).$1 == 'to_taste') continue;
      // R5-B6: tap water (flag always_there) is never bought
      final ing0 = (l.ingredientId == null ? null : ings[l.ingredientId]) ?? byName[normName(l.name)];
      if (ing0 != null && decodeStrings(ing0.flagsJson).contains(alwaysThereFlag)) continue;
      if (!covered(l)) missing.add(l.name);
    }
    if (missing.isNotEmpty) {
      fail('shop_missing_ingredient', w, '${dishLabel(d.id)}: missing ${missing.take(6).join(', ')}${missing.length > 6 ? ' (+${missing.length - 6})' : ''}');
    }
  }
  final keyCount = <String, int>{};
  final lookup = CategoryLookup(ings.values);
  for (final i in items) {
    if (i.manual) continue;
    if (i.qty != null && i.qty! <= 0) fail('shop_bad_qty', w, '${i.name}: ${i.qty} ${i.unit}');
    final k = itemKey(i.ingredientId, i.name, i.unit);
    keyCount[k] = (keyCount[k] ?? 0) + 1;
    if (lookup.aisle(i) == Aisle.other) fail('shop_no_aisle', w, '${i.name} (${i.ingredientId ?? 'no id'})');
  }
  keyCount.forEach((k, n) {
    if (n > 1) fail('shop_duplicate_row', w, '$k x$n');
  });
  final perIng = <String, List<ShoppingItem>>{};
  for (final i in items.where((i) => !i.manual)) {
    (perIng[i.ingredientId ?? 'n:${normName(i.name)}'] ??= []).add(i);
  }
  perIng.forEach((k, rows) {
    if (rows.length > 1) fail('shop_same_ingredient_two_units', w, '${rows.first.name}: ${rows.map((r) => '${r.qty} ${r.unit}').join(' + ')}');
  });
}

// ---- protein rhythm ----------------------------------------------------------------------------
void _checkProtein(String w, WeekCase wc, List<PlanEntry> entries) {
  final all = dishes.values.toList();
  if (wc.auto && wc.dinners.length == 7) {
    final r = weekRhythm(entries, all);
    final bad = <String>[];
    if (r.chicken != 3) bad.add('chicken ${r.chicken}/3');
    if (r.redMeat != 2) bad.add('red ${r.redMeat}/2');
    if (r.fish < 1) bad.add('fish ${r.fish}');
    if (r.shrimpOrSeafood < 1) bad.add('shrimp/seafood ${r.shrimpOrSeafood}');
    for (final i in checkWeek(entries, all)) {
      if (i.severity == Severity.warn) bad.add('${i.code}: ${i.message}');
    }
    if (bad.isNotEmpty) fail('rhythm_auto_breaks_promise', w, bad.join('; '));
  }
  final people2 = people;
  final byId = dishes;
  final issues = proteinIssues(entries, byId, people2);
  if (wc.auto && issues.isNotEmpty) {
    fail('protein_short_in_auto_plan', w, issues.take(3).map((i) => i.message.split('. ').first).join(' | '));
  }
  for (final issue in issues) {
    final day = issue.day!;
    final person = people2.firstWhere((p) => p.id == issue.personId);
    var cur = [...entries];
    String? last;
    var cleared = false;
    var offered = false;
    for (var tap = 0; tap < 3; tap++) {
      final fix = planProteinFix(day: day, personId: person.id, weekEntries: cur, dishes: all, people: people2);
      if (fix == null) break;
      offered = true;
      if (fix.snack != null) {
        cur = [
          ...cur,
          PlanEntry(id: 'fix-$tap', updatedAt: DateTime(2026), deleted: false, day: day, slot: 'snack', dishId: fix.snack!.id, carbDay: false, status: 'planned'),
        ];
        last = 'snack ${fix.snack!.name}';
      } else if (fix.swapTo != null) {
        cur = [
          for (final e in cur)
            if (!e.deleted && dateOnly(e.day) == dateOnly(day) && e.slot == 'dinner')
              PlanEntry(id: e.id, updatedAt: e.updatedAt, deleted: false, day: e.day, slot: 'dinner', dishId: fix.swapTo!.id, carbDay: e.carbDay, status: e.status)
            else
              e,
        ];
        last = 'swap to ${fix.swapTo!.name}';
      }
      final dayEntries = [for (final e in cur) if (dateOnly(e.day) == dateOnly(day)) e];
      if (proteinShortfall(dayEntries, byId, person) == null) {
        cleared = true;
        break;
      }
    }
    if (!offered) {
      fail('protein_fix_none', w, '${issue.message.split('. ').first} (${wc.name})');
    } else if (!cleared && (day.weekday == DateTime.friday || day.weekday == DateTime.saturday)) {
      // R4-U6: Friday's cook-fresh dinner and Saturday's chef's night are never swapped by the Fix, so a shortfall there
      // may stay after the snacks; the screens say to add a snack by hand. The Fix must not have swapped them.
      if (last != null && last.startsWith('swap')) fail('protein_fix_not_clearing', w, 'the Fix swapped a locked Friday/Saturday dinner: $last');
    } else if (!cleared) {
      fail('protein_fix_not_clearing', w, '${issue.message.split('. ').first}; last fix: $last');
    }
  }
}

// ---------------------------------------------------------------------------------------------
// Dish-level cook-page checks (independent of the week; counted per week the dish appears in)
// ---------------------------------------------------------------------------------------------
final _tempRe = RegExp(r'(\d{2,3})\s*°\s*C?');
final _internalWord = RegExp(r'internal|inside|core|probe|thermometer|pull|centre|center|reads|reaches|temp', caseSensitive: false);

Map<String, List<String>> cookFindings(Dish d) {
  final out = <String, List<String>>{};
  void add(String rule, String msg) => (out[rule] ??= []).add(msg);
  final steps = decodeList(d.stepsJson, CookStep.fromJson);
  final card = ServiceCard.parse(d.serviceJson);
  final safety = SafetyInfo.parse(d.safetyJson);
  final done = donenessFor(d);
  final meat = const {'chicken', 'beef', 'lamb', 'fish'}.contains(d.proteinType); // shrimp: judged by colour, no probe temperature
  if (meat && done == null && d.mealType == 'dinner') add('cook_no_doneness', 'protein ${d.proteinType}, no herTargetTempC');
  if (done != null) {
    final allowed = <int>{done.herTempC};
    if (done.hisMinC != null) allowed.add(done.hisMinC!);
    if (done.hisMaxC != null) allowed.add(done.hisMaxC!);
    if (done.hisMinC != null && done.hisMaxC != null) {
      for (var t = done.hisMinC!; t <= done.hisMaxC!; t++) {
        allowed.add(t);
      }
    }
    final texts = [
      for (final s in steps) s.text,
      for (final f in card.fire) f.text,
      for (final f in card.finish) f.text,
    ];
    final tempFields = [for (final s in steps) if (s.tempC != null && s.tempC! < 95 && s.tempC! > 40) s.tempC!, for (final f in card.fire) if (f.tempC != null && f.tempC! < 95 && f.tempC! > 40) f.tempC!];
    for (final t in tempFields) {
      if (!allowed.contains(t)) add('cook_temp_disagrees', 'step tempC $t, card says ${done.text} (her ${done.herTempC})');
    }
    for (final t in texts) {
      if (!_internalWord.hasMatch(t)) continue;
      for (final m in _tempRe.allMatches(t)) {
        final v = int.parse(m.group(1)!);
        if (v < 45 || v > 85 || allowed.contains(v)) continue;
        add('cook_temp_disagrees', 'text "${t.length > 110 ? t.substring(0, 110) : t}" has $v °C, card: her ${done.herTempC}${done.hisRange == null ? '' : ', his ${done.hisRange}'}');
      }
    }
    if (safety.herTargetTempC != null && !done.text.contains('${done.herTempC}')) add('cook_temp_disagrees', 'card text lacks her temperature ${done.herTempC}');
  }
  // step quantity cards
  final raw = expandDishLines(d, compRows);
  for (final s in steps) {
    final q = stepQuantityLines(s.text, raw);
    for (final l in q) {
      final same = raw.where((r) => lineKey(r) == lineKey(l)).toList();
      final groups = {for (final r in same) (r.group ?? '').trim()};
      if (groups.length < 2 || l.qty == null) continue;
      final (u, f) = normUnit(l.unit);
      final perGroup = <String, double>{};
      for (final r in same) {
        final (ru, rf) = normUnit(r.unit);
        if (ru != u || r.qty == null) continue;
        perGroup[(r.group ?? '').trim()] = (perGroup[(r.group ?? '').trim()] ?? 0) + r.qty! * rf;
      }
      if (perGroup.length < 2) continue;
      final maxOne = perGroup.values.reduce(max);
      if (l.qty! * f > maxOne + 0.01) {
        add('cook_step_cards_sum_groups', 'step "${s.text.length > 70 ? s.text.substring(0, 70) : s.text}": ${l.name} ${(l.qty! * f).round()} $u adds groups ${perGroup.keys.toList()}');
      }
    }
  }
  // checklist
  final merged = mergeIngredientLines(raw);
  final seenKey = <String>{};
  final seenName = <String, String>{};
  for (final l in merged) {
    final k = '${lineKey(l)}|${normUnit(l.unit).$1}';
    if (!seenKey.add(k)) add('cook_checklist_duplicate', '${l.name} listed twice (${normUnit(l.unit).$1})');
    final nk = '${normName(l.name)}|${normUnit(l.unit).$1}';
    if (seenName.containsKey(nk) && seenName[nk] != lineKey(l)) add('cook_checklist_duplicate', '"${l.name}" under two ingredient ids');
    seenName[nk] = lineKey(l);
  }
  final unitsByName = <String, Set<String>>{};
  for (final l in merged) {
    if (l.qty == null) continue;
    (unitsByName[normName(l.name)] ??= {}).add(normUnit(l.unit).$1);
  }
  unitsByName.forEach((n, u) {
    if (u.length > 1) add('cook_checklist_two_units', '$n in ${u.join(' + ')}');
  });
  return out;
}

// ---------------------------------------------------------------------------------------------
// Test
// ---------------------------------------------------------------------------------------------
void runWeekInvariants({required int part, required int parts, required int minWeeks}) {
  final sw = Stopwatch()..start();
  var weekCount = 0;

  setUpAll(() async {
    planClock = () => DateTime(2026, 12, 12);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedIfEmpty(db, loader: _fileLoader);
    dishes = {for (final d in await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get()) d.id: d};
    compRows = {for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: c};
    comps = {for (final c in compRows.values) c.id: MiseComponent.fromRow(c)};
    ings = {for (final i in await db.select(db.ingredients).get()) i.id: i};
    people = await db.select(db.people).get();

    final allWeeks = await timed('generate', generateWeeks);
    final weeks = [for (var i = 0; i < allWeeks.length; i++) if (i % parts == part) allWeeks[i]];
    // ignore: avoid_print
    print('slice ${part + 1}/$parts: ${weeks.length} of ${allWeeks.length} generated weeks');
    final dishWeeks = <String, Set<String>>{};
    for (final wc in weeks) {
      weekNames.add(wc.name);
      weekGroups[wc.name] = wc.group;
      for (final id in {...wc.dinners.values}) {
        (dishWeeks[id] ??= {}).add(wc.name);
      }
      try {
        await analyzeWeek(wc);
      } catch (e, st) {
        fail('schedule_unplaced', wc.name, 'week crashed: $e\n${st.toString().split('\n').take(4).join('\n')}');
      }
      weekCount++;
    }
    // dish-level cook-page checks, counted against every simulated week the dish is cooked in
    for (final id in dishWeeks.keys) {
      cookFindings(dishes[id]!).forEach((rule, msgs) {
        for (final m in msgs) {
          for (final w in dishWeeks[id]!) {
            (hits[rule] ??= []).add(Hit(w, '${dishLabel(id)}: $m'));
            (weeksPerRule[rule] ??= {}).add(w);
          }
        }
      });
    }
    final path = Platform.environment['AUDIT_REPORT_JSON'];
    if (path != null && path.isNotEmpty) {
      File('$path.part$part.json').writeAsStringSync(jsonEncode({
        'weeks': weekCount,
        'part': part,
        'seconds': sw.elapsed.inSeconds,
        'phaseMs': phaseMs,
        'groups': {for (final g in weekGroups.values.toSet()) g: weekGroups.values.where((x) => x == g).length},
        'stats': stats,
        'rules': {
          for (final r in rules.entries)
            r.key: {
              'sev': r.value.$1,
              'title': r.value.$2,
              'hits': hits[r.key]?.length ?? 0,
              'weeks': weeksPerRule[r.key]?.length ?? 0,
              'examples': [for (final h in (hits[r.key] ?? const <Hit>[]).take(12)) '${h.week}: ${h.detail}'],
            }
        },
      }));
    }
    // ignore: avoid_print
    print('simulated $weekCount weeks in ${sw.elapsed.inSeconds}s; phases(ms) $phaseMs; stats $stats');
  });

  tearDownAll(() async {
    planClock = today;
    await db.close();
  });

  test('simulates at least $minWeeks weeks (slice ${part + 1} of $parts)', () {
    expect(weekCount, greaterThanOrEqualTo(minWeeks));
    expect(weekNames.toSet().length, weekNames.length, reason: 'week names are unique');
  });

  group('week invariants', () {
    for (final r in rules.entries) {
      test('${r.value.$1} ${r.key}: ${r.value.$2}', () {
        final h = hits[r.key] ?? const <Hit>[];
        final weeks = weeksPerRule[r.key]?.length ?? 0;
        expect(h, isEmpty,
            reason: '${h.length} hits in $weeks of $weekCount weeks. First: ${h.take(4).map((x) => '[${x.week}] ${x.detail}').join('\n  ')}');
      }, skip: knownFailing[r.key]);
    }
  });
}


/// R5-B1: the Prep header count and Next up read the same tasks. With nothing ticked Next up lists every counted task;
/// with every counted task ticked it lists none ("N of N done" and "Nothing left" agree).
void _checkNextUp(String w, String where, List<ScheduledTask> tasks) {
  final counted = countedTasks(tasks);
  final none = nextUpTasks(tasks, const {}, 'him').length + nextUpTasks(tasks, const {}, 'her').length;
  if (none != counted.length) fail('prep_header_vs_next_up', w, '$where: header counts ${counted.length} tasks, Next up lists $none');
  final ticked = {for (final t in counted) t.key: true};
  final left = [...nextUpTasks(tasks, ticked, 'him'), ...nextUpTasks(tasks, ticked, 'her')];
  if (left.isNotEmpty) fail('prep_header_vs_next_up', w, '$where: all ${counted.length} counted tasks ticked but Next up still lists ${left.map((t) => t.title).join(', ')}');
  if (summarizeSession(tasks).taskCount != counted.length) fail('prep_header_vs_next_up', w, '$where: summary count differs from countedTasks');
}

/// R5-B3: the coat / bag / trim tasks the plan makes for the dinners still to cook (this session's and the past
/// sessions') are all still there after the fitter: in this session, or ticked in an earlier one.
List<SessionTask> _proteinPrepTasks(LiveSession live, String kind, int mi, DateTime sessionDay) {
  final out = <SessionTask>[];
  for (final k in sessionKinds) {
    if (sessionKinds.indexOf(k) > sessionKinds.indexOf(kind)) continue;
    for (final t in buildSessionTasks(kind: k, sessionDay: sessionDayOf(friday, k, mi), planned: live.planned)) {
      if (t.dishId == 'component' || t.dishId == 'session' || !taskUsesProteinJar(t.task)) continue;
      final p = live.planned.where((x) => x.dishId == t.dishId && x.isDinner).firstOrNull;
      if (p == null || DateTime(p.day.year, p.day.month, p.day.day).isBefore(sessionDay)) continue;
      out.add(t);
    }
  }
  return out;
}

void _checkFitKeepsProteinPrep(String w, LiveSession live, String kind, int mi, DateTime sessionDay, Set<String> alreadyDone) {
  final inSession = {for (final t in live.result.tasks) t.key};
  bool present(SessionTask t) => inSession.contains(t.key) || alreadyDone.contains(t.key);
  final expected = _proteinPrepTasks(live, kind, mi, sessionDay);
  for (final t in expected) {
    if (!present(t)) fail('dinner_lost_protein_prep', w, '${t.dishId}: "${t.task.title}" is neither in the session nor done; too much: ${live.tooMuch.map((m) => m.name).join(', ')}');
  }
  // no marinade / rub jar whose every consumer task was removed
  for (final b in live.list.forSession(kind)) {
    if (b.atThaw || b.frozen || (b.role != 'marinade' && b.role != 'rub')) continue;
    final users = {for (final p in live.planned) if (p.componentIds.contains(b.componentId)) p.dishId};
    final mine = [for (final t in expected) if (users.contains(t.dishId)) t];
    if (mine.isNotEmpty && !mine.any(present)) fail('jar_without_consumer_task', w, '"${b.name}" is made in ${b.session} but every task that uses it was removed');
  }
}

/// R7-U1 (mirror of jar_without_consumer_task): every component a dinner still to cook pulls is made in some session that
/// is not after that dinner, or is in stock, or is flagged.
Future<void> _checkDinnerComponents(String w, LiveSession live, DateTime sessionDay, Set<String> alreadyDone) async {
  final jars = await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false) & t.status.equals('active'))).get();
  for (final p in live.planned) {
    if (!p.isDinner || DateTime(p.day.year, p.day.month, p.day.day).isBefore(sessionDay)) continue;
    final di = dayIndex(friday, p.day);
    for (final c in p.componentIds) {
      if (comps[c] == null) continue;
      final made = live.list.batches.any((b) => b.componentId == c && !b.atThaw && b.firstNeedDay <= di && b.lastNeedDay >= di);
      final atThaw = live.list.batches.any((b) => b.componentId == c && b.atThaw);
      final flagged = live.list.flags.any((f) => f.componentId == c);
      final inStock = jars.any((j) => j.componentId == c && j.qtyLeft > 0);
      final done = alreadyDone.any((k) => k.contains(c));
      if (!made && !atThaw && !flagged && !inStock && !done) {
        fail('dinner_component_missing', w, '${p.name}: needs $c, no session makes it, none in stock; too much: ${live.tooMuch.map((m) => m.name).join(', ')}');
      }
    }
  }
}

/// Keys of the sauce tasks of [live] that are marinade / rub jars of a coating task that is in the session: the fitter
/// may not drop them (R5-B3), so they do not count as "sauce work that could have gone".
Set<String> _pinnedJarTaskKeys(LiveSession live, String kind, int mi, DateTime sessionDay) {
  final inSession = {for (final t in live.result.tasks) t.key};
  final consumers = [for (final t in _proteinPrepTasks(live, kind, mi, sessionDay)) if (inSession.contains(t.key)) t.dishId];
  final ids = {for (final p in live.planned) if (consumers.contains(p.dishId)) ...p.componentIds};
  final at = sessionKinds.indexOf(kind);
  final nextDay = at + 1 < sessionKinds.length ? dayIndex(friday, sessionDayOf(friday, sessionKinds[at + 1], mi)) : 1 << 20;
  final dinnerComps = {for (final p in live.planned) if (p.isDinner) ...p.componentIds};
  return {
    for (final b in live.list.forSession(kind))
      if ((ids.contains(b.componentId) && (b.role == 'marinade' || b.role == 'rub')) ||
          (!b.atThaw && dinnerComps.contains(b.componentId) && b.firstNeedDay < nextDay && !live.list.batches.any((x) => x.componentId == b.componentId && x.session != kind && !x.atThaw)))
        b.taskKey
  };
}

// ---- Arabic prep text --------------------------------------------------------------------------
final _latinWord = RegExp(r'[A-Za-z]{3,}');
final _rawId = RegExp(r'\b(?:cmp|dish|ing)-[a-z0-9-]+');

void _checkArabic(String w, Map<String, BuiltSession> built, List<PlanEntry> dinners) {
  for (final k in sessionKinds) {
    for (final t in built[k]!.result.tasks) {
      final ar = t.titleAr ?? '';
      if (ar.isEmpty) {
        fail('arabic_prep_english', w, '$k: ${t.key} has no Arabic title ("${t.title}")');
      } else if (_latinWord.hasMatch(ar) || _rawId.hasMatch(ar)) {
        fail('arabic_prep_english', w, '$k: ${t.key} Arabic title "$ar" has an English word or a raw id');
      }
    }
  }
  for (final e in dinners) {
    final d = dishes[e.dishId!]!;
    final items = atThawItemsFor(
      dishId: d.id,
      proteinType: d.proteinType,
      refs: decodeList(d.componentsJson, DishComponentRef.fromJson),
      tasks: decodeList(d.prepTasksJson, PrepTask.fromJson),
      freezer: FreezerInfo.parse(d.freezerJson),
      components: comps,
      cookDay: e.day,
      ingredientNamesAr: {for (final i in ings.values) if ((i.nameAr ?? '').isNotEmpty) i.id: i.nameAr!},
    );
    for (final i in items) {
      if (i.textAr.isEmpty || _latinWord.hasMatch(i.textAr)) fail('arabic_prep_english', w, '${d.name}: at-thaw line in Arabic "${i.textAr}"');
    }
  }
}

// ---- real-life paths ---------------------------------------------------------------------------
Future<void> _loadPlan(WeekCase wc) async {
  await resetWeek();
  await setSetting(db, midweekDaySettingKey, '${wc.midweekWeekday}');
  for (final e in wc.dinners.entries) {
    await insertEntry(e.key, 'dinner', e.value);
  }
  for (final e in wc.breakfasts.entries) {
    await insertEntry(e.key, 'breakfast', e.value);
  }
}

Future<void> _tickAll(PrepRepository repo, BuiltSession s) async {
  for (final t in s.result.tasks) {
    await repo.setDone(s.row, t.key, true);
  }
}

Future<List<String>> _orphans() async {
  final entries = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get();
  final live = {for (final e in entries) if (e.status == 'planned' && e.dishId != null) '${e.dishId}|${dateOnly(e.day)}'};
  return [
    for (final b in await FreezerRepository(db).all())
      if (bagIsActive(b) && !b.emergencyBuffer && b.cookDay != null && !live.contains('${b.dishId}|${dateOnly(b.cookDay!)}'))
        '${dishes[b.dishId]?.name} cook ${_dayFmt.format(b.cookDay!)}'
  ];
}

var _rebuildChecked = 0;
var _r8Checked = 0; // R8-U2/U3 blocks run on every twelfth of the rebuild-checked weeks (the whole run has a 12 minute limit)

Future<void> _checkLivePaths(String w, WeekCase wc) async {
  final mdIdx = wc.midweekWeekday;
  // ---- A. catch-up path, buffer, top-up, plan edits after Friday prep
  await _loadPlan(wc);
  final repo = PrepRepository(db, clock: () => friday);
  final mi = await repo.midweekIndex();
  final built = <String, BuiltSession>{};
  for (final k in sessionKinds) {
    built[k] = await repo.buildAndSave(weekStart: friday, kind: k, reminders: false, now: friday.subtract(const Duration(days: 1)));
  }
  await _tickAll(repo, built['friday']!);
  final frKeys = built['friday']!.result.tasks.map((t) => t.key).toSet();
  final sat = await repo.buildAndSave(weekStart: friday, kind: 'saturday', reminders: false, now: dayOf(1));
  // Every session ends with its OWN "Label and store the jars" task (same id, own done map): it is a re-offer only
  // when Saturday has no batch of its own to label.
  const labelKey = 'component:cmp-labels';
  final satBatchTasks = sat.result.tasks.where((t) => t.key.startsWith('component:') && t.key != labelKey).length;
  for (final t in sat.result.tasks) {
    if (t.key == labelKey && satBatchTasks > 0) continue;
    if (frKeys.contains(t.key) && t.key.startsWith('component:')) fail('catchup_reoffers_done', w, 'Saturday offers "${t.title}" (${t.key}) again after a fully ticked Friday');
  }
  await _tickAll(repo, sat);
  final mid = await repo.buildAndSave(weekStart: friday, kind: 'midweek', reminders: false, now: dayOf(1));
  await _tickAll(repo, mid);
  final seen = <String, String>{};
  for (final b in await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false))).get()) {
    final key = b.id.split('-').skip(6).join('-'); // pb-<uuid: 5 parts>-<batch key>
    final k = '${b.componentId}|${b.location}|${key.split('@').last.replaceAll('~frozen', '').replaceAll(topUpSuffix, '')}|${key.endsWith(topUpSuffix)}';
    if (seen.containsKey(k)) fail('catchup_reoffers_done', w, 'two jars of ${b.name} (${b.location}) for the same batch: ${seen[k]} and ${b.id}');
    seen[k] = b.id;
  }
  // top-up: one more planned use of an already made component
  final planned = await repo.plannedForWeek(friday);
  final dinnerDish = planned.where((p) => p.isDinner && p.componentIds.isNotEmpty && isAssembly(dishes[p.dishId]!)).firstOrNull;
  if (dinnerDish != null) {
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), day: dayOf(5), slot: 'lunch', dishId: Value(dinnerDish.dishId)));
    final now = dayOf(2);
    // R8-U2: on Sunday the dinners before Sunday are over: the need is the one of the dinners still ahead
    final list = await repo.computePrepList(friday, today: now);
    final eff = effectiveNextKind(friday, mi, now)!;
    final live = await repo.liveSession(friday, eff, now: now);
    final jars = await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false) & t.status.equals('active'))).get();
    for (final b in list.batches.where((b) => !b.atThaw && !b.isTopUp)) {
      final left = jars.where((j) => j.componentId == b.componentId && j.id.endsWith('-${b.key}')).fold<double>(0, (a, j) => a + j.qtyLeft);
      final short = b.needQty - left;
      final floor = (b.unit == 'g' || b.unit == 'ml') ? 5.0 : 0.5;
      if (short > floor && short >= b.needQty * 0.1 && left > 0) {
        final offered = live.list.batches.any((x) => x.isTopUp && x.componentId == b.componentId && x.frozen == b.frozen);
        // R4-U4: a top-up the session has no room for is named on the "too much for ..." line (or moved to a later session)
        final named = live.tooMuch.any((n) => b.name.contains(n.name) || n.name.contains(b.name));
        final movedOn = live.list.moved.any((n) => b.name.contains(n.name) || n.name.contains(b.name));
        if (!offered && !named && !movedOn) fail('topup_missing', w, '${b.name}: ${left.round()} ${b.unit} made, ${b.needQty.round()} needed, no top-up offered in $eff');
      }
    }
  }
  // plan edits after prep: swap, skip, move; then cook a spare bag as the buffer dinner
  final dins = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.status.equals('planned'))).get();
  final mt = [for (final e in dins) if (dateOnly(e.day).difference(friday).inDays >= 3) e]..sort((a, b) => a.day.compareTo(b.day));
  if (mt.length >= 3) {
    final plan = PlanRepository(db);
    final a = mt[0], b = mt[1], c = mt[2];
    final dA = dishes[a.dishId!]!;
    final other = dishes.values.where((x) => x.mealType == 'dinner' && x.status == 'active' && x.proteinType == dA.proteinType && x.id != dA.id && !dins.any((e) => e.dishId == x.id)).firstOrNull;
    if (other != null) await plan.setSlot(a.day, 'dinner', other.id);
    await plan.setStatus(b.id, 'skipped');
    final cEntries = [for (final e in mt) if (e.id != a.id && e.id != b.id && e.id != c.id) e];
    if (cEntries.isNotEmpty) await plan.swapDays(c.day, cEntries.first.day, 'dinner');
    final orphans = await _orphans();
    if (orphans.isNotEmpty) fail('plan_edit_orphan_bag', w, 'bags of dinners that are gone: ${orphans.join(', ')}');
    final bags = await FreezerRepository(db).all();
    final remNow = DateTime(friday.year, friday.month, friday.day, 20);
    final backed = {
      for (final e in await (db.select(db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.status.equals('planned'))).get()) '${e.dishId}|${dateOnly(e.day)}'
    };
    for (final r in planThawReminders(bags, remNow)) {
      final bag = bags.firstWhere((x) => x.id == r.bagId);
      if (!backed.contains('${bag.dishId}|${dateOnly(bag.cookDay!)}')) fail('plan_edit_orphan_bag', w, 'thaw reminder at ${r.at} for ${bag.label}: that dinner is not planned');
    }
    // R7-B2, live path: after all the plan edits no fridge bag expires before its dinner; an early thaw is refused with a
    // warning (the bag stays frozen), and "move anyway" leaves a bag that the red chip / dinner card predicate catches.
    for (final x in await FreezerRepository(db).all()) {
      if (bagIsActive(x) && !x.emergencyBuffer && bagUseByBeforeDinner(x)) {
        fail('bag_useby_before_dinner_unwarned', w, '${x.label}: ${x.location} use-by ${x.useBy} is before its dinner ${x.cookDay} after the plan edits');
      }
    }
    final ahead = [
      for (final x in await FreezerRepository(db).all())
        if (bagIsActive(x) && !x.emergencyBuffer && x.location == 'freezer' && x.status == 'frozen' && x.cookDay != null && daysBetweenDates(friday, x.cookDay!) >= 3) x
    ]..sort((p, q) => q.cookDay!.compareTo(p.cookDay!));
    if (ahead.isNotEmpty) {
      final frepo = FreezerRepository(db);
      final target = ahead.first;
      final warn = await frepo.moveToFridge(target.id, now: friday);
      final moved = (await frepo.byId(target.id))!;
      if (thawWarning(target, friday) == null) {
        // the shelf life reaches the dinner: it simply moves
      } else if (warn == null || moved.location != 'freezer') {
        fail('bag_useby_before_dinner_unwarned', w, '${target.label}: thawed ${daysBetweenDates(friday, target.cookDay!)} days early without a warning (use-by ${moved.useBy})');
      } else {
        await frepo.moveToFridge(target.id, now: friday, anyway: true);
        final forced = (await frepo.byId(target.id))!;
        if (!bagUseByBeforeDinner(forced)) fail('bag_useby_before_dinner_unwarned', w, '${target.label}: forced early thaw (use-by ${forced.useBy}, dinner ${forced.cookDay}) is not caught by the chip / card predicate');
      }
      // put the bag back for the checks below
      await (db.update(db.freezerBags)..where((t) => t.id.equals(target.id))).write(FreezerBagsCompanion(location: const Value('freezer'), status: const Value('frozen'), useBy: Value(target.useBy)));
    }
    // buffer: cook a spare bag's dish on the skipped dinner's night
    final spare = bags.where((x) => x.emergencyBuffer && bagIsActive(x) && x.dishId != null).firstOrNull;
    if (spare != null) {
      final before = bufferCount(bags);
      await plan.setSlot(b.day, 'dinner', spare.dishId);
      await FreezerRepository(db).moveToFridge(spare.id, now: b.day.subtract(const Duration(days: 1)));
      final entry = (await (db.select(db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.day.equals(dateOnly(b.day)))).get()).single;
      await DishStatusService(db).setStatus(entry.id, 'cooked');
      final after = await FreezerRepository(db).all();
      final s2 = after.firstWhere((x) => x.id == spare.id);
      if (s2.status != 'used' || bufferCount(after) != before - 1) fail('buffer_not_consumed', w, '${dishes[spare.dishId]?.name}: buffer bag is "${s2.status}", buffer $before -> ${bufferCount(after)}');
    }
  }

  // ---- B. late start: Wednesday of the week, nothing prepped yet
  await _loadPlan(wc);
  final late = dayOf(5);
  final eff = effectiveNextKind(friday, mi, late);
  if (eff == null) {
    fail('midweek_start_batch_in_past_session', w, 'no session carries the work on Wednesday (mid-week day $mdIdx)');
  } else {
    final live = await repo.liveSession(friday, eff, now: late);
    _checkNextUp(w, 'live $eff on Wednesday', live.result.tasks);
    final lost = [
      for (final b in live.list.batches)
        if (!b.atThaw && sessionDayOf(friday, b.session, mi).isBefore(late) && !(b.session == eff && isCatchUpSession(friday, eff, mi, late))) b.name
    ];
    if (lost.isNotEmpty) fail('midweek_start_batch_in_past_session', w, '${lost.length} batch(es) stay in a past session on Wednesday: ${lost.take(3).join(', ')}');
  }

  // ---- C. a plan edit after the Friday tick: the carrying session stays inside its cap (R3-U4)
  await _loadPlan(wc);
  final repoC = PrepRepository(db, clock: () => friday);
  final friC = await repoC.buildAndSave(weekStart: friday, kind: 'friday', reminders: false, now: friday.subtract(const Duration(days: 1)));
  await _tickAll(repoC, friC);
  final plannedIds = wc.dinners.values.toSet();
  final fresh = [
    for (final d in dishes.values)
      if (d.mealType == 'dinner' && d.status == 'active' && !plannedIds.contains(d.id) && decodeList(d.componentsJson, DishComponentRef.fromJson).isNotEmpty) d
  ];
  if (fresh.length >= 2) {
    await PlanRepository(db).setSlot(dayOf(5), 'dinner', fresh[0].id);
    await insertEntry(6, 'dinner', fresh[1].id);
    final nowC = sessionDayOf(friday, 'midweek', mi);
    final effC = effectiveNextKind(friday, mi, nowC);
    if (effC != null && effC != 'friday') {
      final live = await repoC.liveSession(friday, effC, now: nowC);
      _checkNextUp(w, 'live $effC after the edit', live.result.tasks);
      _checkFitKeepsProteinPrep(w, live, effC, mi, nowC, {for (final t in friC.result.tasks) t.key});
      await _checkDinnerComponents(w, live, nowC, {for (final t in friC.result.tasks) t.key});
      final cap = midweekCapFor(live.planned, sessionDayOf(friday, 'midweek', mi));
      final over = overrunOf(effC, live.result, capMin: cap);
      final pinnedJars = _pinnedJarTaskKeys(live, effC, mi, nowC);
      if (over > 0 && live.result.tasks.any((t) => t.key.startsWith('component:') && t.key != 'component:cmp-labels' && !pinnedJars.contains(t.key.replaceAll('~rest', '')))) {
        fail('midweek_over_cap_after_edit', w, '$effC runs $over min over its cap ($cap) after a swap and an added dinner, with ${live.result.tasks.where((t) => t.key.startsWith('component:')).length} sauce tasks in it, unpinned: ${[for (final t in live.result.tasks) if (t.key.startsWith('component:') && t.key != 'component:cmp-labels' && !pinnedJars.contains(t.key.replaceAll('~rest', ''))) '${t.title} [${t.key}]'].take(4).join('; ')}');
      }
      // the banner is read from the final list: every "moved away" note names a batch that is not in the list
      final snapNames = live.list.forSession(effC).map((b) => b.name).toSet();
      for (final m in live.list.moved) {
        if (m.from == effC && m.to != effC && snapNames.contains(m.name)) fail('midweek_over_cap_after_edit', w, '"${m.name}" is said to move from $effC to ${m.to} but is still in the $effC list');
      }
    }
  }
  // ---- D. R5-U1: a plan edit after the week was built, then ONE session rebuilt: every job is in exactly one session
  // (every third week: the check rebuilds three sessions twice and the whole run has a 12 minute limit)
  if ((_rebuildChecked++) % 3 != 0) return;
  await _loadPlan(wc);
  final repoD = PrepRepository(db, clock: () => friday);
  final eve = friday.subtract(const Duration(days: 1));
  for (final k in sessionKinds) {
    await repoD.buildAndSave(weekStart: friday, kind: k, reminders: false, now: eve);
  }
  final usedD = wc.dinners.values.toSet();
  final freshD = [
    for (final d in dishes.values)
      if (d.mealType == 'dinner' && d.status == 'active' && !usedD.contains(d.id) && decodeList(d.componentsJson, DishComponentRef.fromJson).length >= 2) d
  ]..sort((a, b) => a.id.compareTo(b.id));
  final nights = wc.dinners.keys.toList()..sort();
  if (freshD.length >= 3 && nights.length >= 4) {
    for (var i = 0; i < 3; i++) {
      await PlanRepository(db).setSlot(dayOf(nights[i + 1]), 'dinner', freshD[(w.codeUnits.fold<int>(0, (a, b) => a + b) + i * 7) % freshD.length].id);
    }
    await repoD.buildAndSave(weekStart: friday, kind: 'friday', reminders: false, now: eve);
    final listD = await repoD.computePrepList(friday);
    final where = <String, List<String>>{};
    for (final k in sessionKinds) {
      final row = await repoD.sessionFor(sessionDayOf(friday, k, mi), k);
      if (row == null) continue;
      for (final t in decodeList(row.timelineJson, ScheduledTask.fromJson)) {
        if (batchKeyOfTask(t.key) != null) (where[t.key] ??= []).add(k);
      }
    }
    final expectedD = <String>{};
    for (final b in listD.batches) {
      if (b.atThaw) continue;
      expectedD.add(b.taskKey);
      final in_ = where[b.taskKey] ?? const <String>[];
      if (in_.length == 1) continue;
      if (b.frozen && in_.isEmpty && listD.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session)) continue;
      fail('job_in_exactly_one_session_after_rebuild', w, '${b.name} (${b.session}) is in ${in_.isEmpty ? 'no session' : in_.join(' and ')} after the edit and a Friday rebuild');
    }
    for (final e in where.entries) {
      if (e.value.length > 1) fail('job_in_exactly_one_session_after_rebuild', w, '${e.key} is listed in ${e.value.join(' and ')}');
      if (!expectedD.contains(e.key) && !e.key.contains('~frozen') && !e.key.endsWith(topUpSuffix)) {
        fail('job_in_exactly_one_session_after_rebuild', w, '${e.key} stays in ${e.value.join(', ')} but the plan no longer has it');
      }
    }
  }
  if ((_r8Checked++) % 12 != 0) return;
  // ---- E. R8-U3: the Friday session was fully ticked, the plan changes at 21:30 and Friday is rebuilt: its unticked jobs are in a LIVE session
  if (freshD.length >= 4 && nights.length >= 5) {
    final fridayRow = (await repoD.sessionFor(friday, 'friday'))!;
    for (final t in decodeList(fridayRow.timelineJson, ScheduledTask.fromJson)) {
      await repoD.setDone(fridayRow, t.key, true);
    }
    await PlanRepository(db).setSlot(dayOf(nights[4]), 'dinner', freshD[3].id);
    final night = DateTime(friday.year, friday.month, friday.day, 21, 30);
    await repoD.buildAndSave(weekStart: friday, kind: 'friday', reminders: false, now: night);
    final rowsE = {for (final k in sessionKinds) k: await repoD.sessionFor(sessionDayOf(friday, k, mi), k)};
    final fr = rowsE['friday']!;
    final doneE = decodeDone(fr.doneJson);
    for (final t in decodeList(fr.timelineJson, ScheduledTask.fromJson)) {
      if (!(doneE[t.key] ?? false)) fail('job_in_exactly_one_session_after_rebuild', w, '${t.key} (${t.title}) is unticked in the Friday session after Friday night (a past session)');
    }
    final listE = await repoD.computePrepList(friday, today: prepToday(night, friday, mi));
    final whereE = <String, List<String>>{};
    final tooMuchE = <String>{};
    for (final k in sessionKinds) {
      final row = rowsE[k];
      if (row == null) continue;
      for (final t in decodeList(row.timelineJson, ScheduledTask.fromJson)) {
        if (batchKeyOfTask(t.key) != null) (whereE[t.key] ??= []).add(k);
      }
      if (k != 'friday') {
        final snap = MiseSnapshot.decode(await getSetting(db, miseSettingKey(row.id)));
        tooMuchE.addAll(snap.tooMuch.map((n) => n.name));
        tooMuchE.addAll(snap.moved.map((n) => n.name));
      }
    }
    for (final b in listE.batches) {
      if (b.atThaw || (doneE[b.taskKey] ?? false)) continue;
      if (b.frozen && listE.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session)) continue;
      final in_ = whereE[b.taskKey] ?? const <String>[];
      final live = in_.where((k) => k != 'friday').toList();
      if (live.length == 1 && !in_.contains('friday')) continue;
      if (in_.isEmpty && tooMuchE.any((n) => b.name.contains(n) || n.contains(b.name))) continue; // named as "too much for the session", not lost
      fail('job_in_exactly_one_session_after_rebuild', w, '${b.name} (${b.session}) is in ${in_.isEmpty ? 'no session' : in_.join(' and ')} after Friday night, not in exactly one live session');
    }
  }
  // ---- F. R8-U2: on the mid-week day, with Sunday cooked and Friday/Saturday past, no job is offered for a dinner that is over
  {
    final midDay = sessionDayOf(friday, 'midweek', mi);
    final nowF = DateTime(midDay.year, midDay.month, midDay.day, 12);
    final all = await (db.select(db.planEntries)..where((e) => e.deleted.equals(false))).get();
    final dinnersF = all.where((e) => e.slot == 'dinner' && e.dishId != null && e.day.isBefore(midDay)).toList()..sort((a, b) => a.day.compareTo(b.day));
    if (dinnersF.isNotEmpty) await DishStatusService(db).setStatus(dinnersF.last.id, 'cooked');
    final entriesF = await (db.select(db.planEntries)..where((e) => e.deleted.equals(false))).get();
    final aheadF = {for (final e in entriesF) if (e.dishId != null && e.status == 'planned' && !dateOnly(e.day).isBefore(midDay)) e.dishId!};
    final goneF = {for (final e in entriesF) if (e.dishId != null && !aheadF.contains(e.dishId)) e.dishId!};
    if (goneF.isNotEmpty) {
      final live = await repoD.liveSession(friday, 'midweek', now: nowF);
      for (final t in live.result.tasks) {
        if (goneF.contains(t.dishId)) fail('job_for_past_or_cooked_dinner', w, '${t.title} [${t.key}] is offered on $midDay for a dinner that is over');
      }
    }
  }
}
