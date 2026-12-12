import '../../../core/db/database.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart' show dateOnly;
import '../../../core/rules/portions.dart';
import 'breakfast_rules.dart' show isHimOnly;
import 'household_rules.dart' show RuleIssue, Severity;

/// What each person eats of a dish: her plate is one portion; his is two portions unless the
/// dish's service card says otherwise (breakfasts: one portion + boiled eggs + a second salad share).
class PlateNumbers {
  final double kcal;
  final double proteinG;
  const PlateNumbers(this.kcal, this.proteinG);
}

PlateNumbers herPlate(Dish d) => PlateNumbers(d.kcalPerPortion ?? 0, d.proteinPerPortion ?? 0);

PlateNumbers himPlate(Dish d) {
  final hp = ServiceCard.parse(d.serviceJson).himPlate;
  final portions = hp?.portions ?? 2;
  return PlateNumbers(
    (d.kcalPerPortion ?? 0) * portions + (hp?.extraKcal ?? 0),
    (d.proteinPerPortion ?? 0) * portions + (hp?.extraProteinG ?? 0),
  );
}

/// One person's planned day: kcal and protein, the single sum every screen uses (planner card,
/// swipe review, [proteinShortfall], the dish page). Skipped and eaten-out entries do not count;
/// him-only dishes do not count for her; her measured carb side counts on a carb-day dinner.
PlateNumbers dayTotals(Iterable<PlanEntry> entries, Map<String, Dish> dishes, Person person) {
  final isHim = person.id == 'him';
  var k = 0.0, p = 0.0;
  for (final e in entries) {
    if (e.status == 'skipped' || e.status == 'eaten_out') continue;
    final d = e.dishId == null ? null : dishes[e.dishId];
    if (d == null) continue;
    if (!isHim && isHimOnly(d)) continue;
    final plate = isHim ? himPlate(d) : herPlate(d);
    k += plate.kcal;
    p += plate.proteinG;
    if (!isHim && e.slot == 'dinner' && e.carbDay) {
      k += carbSideKcal;
      p += carbSideProteinG;
    }
  }
  return PlateNumbers(k, p);
}

/// Kcal a complete day (breakfast and dinner planned) falls under the person's minimum, or null.
double? kcalUnder(Iterable<PlanEntry> entries, Map<String, Dish> dishes, Person person) {
  final min = person.kcalMin ?? (person.id == 'her' ? defaultHerKcalMin : null);
  if (min == null || !_complete(entries, dishes)) return null;
  final gap = min - dayTotals(entries, dishes, person).kcal;
  return gap > 25 ? gap : null;
}

/// Kcal a complete day goes over the person's maximum, or null.
double? kcalOver(Iterable<PlanEntry> entries, Map<String, Dish> dishes, Person person) {
  final max = person.kcalMax ?? (person.id == 'him' ? defaultHimKcalMax : null);
  if (max == null || !_complete(entries, dishes)) return null;
  final over = dayTotals(entries, dishes, person).kcal - max;
  return over > 0 ? over : null;
}

bool _complete(Iterable<PlanEntry> entries, Map<String, Dish> dishes) {
  final live = [for (final e in entries) if (e.status != 'skipped' && e.dishId != null && dishes[e.dishId] != null) e];
  return live.any((e) => e.slot == 'breakfast') && live.any((e) => e.slot == 'dinner');
}

/// Protein a planned snack is assumed to add when none is planned yet (one pre-portioned
/// protein-first snack a day), per person.
const snackReserveProteinG = {'him': 25.0, 'her': 15.0};

/// Grams of protein a person's planned day is short of their minimum, counting each planned
/// slot with that person's plate (skipped slots don't count). When no snack is planned yet, one
/// protein snack ([snackReserveProteinG]) is assumed. Null when the day is not short, the person
/// has no minimum (pass [assumeSnack] false to measure the gap with no snack counted at all), or the day lacks a planned breakfast or dinner (incomplete days aren't judged).
double? proteinShortfall(Iterable<PlanEntry> dayEntries, Map<String, Dish> dishById, Person person, {bool assumeSnack = true}) {
  final min = person.proteinMinG;
  if (min == null) return null;
  final live = [for (final e in dayEntries) if (e.status != 'skipped' && e.dishId != null && dishById[e.dishId] != null) e];
  if (!live.any((e) => e.slot == 'breakfast') || !live.any((e) => e.slot == 'dinner')) return null;
  var total = dayTotals(live, dishById, person).proteinG;
  if (assumeSnack && !live.any((e) => e.slot == 'snack')) total += snackReserveProteinG[person.id] ?? 15;
  final short = min - total;
  return short > 0.5 ? short : null;
}

const _weekdayEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdayAr = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];

/// One warning per person per planned day whose protein is short of their minimum.
///
/// Days before [today] (when given) are already over, so they are not judged.
List<RuleIssue> proteinIssues(List<PlanEntry> entries, Map<String, Dish> dishById, List<Person> people, {DateTime? today}) {
  final byDay = <DateTime, List<PlanEntry>>{};
  for (final e in entries) {
    byDay.putIfAbsent(dateOnly(e.day), () => []).add(e);
  }
  final days = byDay.keys.toList()..sort();
  final out = <RuleIssue>[];
  for (final day in days) {
    if (today != null && day.isBefore(dateOnly(today))) continue;
    for (final p in people) {
      final short = proteinShortfall(byDay[day]!, dishById, p);
      if (short == null) continue;
      final g = short.round();
      final name = p.id == 'him' ? 'Abdelrahman' : (p.id == 'her' ? 'Reem' : p.name);
      final nameAr = p.id == 'him' ? 'عبد الرحمن' : (p.id == 'her' ? 'ريم' : p.name);
      out.add(RuleIssue(
        Severity.warn,
        'protein_short',
        '${_weekdayEn[day.weekday - 1]} ${day.day}: $name is $g g short of ${p.proteinMinG} g protein. Add a protein snack or swap the dinner.',
        messageAr: '${_weekdayAr[day.weekday - 1]} ${day.day}: $nameAr ناقصه $g جم بروتين عن ${p.proteinMinG} جم. زوّد سناك بروتين أو غيّر العشا.',
        personId: p.id,
        day: day,
      ));
    }
  }
  return out;
}
