// Auto-plan: drafts the 7 dinners (+ breakfasts) of a Friday->Thursday prep week.
//
//   Future<List<PlanEntriesCompanion>> draftWeek(AppDatabase db, DateTime friday,
//       {Set<String> lockedIds, int seed})
//
// [lockedIds] are PlanEntry ids that must stay as they are: their slots are not
// re-drafted and their dishes count toward the week's rhythm. The result only
// holds NEW entries (fresh ids) for the open slots; the caller inserts them
// (PlanRepository.applyDraft does that and replaces the open slots).
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../../prep/prep_constants.dart' show weeknightMaxActiveMin, weeknightPreferredActiveMin;
import '../../prep/prep_list.dart' show isAssembly;
import '../../../core/data/settings_repo.dart';
import 'breakfast_rules.dart';
import 'calorie_mode.dart';
import 'household_rules.dart' show weeknightTargetActiveMin;
import 'plates.dart';
import 'protein_fix.dart';
import 'fridge_life.dart';
import 'house_sauces.dart';
import 'household_rules.dart';

/// Settings key written by the TRAIN worker: {"swimDays":[1..7],"gymDays":[],"homeDays":[]}.
const trainScheduleKey = 'train.schedule';

Future<List<int>> readSwimDays(AppDatabase db) async {
  final row = await (db.select(db.settings)..where((t) => t.key.equals(trainScheduleKey))).getSingleOrNull();
  if (row == null) return const [];
  try {
    final j = jsonDecode(row.value);
    if (j is Map && j['swimDays'] is List) {
      return [for (final v in j['swimDays'] as List) if (v is num) v.toInt()];
    }
  } catch (_) {}
  return const [];
}

/// The planner's clock (today at 00:00). Days of the planning week before it are PAST: they are never
/// drafted, replaced or counted as open slots. Tests set this to a fixed date.
DateTime Function() planClock = today;

/// Days of the Friday->Thursday week starting [friday] that are before [now].
Set<DateTime> pastDaysOf(DateTime friday, DateTime now) {
  final n = dateOnly(now);
  return {
    for (var i = 0; i < 7; i++)
      if (DateTime(friday.year, friday.month, friday.day + i).isBefore(n)) DateTime(friday.year, friday.month, friday.day + i)
  };
}

/// The protein slots of the weekly rhythm (3 chicken, 2 red, 1 fish, 1 shrimp/seafood).
enum ProteinNeed { chicken, red, fish, shrimp, any }

/// The week's rhythm as one entry per dinner.
const rhythmNeeds = [
  ProteinNeed.chicken, ProteinNeed.chicken, ProteinNeed.chicken,
  ProteinNeed.red, ProteinNeed.red,
  ProteinNeed.fish,
  ProteinNeed.shrimp,
];

/// Shrinks the rhythm [need] to [openDays] open dinners. Chicken (the most flexible) goes first, then
/// red meat; the single fish and seafood nights are kept longest.
List<ProteinNeed> trimNeeds(List<ProteinNeed> need, int openDays) {
  const dropOrder = [
    ProteinNeed.chicken, ProteinNeed.red, ProteinNeed.chicken, ProteinNeed.red, ProteinNeed.chicken,
    ProteinNeed.shrimp, ProteinNeed.fish, ProteinNeed.any,
  ];
  final out = [...need];
  while (out.length > max(0, openDays)) {
    var dropped = false;
    for (final n in dropOrder) {
      if (out.remove(n)) {
        dropped = true;
        break;
      }
    }
    if (!dropped) out.removeLast();
  }
  return out;
}

/// Grouper / emperor: at most one per week.
/// The `variant:<slug>` tag of a near-duplicate dish (two versions of one idea), or null. The
/// planner never puts two dishes of one variant group in the same week; the library lists both.
String? variantOf(Dish d) {
  for (final t in decodeStrings(d.tagsJson)) {
    if (t.startsWith('variant:')) return t;
  }
  return null;
}

bool isLimitedFish(Dish d) => _limited.hasMatch(d.name);

/// Does [d] fill the rhythm slot [n]?
bool needMatches(Dish d, ProteinNeed n) {
  final t = d.proteinType;
  switch (n) {
    case ProteinNeed.chicken:
      return t == 'chicken';
    case ProteinNeed.red:
      return t == 'beef' || t == 'lamb';
    case ProteinNeed.fish:
      return t == 'fish';
    case ProteinNeed.shrimp:
      return t == 'shrimp' || t == 'seafood';
    case ProteinNeed.any:
      return true;
  }
}

/// Which rhythm slot [d] fills (`any` when its protein is not part of the rhythm).
ProteinNeed needOfDish(Dish d) {
  final t = d.proteinType;
  if (t == 'chicken') return ProteinNeed.chicken;
  if (t == 'beef' || t == 'lamb') return ProteinNeed.red;
  if (t == 'fish') return ProteinNeed.fish;
  if (t == 'shrimp' || t == 'seafood') return ProteinNeed.shrimp;
  return ProteinNeed.any;
}

final _limited = RegExp(r'grouper|emperor|hamour|وقار|شعور', caseSensitive: false);

