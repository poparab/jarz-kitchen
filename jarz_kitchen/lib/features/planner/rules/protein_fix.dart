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

  /// True when the dinner swap changes the protein type (fish for chicken), which moves the
  /// week's rhythm counts. The screens say so in the button label.
  bool get changesType => swapTo != null && swapFrom != null && swapTo!.proteinType != swapFrom!.proteinType;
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
  bool sameTypeOnly = false,

  /// The auto-plan draws its own Friday and Saturday dinners with this function; the Fix a person taps never does (R4-U6).
  bool allowFriSat = false,
}) {
  final d0 = dateOnly(day);
  final person = people.where((p) => p.id == personId).firstOrNull;
  if (person == null) return null;
  final byId = {for (final d in dishes) d.id: d};
  final dayEntries = [for (final e in weekEntries) if (dateOnly(e.day) == d0 && !e.deleted) e];
  final before = proteinShortfall(dayEntries, byId, person);
  if (before == null) return null;
  final forHer = personId != 'him';
  double snackP(Dish d) => forHer ? herPlate(d).proteinG : himPlate(d).proteinG;

  // 1. a snack that CLOSES the gap for this person. The warning assumes a reserve snack
  // (25 g him / 15 g her), so the real gap is measured with no snack counted; a snack is only
  // useful if this person's plate of it (her 1 portion, him 2) covers that whole gap. Picking
  // by protein per kcal alone chose snacks below the reserve and made the gap grow.
  final snackEntries = [for (final e in dayEntries) if (e.slot == 'snack' && e.status != 'skipped' && e.dishId != null) e];
  final dayNoSnack = [for (final e in dayEntries) if (!snackEntries.contains(e)) e];
  final gap = proteinShortfall(dayNoSnack, byId, person, assumeSnack: false);
  final currentSnackP = snackEntries.fold<double>(0, (t, e) => t + (byId[e.dishId] == null ? 0 : snackP(byId[e.dishId]!)));
  final ranked = rankProteinSnacks(dishes, allowed: allowed, forHer: forHer);
  if (gap != null && ranked.isNotEmpty) {
    final closers = [for (final d in ranked) if (snackP(d) >= gap - 0.5) d];
    if (closers.isNotEmpty && (snackEntries.isEmpty || currentSnackP < gap - 0.5)) {
      final best = closers.first; // best protein per kcal among those that close it
      return ProteinFix(day: d0, personId: personId, snack: best, remainingShortG: (gap - snackP(best)).clamp(0, double.infinity).toDouble());
    }
    if (snackEntries.isEmpty) {
      // no single snack closes it: a higher-protein dinner swap if that does better, else the strongest snack as a first step
      final strongest = ([...ranked]..sort((a, b) => snackP(b).compareTo(snackP(a)))).first;
      final after = (gap - snackP(strongest)).clamp(0, double.infinity).toDouble();
      final swap = _anySwap(d0, personId, person, dayEntries, weekEntries, byId, dishes, allowed, forHer, sameTypeOnly, allowFriSat);
      if (swap != null && swap.remainingShortG < after - 0.5) return swap;
      return ProteinFix(day: d0, personId: personId, snack: strongest, remainingShortG: after);
    }
  }

  // 2. a higher-protein dinner: the same protein type first, then (unless [sameTypeOnly]) any type
  final swap = _anySwap(d0, personId, person, dayEntries, weekEntries, byId, dishes, allowed, forHer, sameTypeOnly, allowFriSat);
  if (swap != null) return swap;

  // 3. nothing else helps: a stronger snack than the one already planned
  if (gap != null && ranked.isNotEmpty) {
    final strongest = ([...ranked]..sort((a, b) => snackP(b).compareTo(snackP(a)))).first;
    if (snackP(strongest) > currentSnackP + 0.5) {
      return ProteinFix(day: d0, personId: personId, snack: strongest, remainingShortG: (gap - snackP(strongest)).clamp(0, double.infinity).toDouble());
    }
  }
  return null; // "No fix left": the screens say to add a snack by hand
}

/// [planProteinFix] that keeps away from the dishes in [avoid] (last week's dinners): the fix is planned without
/// them first, and only when that finds nothing do they come back as candidates (R3-A3).
ProteinFix? planProteinFixAvoiding({
  required DateTime day,
  required String personId,
  required List<PlanEntry> weekEntries,
  required List<Dish> dishes,
  required List<Person> people,
  required Set<String> avoid,
  bool Function(Dish)? allowed,
  bool sameTypeOnly = false,
  bool allowFriSat = false,
}) {
  ProteinFix? plan(bool Function(Dish)? a) => planProteinFix(
      day: day, personId: personId, weekEntries: weekEntries, dishes: dishes, people: people, allowed: a, sameTypeOnly: sameTypeOnly, allowFriSat: allowFriSat);
  if (avoid.isEmpty) return plan(allowed);
  final first = plan((d) => !avoid.contains(d.id) && (allowed?.call(d) ?? true));
  if (first != null && first.remainingShortG <= 0.5) return first;
  // R4-B9: a partial fix (still short) gives way to one that last week's dishes make possible and that leaves less short
  final second = plan(allowed);
  if (first == null) return second;
  return second != null && second.remainingShortG < first.remainingShortG - 0.5 ? second : first;
}

