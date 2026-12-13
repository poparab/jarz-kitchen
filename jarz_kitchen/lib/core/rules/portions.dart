// SHARED CONTRACT — table portion math. Module workers must NOT edit this file.
//
// Dish quantities are written for the full table = 3 portions (her 1x + his 2x).
// His double is a SMART double: protein and veg double, calorie-dense finishers
// (IngredientLine.finisher == true) only go ~1.3x for him. So finishers in a
// dish are written for (1 + 1.3) = 2.3 "finisher portions".
import '../models/models.dart';

const tablePortions = 3.0;
const hisFactor = 2.0;
const herFactor = 1.0;
const hisFinisherFactor = 1.3;
const tableFinisherPortions = herFactor + hisFinisherFactor; // 2.3

/// What `Dish.kcalPerPortion` and `proteinPerPortion` mean: ONE portion, i.e. HER plate, with the
/// table's finisher lines already shared out by [tableFinisherPortions] (library/nutrition.dart does
/// that when it estimates). His plate is that times his portions (2 for a normal dinner, or what
/// the service card says): a slight over-estimate, because his finishers are 1.3x, not 2x, so his
/// day totals err on the side of a warning, never a miss.
const kcalPerPortionIsHerPlate = true;

/// Household rule: 2-3 measured carb days a week (his base is low-carb). Above [maxCarbDays] warn.
const minCarbDays = 2;
const maxCarbDays = 3;

/// A measured carb side (150 g cooked basmati, 200 g raw potato or 150 g legumes) is about this much.
/// It counts in HER day when the plan marks the dinner as a carb day (her side is hers to add).
const carbSideKcal = 190.0;
const carbSideProteinG = 4.0;

/// Fallback calorie band for a day when the person has none saved.
const defaultHimKcalMax = 2200;
const defaultHerKcalMin = 1650;

/// Scale a table recipe to a different number of tables (e.g. 2 dinners = 2.0).
List<IngredientLine> scaleTable(List<IngredientLine> lines, double tables) => [
      for (final l in lines)
        IngredientLine(
          ingredientId: l.ingredientId,
          name: l.name,
          nameAr: l.nameAr,
          qty: l.qty == null ? null : _round(l.qty! * tables),
          unit: l.unit,
          note: l.note,
          group: l.group,
          finisher: l.finisher,
        ),
    ];

/// The share of one table-quantity line that goes on one person's plate.
/// person: 'him' | 'her'.
///
/// [himPortions] is his portions of this dish (the service card's `himPlate.portions`, default 2).
double? plateQty(IngredientLine l, String person, {double himPortions = hisFactor}) {
  if (l.qty == null) return null;
  if (l.finisher) {
    final f = person == 'him' ? hisFinisherFactor : herFactor;
    return _round(l.qty! * f / tableFinisherPortions);
  }
  final f = person == 'him' ? himPortions : herFactor;
  return _round(l.qty! * f / tablePortions);
}

/// Text like "500 g him / 250 g her" for a protein line.
String splitNote(IngredientLine l) {
  final h = plateQty(l, 'him');
  final s = plateQty(l, 'her');
  if (h == null || s == null) return '';
  final u = l.unit ?? '';
  return '${_fmt(h)} $u him / ${_fmt(s)} $u her';
}

double _round(double v) => v >= 20 ? (v / 5).round() * 5.0 : (v * 10).round() / 10.0;
String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