/// Pure planner input so the choice logic is testable without a database.
class DraftInput {
  final DateTime friday;
  final List<Dish> dinners; // eligible candidates (already filtered for exclusions)
  final List<Dish> breakfasts;
  final Map<String, double> avgStars;
  final Map<String, int> verdictScore; // keep +1, tweak -1 sum
  final Set<String> recentIds; // cooked/planned in the last 2 weeks
  /// Dishes planned in the week right before this one: never repeated while another dish can take the day (R2-U17).
  final Set<String> lastWeekIds;
  final Map<DateTime, String> lockedDinnerDish; // day -> dishId for locked dinners
  final Set<DateTime> lockedBreakfastDays;
  final List<int> swimDays;
  final Set<DateTime> lockedCarbDays;

  /// House sauces of the week (component ids) and, per candidate dinner, the component ids it
  /// uses. Dishes using house components get a small preference.
  final Set<String> houseIds;
  final Map<String, List<String>> dishComponents;

  /// Breakfast ids that already have a rating (everything else is "never tried") and how many
  /// never-tried breakfasts this week may include.
  final Set<String> triedBreakfastIds;
  final int newBreakfastBudget;

  /// Daily kcal cap on breakfast + dinner, per person (his and her planned-meal budgets).
  /// Null = no cap. [lockedBreakfasts] are the dishes of breakfasts the user locked, so their
  /// day's dinner is sized against them.
  final MealCaps? caps;
  final Map<DateTime, Dish> lockedBreakfasts;

  /// Protein each person should get from breakfast + dinner (their daily minimum minus the
  /// snack's share). Null = no preference.
  final MealCaps? proteinFloors;

  /// How many different breakfasts alternate over the week (2 by default; the swipe deck can use 3).
  final int breakfastsPerWeek;

  /// Most `want_to_try` dinners in the week (Draft: 1; the swipe deck passes its new-dish budget).
  final int maxWantToTry;

  /// Frozen unclaimed bags already in stock (dishId -> count), preferred by stock-first scoring.
  final Map<String, int> stockedBags;

  /// Most rich dinners (see calorie_mode.dart) in the week; null = no limit (the strict calorie mode).
  final int? maxRichDinners;
  const DraftInput({
    required this.friday,
    required this.dinners,
    this.breakfasts = const [],
    this.avgStars = const {},
    this.verdictScore = const {},
    this.recentIds = const {},
    this.lastWeekIds = const {},
    this.lockedDinnerDish = const {},
    this.lockedBreakfastDays = const {},
    this.swimDays = const [],
    this.lockedCarbDays = const {},
    this.houseIds = const {},
    this.dishComponents = const {},
    this.triedBreakfastIds = const {},
    this.newBreakfastBudget = 1,
    this.caps,
    this.lockedBreakfasts = const {},
    this.proteinFloors,
    this.breakfastsPerWeek = 2,
    this.maxWantToTry = 1,
    this.stockedBags = const {},
    this.maxRichDinners,
  });

  /// The same input with another candidate pool (used by the swipe deck to plan only what was picked).
  DraftInput withPools({
    required List<Dish> dinners,
    required List<Dish> breakfasts,
    int? breakfastsPerWeek,
    int? newBreakfastBudget,
    int? maxWantToTry,
    int? maxRichDinners,
    Map<DateTime, String>? lockedDinnerDish,
    Set<DateTime>? lockedBreakfastDays,
    Map<DateTime, Dish>? lockedBreakfasts,
  }) =>
      DraftInput(
        friday: friday,
        dinners: dinners,
        breakfasts: breakfasts,
        avgStars: avgStars,
        verdictScore: verdictScore,
        recentIds: recentIds,
        lastWeekIds: lastWeekIds,
        lockedDinnerDish: lockedDinnerDish ?? this.lockedDinnerDish,
        lockedBreakfastDays: lockedBreakfastDays ?? this.lockedBreakfastDays,
        swimDays: swimDays,
        lockedCarbDays: lockedCarbDays,
        houseIds: houseIds,
        dishComponents: dishComponents,
        triedBreakfastIds: triedBreakfastIds,
        newBreakfastBudget: newBreakfastBudget ?? this.newBreakfastBudget,
        caps: caps,
        lockedBreakfasts: lockedBreakfasts ?? this.lockedBreakfasts,
        proteinFloors: proteinFloors,
        breakfastsPerWeek: breakfastsPerWeek ?? this.breakfastsPerWeek,
        maxWantToTry: maxWantToTry ?? this.maxWantToTry,
        stockedBags: stockedBags,
        maxRichDinners: maxRichDinners ?? this.maxRichDinners,
      );
}

/// How much the planner likes [d] (before the day bonus and the random jitter): status, ratings,
/// verdicts and house-sauce fit, plus the Friday/Saturday day bonuses when [day] is given.
double dinnerScore(DraftInput inp, Dish d, [DateTime? day]) {
  var s = switch (d.status) { 'keep' => 1.0, 'tweak' => -0.3, 'want_to_try' => 0.25, _ => 0.0 };
  final avg = inp.avgStars[d.id];
  if (avg != null) s += (avg - 3) * 0.4;
  s += (inp.verdictScore[d.id] ?? 0) * 0.15;
  if ((inp.stockedBags[d.id] ?? 0) > 0) s += 0.8;
  if (day != null) {
    if (day.weekday == DateTime.friday && cooksItself(d)) s += 2;
    if (day.weekday == DateTime.saturday && d.difficulty != 'easy') s += 0.8;
    if (day.weekday == DateTime.saturday && (d.proteinType == 'beef' || d.proteinType == 'lamb')) s += 0.4;
    if (day.weekday != DateTime.friday && day.weekday != DateTime.saturday && (d.activeMin ?? 99) <= weeknightPreferredActiveMin) {
      s += 0.25;
      if ((d.activeMin ?? 99) <= weeknightTargetActiveMin) s += 0.25; // 5-10 min on the stove
    }
  }
  s += houseBonus(inp.dishComponents[d.id] ?? const [], inp.houseIds);
  return s;
}

