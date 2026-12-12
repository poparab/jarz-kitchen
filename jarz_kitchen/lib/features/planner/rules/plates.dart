import '../../../core/db/database.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart' show dateOnly;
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
  final isHim = person.id == 'him';
  var total = 0.0;
  for (final e in live) {
    final d = dishById[e.dishId]!;
    if (!isHim && isHimOnly(d)) continue;
    total += isHim ? himPlate(d).proteinG : herPlate(d).proteinG;
  }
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
      final name = p.id == 'him' ? 'Abdelrahman' : p.name;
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
