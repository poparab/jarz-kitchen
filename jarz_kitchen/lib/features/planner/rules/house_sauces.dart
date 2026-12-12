// "House sauces of the week": 3-4 sauces/dressings + 1-2 pickles/rubs that several dinners
// share, so one weekly mise covers the week. Pure picker + Settings storage.
import 'dart:convert';

import '../../../core/data/settings_repo.dart';
import '../../../core/db/database.dart';

/// Sauce-like roles (the "sauces" part of the set) and the side roles (pickles / rubs).
const houseSauceRoles = {'sauce', 'dressing'};
const houseExtraRoles = {'pickle', 'rub'};

/// A dry spice mix (kebab spice, shawarma spice) is a blend, not a sauce: the planner lists it apart.
bool isSpiceBlend(Component c) => c.role == 'rub';

const houseSauceCount = 4;
const houseExtraCount = 2;

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Settings key of the house set of the prep week starting at [weekStart]: `plan.house.<yyyy-mm-dd>`.
String houseKey(DateTime weekStart) => 'plan.house.${_ymd(weekStart)}';

/// A candidate dinner and the component ids it uses.
class HouseDish {
  final String dishId;
  final List<String> componentIds;
  const HouseDish(this.dishId, this.componentIds);
}

/// Greedy pick of the house set: each step takes the component that covers the most candidate
/// dinners not covered yet (ties: used by more dinners, then id). Returns up to [sauces] ids of
/// [sauceIds] and up to [extras] ids of [extraIds], sauces first. Deterministic.
List<String> pickHouseSet({
  required List<HouseDish> dishes,
  required Set<String> sauceIds,
  required Set<String> extraIds,
  int sauces = houseSauceCount,
  int extras = houseExtraCount,
}) {
  // Shared across both pools: the extras (pickles/rubs) fill the dinners the sauces left uncovered.
  final covered = <String>{};
  List<String> pick(Set<String> pool, int count) {
    final uses = <String, int>{};
    for (final d in dishes) {
      for (final c in d.componentIds.toSet()) {
        if (pool.contains(c)) uses[c] = (uses[c] ?? 0) + 1;
      }
    }
    final chosen = <String>[];
    while (chosen.length < count) {
      String? best;
      var bestGain = -1;
      var bestUses = -1;
      final ids = uses.keys.where((c) => !chosen.contains(c)).toList()..sort();
      for (final c in ids) {
        final gain = dishes.where((d) => !covered.contains(d.dishId) && d.componentIds.contains(c)).length;
        final u = uses[c]!;
        if (gain > bestGain || (gain == bestGain && u > bestUses)) {
          best = c;
          bestGain = gain;
          bestUses = u;
        }
      }
      if (best == null) break;
      chosen.add(best);
      for (final d in dishes) {
        if (d.componentIds.contains(best)) covered.add(d.dishId);
      }
    }
    return chosen;
  }

  return [...pick(sauceIds, sauces), ...pick(extraIds, extras)];
}

/// Score bonus of a dish whose components are in the [house] set: 0.35 per matching component,
/// at most 3 of them. Used by the week drafter as a preference, never as a rule.
double houseBonus(List<String> dishComponentIds, Set<String> house) {
  if (house.isEmpty) return 0;
  final n = dishComponentIds.toSet().where(house.contains).length;
  return 0.35 * (n > 3 ? 3 : n);
}

Future<List<String>?> readHouseSet(AppDatabase db, DateTime weekStart) async {
  final raw = await getSetting(db, houseKey(weekStart));
  if (raw == null || raw.isEmpty) return null;
  try {
    final j = jsonDecode(raw);
    if (j is List) return [for (final e in j) e.toString()];
  } catch (_) {}
  return null;
}

Future<void> writeHouseSet(AppDatabase db, DateTime weekStart, List<String> ids) =>
    setSetting(db, houseKey(weekStart), jsonEncode(ids));