class DraftResult {
  /// day -> dish id for open dinner slots.
  final Map<DateTime, String> dinners;
  final Map<DateTime, String> breakfasts;
  final Set<DateTime> carbDays;
  const DraftResult(this.dinners, this.breakfasts, this.carbDays);
}

/// Deterministic for the same input + seed.
DraftResult chooseWeek(DraftInput inp, {int seed = 0}) {
  final rng = Random(seed);
  final days = [for (var i = 0; i < 7; i++) DateTime(inp.friday.year, inp.friday.month, inp.friday.day + i)];
  final dishById = {for (final d in inp.dinners) d.id: d};
  final open = days.where((d) => !inp.lockedDinnerDish.containsKey(d)).toList();

  // rhythm needs minus what locked dinners already cover
  final need = <ProteinNeed>[
    ..._rep(ProteinNeed.chicken, 3),
    ..._rep(ProteinNeed.red, 2),
    ProteinNeed.fish,
    ProteinNeed.shrimp,
  ];
  var limitedUsed = 0;
  var wantUsed = 0;
  var richUsed = 0;
  final usedIds = <String>{};
  final usedVariants = <String>{};
  for (final id in inp.lockedDinnerDish.values) {
    usedIds.add(id);
    final d = dishById[id];
    if (d == null) continue;
    final lv = variantOf(d);
    if (lv != null) usedVariants.add(lv);
    final n = needOfDish(d);
    need.remove(n);
    if (_limited.hasMatch(d.name)) limitedUsed++;
    if (d.status == 'want_to_try') wantUsed++;
    if (isRichDinner(d)) richUsed++;
  }
  // fewer open dinners than rhythm slots (past days, locked days): shrink the rhythm to fit
  final trimmed = trimNeeds(need, open.length);
  need
    ..clear()
    ..addAll(trimmed);

  // ---- breakfasts: office Sun-Thu, home Fri/Sat, rotating -----------------------
  final breakfasts = <DateTime, String>{};
  final brng = Random(seed + 7919);
  final v2 = inp.breakfasts.where(isBreakfastV2).toList();
  if (v2.isNotEmpty) {
    // New-style breakfasts: two batches alternate by day, so no breakfast is on two days in a row.
    // Never-tried ones are limited by the novelty budget; liked ones come first.
    double bscore(Dish d) {
      var s = switch (d.status) { 'keep' => 1.0, 'tweak' => -0.3, _ => 0.0 };
      final avg = inp.avgStars[d.id];
      if (avg != null) s += (avg - 3) * 0.4;
      s += (inp.verdictScore[d.id] ?? 0) * 0.15;
      return s + brng.nextDouble() * 0.6;
    }

    final ranked = [...v2]..sort((a, b) => a.id.compareTo(b.id));
    final sc = {for (final d in ranked) d.id: bscore(d)};
    ranked.sort((a, b) => sc[b.id]!.compareTo(sc[a.id]!));
    bool isOffice(Dish d) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).contains('office');
    final officePool = ranked.where(isOffice).toList();
    var fresh = 0;
    // The week always wants two alternating breakfasts. While fewer than two have been tried
    // (the first weeks), new ones may fill the gap, so no breakfast runs all seven days.
    final triedAvail = ranked.where((d) => inp.triedBreakfastIds.contains(d.id)).length;
    final budget = max(inp.newBreakfastBudget, inp.breakfastsPerWeek - triedAvail);
    // Takes up to [count] dishes from [pool] (already ranked). Never-tried ones draw on the shared
    // novelty budget, but the pool's first dish is always taken so every pool gets one.
    List<Dish> pickFrom(List<Dish> pool, int count) {
      final out = <Dish>[];
      for (final d in pool) {
        if (out.length >= count) break;
        final isNew = !inp.triedBreakfastIds.contains(d.id);
        if (isNew && fresh >= budget && out.isNotEmpty) continue;
        if (isNew) fresh++;
        out.add(d);
      }
      if (out.isEmpty && pool.isNotEmpty) out.add(pool.first);
      return out;
    }

    if (officePool.isEmpty) {
      // No office tags anywhere: the same two batches alternate over every day.
      final picked = <Dish>[];
      for (final d in ranked) {
        if (picked.length >= inp.breakfastsPerWeek) break;
        final isNew = !inp.triedBreakfastIds.contains(d.id);
        if (isNew && fresh >= budget) continue;
        if (isNew) fresh++;
        picked.add(d);
      }
      if (picked.isEmpty) picked.add(ranked.first);
      var k = 0;
      for (final day in days) {
        if (inp.lockedBreakfastDays.contains(day)) continue;
        breakfasts[day] = picked[k % picked.length].id;
        k++;
      }
    } else {
      // Office dishes carry the Sun-Thu workdays; Fri/Sat take dishes that are not office-only
      // (home dishes), falling back to the office pool when there are none.
      final officePicked = pickFrom(officePool, inp.breakfastsPerWeek);
      final homePool = ranked.where((d) => !isOffice(d)).toList();
      final homePicked = homePool.isEmpty ? officePicked : pickFrom(homePool, 2);
      var wk = 0, hk = 0; // by position in the week, so a locked day does not break the alternation
      for (final day in days) {
        final workday = day.weekday != DateTime.friday && day.weekday != DateTime.saturday;
        final idx = workday ? wk++ : hk++;
        if (inp.lockedBreakfastDays.contains(day)) continue;
        final pool = workday ? officePicked : homePicked;
        breakfasts[day] = pool[idx % pool.length].id;
      }
    }
  } else if (inp.breakfasts.isNotEmpty) {
    bool tag(Dish d, String t) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).contains(t);
    final used = <String>{};
    for (final day in days) {
      if (inp.lockedBreakfastDays.contains(day)) continue;
      final office = day.weekday != DateTime.friday && day.weekday != DateTime.saturday;
      final want = office ? 'office' : 'home';
      final pool = [...inp.breakfasts]..sort((a, b) => a.id.compareTo(b.id));
      pool.shuffle(brng);
      final other = office ? 'home' : 'office';
      bool fresh(Dish d) => !used.contains(d.id);
      Dish? first(bool Function(Dish) test) {
        for (final d in pool) {
          if (test(d)) return d;
        }
        return null;
      }

      final pick = first((d) => tag(d, want) && fresh(d)) ??
          first((d) => !tag(d, other) && fresh(d)) ??
          first((d) => tag(d, want)) ??
          first((d) => !tag(d, other)) ??
          first(fresh) ??
          pool.first;
      used.add(pick.id);
      if (used.length >= pool.length) used.clear();
      breakfasts[day] = pick.id;
    }
  }
  // class per open day: Sat = chef's night (red first), Fri = fish/chicken (cooks itself)
  final assign = <DateTime, ProteinNeed>{};
  final order = [...open]..sort((a, b) {
      int rank(DateTime x) => x.weekday == DateTime.saturday ? 0 : (x.weekday == DateTime.friday ? 1 : 2);
      return rank(a).compareTo(rank(b)) != 0 ? rank(a).compareTo(rank(b)) : a.compareTo(b);
    });
  final remaining = [...need];
  // A protein class only goes on a day where some candidate dish may be cooked (fridge-only dishes have a
  // window, R2-S8); a class that fits no later open day must take this one.
  bool classFits(ProteinNeed n, DateTime day) => inp.dinners.any((d) => needMatches(d, n) && fridgeLifeOk(d, day, inp.friday));
  ProteinNeed? pickFrom(List<ProteinNeed> prefs, DateTime day) {
    for (final p in prefs) {
      if (remaining.contains(p) && classFits(p, day)) {
        remaining.remove(p);
        return p;
      }
    }
    return null;
  }

  final prevClass = <DateTime, ProteinNeed>{};
  for (final day in order) {
    ProteinNeed? c;
    if (day.weekday == DateTime.saturday) {
      c = pickFrom([ProteinNeed.red, ProteinNeed.fish, ProteinNeed.shrimp, ProteinNeed.chicken], day);
    } else if (day.weekday == DateTime.friday) {
      c = pickFrom([ProteinNeed.fish, ProteinNeed.chicken, ProteinNeed.shrimp, ProteinNeed.red], day);
    } else {
      // weeknight: avoid the same class as the previous day when possible
      final before = addDays(day, -1);
      final last = assign[DateTime(before.year, before.month, before.day)] ?? prevClass[before];
      final laterDays = open.where((o) => o.isAfter(day) && o.weekday != DateTime.friday && o.weekday != DateTime.saturday);
      final fitting = remaining.toSet().where((o) => classFits(o, day)).toList();
      // a class that fits no later weeknight must take this day
      final urgent = fitting.where((o) => !laterDays.any((l) => classFits(o, l))).toList();
      final opts = (urgent.isNotEmpty ? urgent : fitting)..shuffle(rng);
      final different = opts.where((o) => o != last).toList();
      final pick = (different.isNotEmpty ? different : opts);
      if (pick.isNotEmpty) {
        c = pick.first;
        remaining.remove(c);
      }
    }
    assign[day] = c ?? ProteinNeed.any;
  }

  double score(Dish d, DateTime day) => dinnerScore(inp, d, day) + rng.nextDouble() * 0.6;

  bool dayOk(Dish d, DateTime day) {
    if (day.weekday == DateTime.saturday || day.weekday == DateTime.friday) return true;
    return d.difficulty == 'easy' && (d.activeMin ?? 0) <= weeknightMaxActiveMin;
  }

  final bfById = {for (final d in inp.breakfasts) d.id: d};
  // What the day's breakfast leaves for dinner under the daily caps, in kcal per portion
  // (dinner: his plate two portions, hers one).
  double? dinnerRoom(DateTime day) {
    final caps = inp.caps;
    if (caps == null) return null;
    final b = inp.lockedBreakfasts[day] ?? bfById[breakfasts[day]];
    final himB = b == null ? 0.0 : himPlate(b).kcal;
    final herB = b == null || isHimOnly(b) ? 0.0 : herPlate(b).kcal;
    return min((caps.him - himB) / 2, caps.her - herB);
  }

  // Protein per portion the day's dinner should bring so both reach their floor
  // (his plate two portions, hers one).
  double? proteinNeed(DateTime day) {
    final f = inp.proteinFloors;
    if (f == null) return null;
    final b = inp.lockedBreakfasts[day] ?? bfById[breakfasts[day]];
    final himB = b == null ? 0.0 : himPlate(b).proteinG;
    final herB = b == null || isHimOnly(b) ? 0.0 : herPlate(b).proteinG;
    return max((f.him - himB) / 2, f.her - herB);
  }

  var allowLastWeek = false; // second round: only when no other dish can take the day
  var allowRich = false; // past the rich-dinner limit: only when the day's protein class has nothing else
  Dish? best(DateTime day, ProteinNeed n,
      {required bool strictDay, required bool strictRecent, bool strictCap = false, bool strictProtein = false, bool lightest = false}) {
    Dish? top;
    var topScore = -1e9;
    final room = strictCap ? dinnerRoom(day) : null;
    final need = strictProtein ? proteinNeed(day) : null;
    for (final d in inp.dinners) {
      if (usedIds.contains(d.id)) continue;
      final v = variantOf(d);
      if (v != null && usedVariants.contains(v)) continue;
      if (room != null && (d.kcalPerPortion ?? 0) > room) continue;
      if (need != null && (d.proteinPerPortion ?? 0) < need) continue;
      if (!needMatches(d, n)) continue;
      if (!fridgeLifeOk(d, day, inp.friday)) continue; // fridge-only dishes only inside their life (R2-S8)
      if (strictDay && !dayOk(d, day)) continue;
      if (strictRecent && inp.recentIds.contains(d.id)) continue;
      if (!allowLastWeek && inp.lastWeekIds.contains(d.id)) continue;
      if (d.status == 'want_to_try' && wantUsed >= inp.maxWantToTry) continue;
      if (_limited.hasMatch(d.name) && limitedUsed >= 1) continue;
      final maxRich = inp.maxRichDinners;
      if (!allowRich && maxRich != null && richUsed >= maxRich && isRichDinner(d)) continue;
      final sc = lightest ? -(d.kcalPerPortion ?? 0) : score(d, day);
      if (sc > topScore) {
        topScore = sc;
        top = d;
      }
    }
    return top;
  }

  final dinners = <DateTime, String>{};
  for (final day in order) {
    final n = assign[day]!;
    // The day's protein class within the daily calorie cap, reaching both protein floors;
    // then within the cap only; when no dish of that class fits the cap, the lightest one of
    // the class (the protein rhythm and the weeknight time limit come before the cap).
    Dish? classChain() =>
        best(day, n, strictDay: true, strictRecent: true, strictCap: true, strictProtein: true) ??
        best(day, n, strictDay: true, strictRecent: false, strictCap: true, strictProtein: true) ??
        best(day, n, strictDay: true, strictRecent: true, strictCap: true) ??
        best(day, n, strictDay: true, strictRecent: false, strictCap: true) ??
        (inp.caps != null ? best(day, n, strictDay: true, strictRecent: false, lightest: true) : null) ??
        best(day, n, strictDay: true, strictRecent: true) ??
        best(day, n, strictDay: true, strictRecent: false);
    Dish? anyChain() =>
        best(day, ProteinNeed.any, strictDay: true, strictRecent: true) ??
        best(day, ProteinNeed.any, strictDay: true, strictRecent: false) ??
        best(day, ProteinNeed.any, strictDay: false, strictRecent: false);
    // Last week's dish comes back only when nothing else fits, but the day's protein class comes before a
    // different class: the week's rhythm (3 chicken / 2 red / 2 seafood) outranks last week's dish (R3-A3).
    Dish? pick;
    for (final chain in [classChain, anyChain]) {
      for (final rich in [false, true]) {
        for (final late in [false, true]) {
          allowRich = rich;
          allowLastWeek = late;
          pick = chain();
          if (pick != null) break;
        }
        if (pick != null) break;
      }
      if (pick != null) break;
    }
    allowRich = false;
    allowLastWeek = false;
    if (pick == null) continue;
    usedIds.add(pick.id);
    final pv = variantOf(pick);
    if (pv != null) usedVariants.add(pv);
    if (pick.status == 'want_to_try') wantUsed++;
    if (_limited.hasMatch(pick.name)) limitedUsed++;
    if (isRichDinner(pick)) richUsed++;
    dinners[day] = pick.id;
  }

  return DraftResult(dinners, breakfasts, pickCarbDays(inp, dinners));
}

