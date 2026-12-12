// One-tap fix for a "short of the protein minimum" warning (pure Dart).
//
//   planProteinFix(...) -> ProteinFix?   what to do for one person on one day:
//     1. no snack planned that day -> add the best protein-per-kcal snack from the library;
//     2. otherwise (or when no snack exists) -> swap the dinner for a higher-protein dinner of
//        the SAME protein type that is not already in the week.
// Applying a fix and calling planProteinFix again re-computes the shortfall, so a second tap
// moves on to the swap when the snack alone was not enough.
import '../../../core/db/database.dart';
import '../../../core/providers.dart' show dateOnly;
import 'breakfast_rules.dart' show isHimOnly;
import 'plates.dart';

const _okStatus = {'active', 'keep', 'tweak', 'want_to_try'};

class ProteinFix {
  final DateTime day;
  final String personId;

  /// Snack to put into the day's snack slot (null for a swap).
  final Dish? snack;

  /// Dinner that replaces the day's dinner (null for a snack).
  final Dish? swapTo;
  final Dish? swapFrom;

  /// Grams the person is still short after this fix (0 = solved).
  final double remainingShortG;
  const ProteinFix({required this.day, required this.personId, this.snack, this.swapTo, this.swapFrom, required this.remainingShortG});

  bool get isSnack => snack != null;
}

/// Library snacks ranked by protein per kcal (then by protein), best first.
List<Dish> rankProteinSnacks(Iterable<Dish> dishes, {bool Function(Dish)? allowed, bool forHer = false}) {
  final out = [
    for (final d in dishes)
      if (d.mealType == 'snack' &&
          _okStatus.contains(d.status) &&
          (d.kcalPerPortion ?? 0) > 0 &&
          (d.proteinPerPortion ?? 0) >= 3 &&
          (allowed?.call(d) ?? true) &&
          !(forHer && isHimOnly(d)))
        d
  ];
  double ratio(Dish d) => (d.proteinPerPortion ?? 0) / (d.kcalPerPortion ?? 1);
  out.sort((a, b) {
    final c = ratio(b).compareTo(ratio(a));
    return c != 0 ? c : (b.proteinPerPortion ?? 0).compareTo(a.proteinPerPortion ?? 0);
  });
  return out;
}

PlanEntry _fake(DateTime day, String slot, String dishId) =>
    PlanEntry(id: 'fix-$slot', updatedAt: DateTime(2026), deleted: false, day: day, slot: slot, dishId: dishId, carbDay: false, status: 'planned');

/// The fix for [personId]'s protein shortfall on [day], or null when there is nothing to fix
/// (no shortfall) or nothing to offer. [weekEntries] are all the entries of the week (with the
/// picks of the review as virtual entries), [dishes] the whole library.
ProteinFix? planProteinFix({
  required DateTime day,
  required String personId,
  required List<PlanEntry> weekEntries,
  required List<Dish> dishes,
  required List<Person> people,
  bool Function(Dish)? allowed,
}) {
  final d0 = dateOnly(day);
  final person = people.where((p) => p.id == personId).firstOrNull;
  if (person == null) return null;
  final byId = {for (final d in dishes) d.id: d};
  final dayEntries = [for (final e in weekEntries) if (dateOnly(e.day) == d0 && !e.deleted) e];
  final before = proteinShortfall(dayEntries, byId, person);
  if (before == null) return null;
  final forHer = personId != 'him';

  // 1. a snack, when the day has none yet
  final hasSnack = dayEntries.any((e) => e.slot == 'snack' && e.status != 'skipped' && e.dishId != null);
  if (!hasSnack) {
    final ranked = rankProteinSnacks(dishes, allowed: allowed, forHer: forHer);
    if (ranked.isNotEmpty) {
      final best = ranked.first;
      final after = proteinShortfall([...dayEntries, _fake(d0, 'snack', best.id)], byId, person) ?? 0.0;
      return ProteinFix(day: d0, personId: personId, snack: best, remainingShortG: after);
    }
  }

  // 2. a higher-protein dinner of the same protein type
  final cur = dayEntries.where((e) => e.slot == 'dinner' && e.status == 'planned' && e.dishId != null).firstOrNull;
  final curDish = cur == null ? null : byId[cur.dishId];
  if (cur == null || curDish == null) return null;
  final used = {for (final e in weekEntries) if (e.slot == 'dinner' && e.dishId != null && !e.deleted) e.dishId!};
  final weeknight = d0.weekday != DateTime.friday && d0.weekday != DateTime.saturday;
  double plateP(Dish d) => forHer ? herPlate(d).proteinG : himPlate(d).proteinG;
  ProteinFix? bestFix;
  var bestAfter = before;
  for (final d in dishes) {
    if (d.mealType != 'dinner' || d.proteinType != curDish.proteinType || used.contains(d.id)) continue;
    if (!_okStatus.contains(d.status) || !(allowed?.call(d) ?? true)) continue;
    if (weeknight && !(d.difficulty == 'easy' && (d.activeMin ?? 0) <= 20)) continue;
    if (plateP(d) < plateP(curDish) + 3) continue;
    final swapped = [for (final e in dayEntries) if (e.id != cur.id) e, _fake(d0, 'dinner', d.id)];
    final after = proteinShortfall(swapped, byId, person) ?? 0.0;
    if (after < before - 0.5 && after < bestAfter) {
      bestAfter = after;
      bestFix = ProteinFix(day: d0, personId: personId, swapTo: d, swapFrom: curDish, remainingShortG: after);
    }
  }
  return bestFix;
}