ProteinFix? _anySwap(DateTime d0, String personId, Person person, List<PlanEntry> dayEntries, List<PlanEntry> weekEntries,
    Map<String, Dish> byId, List<Dish> dishes, bool Function(Dish)? allowed, bool forHer, bool sameTypeOnly, bool allowFriSat) {
  final same = _bestSwap(d0, personId, person, dayEntries, weekEntries, byId, dishes, allowed, forHer, allowFriSat: allowFriSat);
  if (same != null || sameTypeOnly) return same;
  return _bestSwap(d0, personId, person, dayEntries, weekEntries, byId, dishes, allowed, forHer, anyType: true, allowFriSat: allowFriSat);
}

/// The dinner swap that leaves this person least short. With [snackAssumed] the comparison counts
/// that snack on top (the "swap, then snack" plan), otherwise the day as planned.
ProteinFix? _bestSwap(DateTime d0, String personId, Person person, List<PlanEntry> dayEntries, List<PlanEntry> weekEntries,
    Map<String, Dish> byId, List<Dish> dishes, bool Function(Dish)? allowed, bool forHer, {Dish? snackAssumed, bool anyType = false, bool allowFriSat = false}) {
  final base = snackAssumed == null ? dayEntries : [...dayEntries, _fake(d0, 'snack', snackAssumed.id)];
  final before = proteinShortfall(base, byId, person);
  if (before == null) return null;
  final cur = dayEntries.where((e) => e.slot == 'dinner' && e.status == 'planned' && e.dishId != null).firstOrNull;
  final curDish = cur == null ? null : byId[cur.dishId];
  if (cur == null || curDish == null) return null;
  final used = {for (final e in weekEntries) if (e.slot == 'dinner' && e.dishId != null && !e.deleted) e.dishId!};
  // R4-U6: Friday's dinner cooks itself during the prep and Saturday is chef's night: the fix never swaps either
  final friSat = d0.weekday == DateTime.friday || d0.weekday == DateTime.saturday;
  if (friSat && !allowFriSat) return null;
  double plateP(Dish d) => forHer ? herPlate(d).proteinG : himPlate(d).proteinG;
  ProteinFix? bestFix;
  var bestAfter = before;
  for (final d in dishes) {
    if (d.mealType != 'dinner' || (!anyType && d.proteinType != curDish.proteinType) || used.contains(d.id)) continue;
    if (!_okStatus.contains(d.status) || !(allowed?.call(d) ?? true)) continue;
    if (!friSat && !(d.difficulty == 'easy' && (d.activeMin ?? 0) <= 20)) continue;
    if (plateP(d) < plateP(curDish) + 3) continue;
    final swapped = [for (final e in base) if (e.id != cur.id) e, _fake(d0, 'dinner', d.id)];
    final after = proteinShortfall(swapped, byId, person) ?? 0.0;
    if (after < before - 0.5 && after < bestAfter) {
      bestAfter = after;
      bestFix = ProteinFix(day: d0, personId: personId, swapTo: d, swapFrom: curDish, remainingShortG: after);
    }
  }
  return bestFix;
}

/// R8-U4: the day's entries as they would be after [fix] is applied (a snack replaces the day's snack, a swap replaces its dinner).
List<PlanEntry> applyProteinFix(List<PlanEntry> weekEntries, ProteinFix fix) {
  final d0 = dateOnly(fix.day);
  bool onDay(PlanEntry e) => dateOnly(e.day) == d0;
  if (fix.isSnack) {
    return [for (final e in weekEntries) if (!(onDay(e) && e.slot == 'snack')) e, _fake(d0, 'snack', fix.snack!.id)];
  }
  return [for (final e in weekEntries) if (onDay(e) && e.slot == 'dinner' && !e.deleted) _fake(d0, 'dinner', fix.swapTo!.id) else e];
}

/// R8-U4: [planProteinFixAvoiding], but only a fix that really clears the day's shortfall for BOTH people is returned.
/// A fix that leaves someone short (or tips the other person under) is not offered: the screen shows the shortfall
/// plainly and says to add a snack by hand, instead of a button that does nothing or makes it worse.
ProteinFix? clearingProteinFix({
  required DateTime day,
  required String personId,
  required List<PlanEntry> weekEntries,
  required List<Dish> dishes,
  required List<Person> people,
  Set<String> avoid = const {},
  bool Function(Dish)? allowed,
  bool sameTypeOnly = false,
  bool allowFriSat = false,
}) {
  final fix = planProteinFixAvoiding(
      day: day, personId: personId, weekEntries: weekEntries, dishes: dishes, people: people, avoid: avoid, allowed: allowed, sameTypeOnly: sameTypeOnly, allowFriSat: allowFriSat);
  if (fix == null) return null;
  final byId = {for (final d in dishes) d.id: d};
  final after = applyProteinFix(weekEntries, fix);
  final d0 = dateOnly(day);
  final dayAfter = [for (final e in after) if (dateOnly(e.day) == d0 && !e.deleted) e];
  for (final p in people) {
    if (proteinShortfall(dayAfter, byId, p) != null) return null;
  }
  return fix;
}