/// Carb days: 2-3 dinners a week (locked/past ones count). With swim days: on/after them (up
/// to 3, at least 2); with none: 2, spread (Sat, Mon, Wed). Never more than 3 in total.
/// Picked among the newly chosen [dinners]; locked and past ones count toward the total.
Set<DateTime> pickCarbDays(DraftInput inp, Map<DateTime, String> dinners) {
  final days = [for (var i = 0; i < 7; i++) DateTime(inp.friday.year, inp.friday.month, inp.friday.day + i)];
  final dishById = {for (final d in inp.dinners) d.id: d};
  final carb = <DateTime>{};
  {
    final all = {...inp.lockedDinnerDish.keys, ...dinners.keys};
    final lockedCarb = {for (final d in inp.lockedCarbDays) if (days.contains(d)) d};
    bool free(DateTime d) => dinners.containsKey(d) && !lockedCarb.contains(d);
    String? dishOf(DateTime d) => dinners[d] ?? inp.lockedDinnerDish[d];
    bool hasSide(DateTime d) {
      final x = dishById[dishOf(d)];
      return x != null && (x.carbSide?.trim().isNotEmpty ?? false);
    }

    int swimRank(DateTime d) => inp.swimDays.contains(d.weekday) ? 0 : 1;
    final swimCand = <DateTime>[];
    if (inp.swimDays.isNotEmpty) {
      for (final d in days) {
        if (!all.contains(d)) continue;
        final prev = d.weekday == 1 ? 7 : d.weekday - 1;
        if (inp.swimDays.contains(d.weekday) || inp.swimDays.contains(prev)) swimCand.add(d);
      }
      swimCand.sort((a, b) {
        final c = (hasSide(b) ? 1 : 0).compareTo(hasSide(a) ? 1 : 0);
        return c != 0 ? c : (swimRank(a).compareTo(swimRank(b)) != 0 ? swimRank(a).compareTo(swimRank(b)) : a.compareTo(b));
      });
    }
    final target = inp.swimDays.isEmpty ? 2 : 3;
    var room = max(0, target - lockedCarb.length);
    for (final d in swimCand) {
      if (room <= 0) break;
      if (free(d)) {
        carb.add(d);
        room--;
      }
    }
    // top up to at least 2 in total with spread days
    var total = lockedCarb.length + carb.length;
    if (total < 2) {
      final spread = [
        for (final wd in const [DateTime.saturday, DateTime.monday, DateTime.wednesday])
          ...days.where((d) => d.weekday == wd)
      ].where((d) => free(d) && !carb.contains(d)).toList()
        ..sort((a, b) => (hasSide(b) ? 1 : 0).compareTo(hasSide(a) ? 1 : 0));
      final rest = days.where((d) => free(d) && !carb.contains(d) && !spread.contains(d)).toList();
      for (final d in [...spread, ...rest]) {
        if (total >= 2) break;
        carb.add(d);
        total++;
      }
    }
  }
  return carb;
}

