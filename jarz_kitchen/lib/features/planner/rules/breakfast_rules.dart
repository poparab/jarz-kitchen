// Breakfast planning rules (contract section 6): appliances, eggs for her, him-only dishes,
// feedback verdicts and the novelty budget. Pure Dart.
import 'dart:convert';

import '../../../core/db/database.dart';
import '../../../core/models/models.dart';

const appliancesKey = 'kitchen.appliances';
const allAppliances = ['microwave', 'air_fryer', 'toaster', 'electric_grill'];

/// Settings `her.eggs`: `limit` (default) = avoid egg breakfasts on her plate.
const herEggsKey = 'her.eggs';

/// Settings `breakfast.newPerWeek` (default 1): never-tried breakfasts allowed per week.
const newPerWeekKey = 'breakfast.newPerWeek';
const defaultNewPerWeek = 1;

/// Breakfast feedback verdicts stored in Ratings.verdict.
const breakfastVerdicts = ['again', 'ok', 'no', 'weird'];

/// Appliances the kitchen has (stored as JSON list; default all four).
Set<String> parseAppliances(String? raw) {
  if (raw == null || raw.isEmpty) return allAppliances.toSet();
  try {
    final j = jsonDecode(raw);
    if (j is List) return {for (final e in j) e.toString()};
  } catch (_) {}
  return allAppliances.toSet();
}

/// True when the dish's service card needs no appliance the kitchen lacks.
bool applianceAvailable(ServiceCard card, Set<String> have) {
  final a = (card.appliance ?? '').trim();
  if (a.isEmpty || a == 'none' || a == 'stove' || a == 'oven') return true; // the office has an oven
  return have.contains(a);
}

List<String> _tags(Dish d) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).toList();

bool isHimOnly(Dish d) => _tags(d).contains('him_only');
bool isBreakfastV2(Dish d) => _tags(d).contains('breakfast_v2');

final _eggName = RegExp(r'\begg(s)?\b|بيض');

/// Egg detection by tags, protein type and ingredient ids / names (eggplant does not count).
bool hasEggs(Dish d) {
  final t = _tags(d);
  if (t.contains('egg') || t.contains('eggs') || d.proteinType == 'eggs') return true;
  for (final l in decodeList(d.ingredientsJson, IngredientLine.fromJson)) {
    final marked = '${l.note ?? ''} ${l.name}'.toLowerCase();
    if (marked.contains('optional') || marked.contains('him only')) continue; // optional boiled egg, him only
    final id = (l.ingredientId ?? '').toLowerCase();
    if (id.contains('egg') && !id.contains('eggplant')) return true;
    if (_eggName.hasMatch(l.name.toLowerCase())) return true;
  }
  return false;
}

/// Breakfast candidates the planner may use: appliances present, no eggs for her when the rule is
/// `limit`, nothing him-only (breakfast is one shared version).
List<Dish> allowedBreakfasts(Iterable<Dish> all, {required Set<String> appliances, required bool limitEggs}) => [
      for (final d in all)
        if (!isHimOnly(d) &&
            (!limitEggs || !hasEggs(d)) &&
            applianceAvailable(ServiceCard.parse(d.serviceJson), appliances))
          d,
    ];

/// Human flags for a week's planned breakfasts (egg on her plate, him-only dish).
List<String> breakfastFlags(Iterable<Dish> planned, {required bool limitEggs}) {
  final out = <String>[];
  for (final d in planned) {
    if (limitEggs && hasEggs(d)) out.add('egg:${d.name}');
    if (isHimOnly(d)) out.add('himonly:${d.name}');
  }
  return out;
}

/// Novelty budget: [base] never-tried breakfasts per week. Each 🤨 (`weird`) lowers it by one
/// (not below 0); two `again` in a row bring it back. [verdicts] are oldest first.
int noveltyBudget(int base, List<String> verdicts) {
  var penalty = 0;
  var streak = 0;
  for (final v in verdicts) {
    if (v == 'weird') {
      penalty = penalty + 1 > base ? base : penalty + 1;
      streak = 0;
    } else if (v == 'again') {
      streak++;
      if (streak >= 2) {
        penalty = 0;
        streak = 0;
      }
    } else {
      streak = 0;
    }
  }
  return base - penalty;
}
