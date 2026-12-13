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
  final live = [for (final e in entries) if (e.status != 'skipped' && e.status != 'eaten_out' && e.dishId != null && dishes[e.dishId] != null) e];
  return live.any((e) => e.slot == 'breakfast') && live.any((e) => e.slot == 'dinner');
}

/// Protein a planned snack is assumed to add when none is planned yet (one pre-portioned
/// protein-first snack a day), per person.
const snackReserveProteinG = {'him': 25.0, 'her': 15.0};

/// The protein figure the alert judges and the day card shows: [dayTotals] plus, on a complete day (breakfast and dinner) with no
/// planned snack, one reserve snack. [reserveSnack] tells the card to say so.
({double proteinG, bool reserveSnack}) judgedProtein(Iterable<PlanEntry> dayEntries, Map<String, Dish> dishById, Person person, {bool assumeSnack = true}) {
  final live = [for (final e in dayEntries) if (e.status != 'skipped' && e.status != 'eaten_out' && e.dishId != null && dishById[e.dishId] != null) e];
  final base = dayTotals(live, dishById, person).proteinG;
  final complete = live.any((e) => e.slot == 'breakfast') && live.any((e) => e.slot == 'dinner');
  final reserve = assumeSnack && complete && !live.any((e) => e.slot == 'snack');
  return (proteinG: base + (reserve ? (snackReserveProteinG[person.id] ?? 15.0) : 0.0), reserveSnack: reserve);
}

/// Grams of protein a person's planned day is short of their minimum, counting each planned
/// slot with that person's plate (skipped and eaten-out slots don't count, and a day whose breakfast or dinner was skipped or eaten out is not judged). The figure is [judgedProtein], the same total the day card shows: [dayTotals] plus one reserve
/// snack ([snackReserveProteinG]) while no snack is planned (R2-U2). Null when the day is not short, the person
/// has no minimum (pass [assumeSnack] false to measure the gap with no snack counted at all), or the day lacks a planned breakfast or dinner (incomplete days aren't judged).
double? proteinShortfall(Iterable<PlanEntry> dayEntries, Map<String, Dish> dishById, Person person, {bool assumeSnack = true}) {
  final min = person.proteinMinG;
  if (min == null) return null;
  final live = [for (final e in dayEntries) if (e.status != 'skipped' && e.status != 'eaten_out' && e.dishId != null && dishById[e.dishId] != null) e];
  if (!live.any((e) => e.slot == 'breakfast') || !live.any((e) => e.slot == 'dinner')) return null;
  final j = judgedProtein(live, dishById, person, assumeSnack: assumeSnack);
  final total = j.proteinG;
  final short = min - total;
  return short > 0.5 ? short : null;
}

const _weekdayEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdayAr = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];

/// The person's name as the app shows it (same rule as `resolvePersonName`): the seed placeholders become
/// the household defaults, any other stored name (a rename in Settings) is used as typed.
String _issueName(Person p, {required bool arabic}) {
  final s = p.name.trim();
  final placeholder = s.isEmpty || s == 'Him' || s == 'Her';
  final isDefault = (s == 'Abdelrahman' && p.id == 'him') || (s == 'Reem' && p.id == 'her');
  if (placeholder || isDefault) {
    if (p.id == 'him') return arabic ? 'عبد الرحمن' : 'Abdelrahman';
    if (p.id == 'her') return arabic ? 'ريم' : 'Reem';
  }
  return s.isEmpty ? p.id : s;
}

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
      final name = _issueName(p, arabic: false);
      final nameAr = _issueName(p, arabic: true);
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