List<ProteinNeed> _rep(ProteinNeed n, int c) => List.filled(c, n);

/// kcal kept back from each person's daily max for the day's snack(s); breakfast already
/// includes the morning coffee.
const snackReserveKcal = {'him': 200.0, 'her': 150.0};

/// A him/her pair of daily numbers for breakfast + dinner: the kcal budget (daily max minus
/// the snack reserve) or the protein floor (daily minimum minus a protein snack).
class MealCaps {
  final double him;
  final double her;
  const MealCaps({required this.him, required this.her});
}

/// Protein each person should get from breakfast + dinner: daily minimum minus one protein
/// snack. Null when neither has a minimum; a person without one needs nothing.
MealCaps? proteinFloors(Iterable<Person> people) {
  double? floor(String id) {
    final min = people.where((x) => x.id == id).firstOrNull?.proteinMinG;
    return min == null ? null : min - (snackReserveProteinG[id] ?? 15.0);
  }

  final him = floor('him'), her = floor('her');
  if (him == null && her == null) return null;
  return MealCaps(him: him ?? 0, her: her ?? 0);
}

/// Null when neither person has a kcal max; a person without one is not limited.
MealCaps? mealCaps(Iterable<Person> people) {
  double? cap(String id) {
    final p = people.where((x) => x.id == id).firstOrNull;
    final max = p?.kcalMax;
    return max == null ? null : max - (snackReserveKcal[id] ?? 150.0);
  }

  final him = cap('him'), her = cap('her');
  if (him == null && her == null) return null;
  return MealCaps(him: him ?? double.infinity, her: her ?? double.infinity);
}

/// Everything the planner reads from the database for one week, so Draft and the swipe deck
/// share the same data and rules. [input] holds the FULL candidate pools.
class DraftContext {
  final DateTime friday;
  final DraftInput input;
  final List<Dish> dishes;
  final List<Person> people;

  /// Dishes that were cooked or rated at least once; every other dinner is "new".
  final Set<String> triedDishIds;

  /// How many never-cooked dinners the swipe deck may show per week.
  final int newDinnerBudget;

  /// Ids of the library dishes the household may eat (status ok and no blocking rule).
  final Set<String> allowedIds;
  const DraftContext({
    this.allowedIds = const {},
    required this.friday,
    required this.input,
    required this.dishes,
    required this.people,
    required this.triedDishIds,
    this.newDinnerBudget = 2,
  });
}

/// Reads the dishes, ratings, plan and settings and builds the planner input. Entries in
/// [lockedIds] keep their slots. With [persistHouseSet] false, a missing house sauce set is
/// computed for scoring but not saved (the swipe deck saves it from the chosen dinners).
Future<DraftContext> loadDraftContext(
  AppDatabase db,
  DateTime friday, {
  Set<String> lockedIds = const {},
  bool persistHouseSet = true,
  DateTime? today,
}) async {
  final fri = dateOnly(friday);
  final past = pastDaysOf(fri, today ?? planClock());
  final end = addDays(fri, 7);
  final dishes = await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get();
  final ings = {for (final i in await (db.select(db.ingredients)..where((t) => t.deleted.equals(false))).get()) i.id: i};
  final comps = {for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: c};
  final people = await (db.select(db.people)..where((t) => t.deleted.equals(false))).get();
  final ratings = await (db.select(db.ratings)..where((t) => t.deleted.equals(false))).get();
  final entries = await (db.select(db.planEntries)..where((t) => t.deleted.equals(false))).get();
  const okStatus = {'active', 'keep', 'tweak', 'want_to_try'};

  bool allowed(Dish d) =>
      okStatus.contains(d.status) && !hasBlock(checkDish(d, people: people, ingredients: ings, components: comps));
  final dinners = dishes.where((d) => d.mealType == 'dinner' && allowed(d)).toList();
  final appliances = parseAppliances(await getSetting(db, appliancesKey));
  final limitEggs = (await getSetting(db, herEggsKey) ?? 'limit') == 'limit';
  final breakfastPool = dishes.where((d) => d.mealType == 'breakfast' && allowed(d)).toList();
  var breakfasts = allowedBreakfasts(breakfastPool, appliances: appliances, limitEggs: limitEggs);
  // With no egg-free breakfast available at all, plan the egg ones rather than none;
  // the planner's breakfast flags then show "egg on her plate".
  if (breakfasts.isEmpty && limitEggs) {
    breakfasts = allowedBreakfasts(breakfastPool, appliances: appliances, limitEggs: false);
  }

  final stars = <String, List<int>>{};
  final verdicts = <String, int>{};
  for (final r in ratings) {
    if (r.stars != null) (stars[r.dishId] ??= []).add(r.stars!);
    verdicts[r.dishId] = (verdicts[r.dishId] ?? 0) + (switch (r.verdict) { 'keep' || 'again' => 1, 'tweak' => -1, 'drop' => -3, 'no' || 'weird' => -2, _ => 0 });
  }
  final recentFrom = addDays(fri, -14);
  final recent = <String>{
    for (final e in entries)
      if (e.dishId != null && !e.day.isBefore(recentFrom) && e.day.isBefore(fri) && e.status != 'skipped') e.dishId!
  };

  final lastWeek = <String>{
    for (final e in entries)
      if (e.dishId != null && e.slot == 'dinner' && !e.day.isBefore(addDays(fri, -7)) && e.day.isBefore(fri) && e.status != 'skipped') e.dishId!
  };

  final lockedDinner = <DateTime, String>{};
  final lockedBreakfast = <DateTime>{};
  final lockedBreakfastDish = <DateTime, Dish>{};
  final lockedCarb = <DateTime>{};
  for (final e in entries) {
    if (e.day.isBefore(fri) || !e.day.isBefore(end)) continue;
    final d = dateOnly(e.day);
    // entries of past days always stay as they are
    if (!lockedIds.contains(e.id) && !past.contains(d)) continue;
    if (e.slot == 'dinner') {
      if (e.dishId != null) lockedDinner[d] = e.dishId!;
      if (e.carbDay) lockedCarb.add(d);
    } else if (e.slot == 'breakfast') {
      lockedBreakfast.add(d);
      final b = dishes.where((x) => x.id == e.dishId).firstOrNull;
      if (b != null) lockedBreakfastDish[d] = b;
    }
  }
  // a locked dinner without a dish still blocks its slot: reserve it with a free-text marker
  for (final e in entries) {
    if (lockedIds.contains(e.id) && e.slot == 'dinner' && e.dishId == null && !e.day.isBefore(fri) && e.day.isBefore(end)) {
      lockedDinner.putIfAbsent(dateOnly(e.day), () => '');
    }
  }
  // a past day is closed even when it holds nothing: no dinner or breakfast is drafted for it
  for (final d in past) {
    lockedDinner.putIfAbsent(d, () => '');
    lockedBreakfast.add(d);
  }
  final swim = await readSwimDays(db);

  // House sauces: keep the week's set when it exists, else pick the one that covers the most
  // candidate assembly dinners (and remember it so the planner shows it).
  final dishComps = <String, List<String>>{
    for (final d in dinners)
      if (isAssembly(d)) d.id: [for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson)) r.componentId],
  };
  var house = await readHouseSet(db, fri);
  // An empty saved set (every sauce removed) counts as not chosen: drafting suggests a new one.
  if ((house == null || house.isEmpty) && dishComps.isNotEmpty) {
    house = pickHouseSet(
      dishes: [for (final e in dishComps.entries) HouseDish(e.key, e.value)],
      sauceIds: {for (final c in comps.values) if (houseSauceRoles.contains(c.role)) c.id},
      extraIds: {for (final c in comps.values) if (houseExtraRoles.contains(c.role)) c.id},
    );
    if (house.isNotEmpty && persistHouseSet) await writeHouseSet(db, fri, house);
  }

  final bfIds = {for (final d in dishes) if (d.mealType == 'breakfast') d.id};
  final tried = {for (final r in ratings) if (bfIds.contains(r.dishId)) r.dishId};
  final bfVerdicts = [
    for (final r in (ratings.where((r) => bfIds.contains(r.dishId)).toList()..sort((a, b) => a.day.compareTo(b.day)))) r.verdict
  ];
  final base = int.tryParse(await getSetting(db, newPerWeekKey) ?? '') ?? defaultNewPerWeek;

  final cookedIds = {for (final e in entries) if (e.dishId != null && e.status == 'cooked') e.dishId!};
  final frozenBags = await (db.select(db.freezerBags)
        ..where((b) =>
            b.deleted.equals(false) &
            b.location.equals('freezer') &
            b.status.equals('frozen') &
            b.cookDay.isNull() &
            b.emergencyBuffer.equals(false) &
            b.dishId.isNotNull()))
      .get();
  final stockedBags = <String, int>{};
  for (final b in frozenBags) {
    final id = b.dishId!;
    stockedBags[id] = (stockedBags[id] ?? 0) + 1;
  }
  final relaxed = await readCaloriesRelaxed(db);
  return DraftContext(
    allowedIds: {for (final d in dishes) if (allowed(d)) d.id},
    friday: fri,
    dishes: dishes,
    people: people,
    triedDishIds: {...cookedIds, for (final r in ratings) r.dishId},
    input: DraftInput(
      triedBreakfastIds: tried,
      newBreakfastBudget: noveltyBudget(base, bfVerdicts),
      friday: fri,
      dinners: dinners,
      breakfasts: breakfasts,
      avgStars: {for (final e in stars.entries) e.key: e.value.reduce((a, b) => a + b) / e.value.length},
      verdictScore: verdicts,
      recentIds: recent,
      lastWeekIds: lastWeek,
      lockedDinnerDish: lockedDinner,
      lockedBreakfastDays: lockedBreakfast,
      swimDays: swim,
      lockedCarbDays: lockedCarb,
      houseIds: (house ?? const <String>[]).toSet(),
      dishComponents: dishComps,
      caps: relaxed ? null : mealCaps(people),
      maxRichDinners: relaxed ? maxRichDinnersPerWeek : null,
      proteinFloors: proteinFloors(people),
      lockedBreakfasts: lockedBreakfastDish,
      stockedBags: stockedBags,
    ),
  );
}

/// Load everything from the database and draft a week.
Future<List<PlanEntriesCompanion>> draftWeek(
  AppDatabase db,
  DateTime friday, {
  Set<String> lockedIds = const {},
  int seed = 0,
  DateTime? today,
}) async {
  final ctx = await loadDraftContext(db, friday, lockedIds: lockedIds, today: today);
  final res = chooseWeek(ctx.input, seed: seed);
  final snacks = _fixProtein(ctx, res, today ?? planClock());

  final out = <PlanEntriesCompanion>[];
  res.dinners.forEach((day, dishId) {
    out.add(PlanEntriesCompanion.insert(
      id: newId(),
      day: day,
      slot: 'dinner',
      dishId: Value(dishId),
      carbDay: Value(res.carbDays.contains(day)),
    ));
  });
  // carb flag on dinners that are locked is left alone.
  res.breakfasts.forEach((day, dishId) {
    out.add(PlanEntriesCompanion.insert(id: newId(), day: day, slot: 'breakfast', dishId: Value(dishId)));
  });
  snacks.forEach((day, dishId) {
    out.add(PlanEntriesCompanion.insert(id: newId(), day: day, slot: 'snack', dishId: Value(dishId)));
  });
  out.sort((a, b) => a.day.value.compareTo(b.day.value));
  return out;
}

/// How many Fix taps the draft tries per short day before it leaves the warning.
const draftFixTaps = 3;

/// After choosing dinners: run the Fix loop (max [draftFixTaps] per warning) on every open day
/// that is short of a protein minimum. Dinner swaps keep the protein type (the week's rhythm
/// stays), and a snack goes into an empty snack slot. Swaps edit [res]; the returned map holds the
/// snacks to add (day -> dish id). What the loop cannot clear stays a warning.
Map<DateTime, String> _fixProtein(DraftContext ctx, DraftResult res, DateTime now) {
  final inp = ctx.input;
  final byId = {for (final d in ctx.dishes) d.id: d};
  final snacks = <DateTime, String>{};
  final fri = inp.friday;
  final days = [for (var i = 0; i < 7; i++) DateTime(fri.year, fri.month, fri.day + i)];
  final past = pastDaysOf(fri, now);
  bool allowedDish(Dish d) => ctx.allowedIds.contains(d.id);

  // a protein swap must not bring a rich dinner past the week's limit
  bool tooRich(Dish d, DateTime day) {
    final max = inp.maxRichDinners;
    if (max == null || d.mealType != 'dinner' || !isRichDinner(d)) return false;
    var others = 0;
    for (final x in days) {
      final other = x == day ? null : byId[res.dinners[x] ?? inp.lockedDinnerDish[x]];
      if (other != null && isRichDinner(other)) others++;
    }
    return others >= max;
  }

  List<PlanEntry> weekEntries() {
    PlanEntry v(DateTime day, String slot, String dishId) =>
        PlanEntry(id: 'v-$slot-$day', updatedAt: DateTime(2026), deleted: false, day: day, slot: slot, dishId: dishId, carbDay: false, status: 'planned');
    return [
      for (final day in days) ...[
        if ((res.dinners[day] ?? inp.lockedDinnerDish[day]) case final id? when id.isNotEmpty) v(day, 'dinner', id),
        if ((res.breakfasts[day] ?? inp.lockedBreakfasts[day]?.id) case final id?) v(day, 'breakfast', id),
        if (snacks[day] case final id?) v(day, 'snack', id),
      ],
    ];
  }

  for (final day in days) {
    if (past.contains(day)) continue;
    final dinnerLocked = inp.lockedDinnerDish.containsKey(day);
    for (final person in ctx.people) {
      for (var tap = 0; tap < draftFixTaps; tap++) {
        final entries = weekEntries();
        if (proteinShortfall(entries.where((e) => e.day == day), byId, person) == null) break;
        // last week's dinner only comes back when nothing else fits (R3-A3)
        final fix = planProteinFixAvoiding(
          avoid: inp.lastWeekIds,
          day: day,
          personId: person.id,
          weekEntries: entries,
          dishes: ctx.dishes,
          people: ctx.people,
          allowed: (d) => allowedDish(d) && fridgeLifeOk(d, day, fri) && !tooRich(d, day),
          sameTypeOnly: true,
          allowFriSat: true, // the draft picks these dinners itself; only the Fix a person taps leaves them alone
        );
        if (fix == null) break;
        if (fix.isSnack) {
          snacks[day] = fix.snack!.id;
        } else if (!dinnerLocked) {
          res.dinners[day] = fix.swapTo!.id;
        } else {
          break;
        }
      }
    }
  }
  return snacks;
}
