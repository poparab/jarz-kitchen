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

/// Scale a table recipe to a different number of tables (e.g. 2 dinners = 2.0).
List<IngredientLine> scaleTable(List<IngredientLine> lines, double tables) => [
      for (final l in lines)
        IngredientLine(
          ingredientId: l.ingredientId,
          name: l.name,
          qty: l.qty == null ? null : _round(l.qty! * tables),
          unit: l.unit,
          note: l.note,
          group: l.group,
          finisher: l.finisher,
        ),
    ];

/// The share of one table-quantity line that goes on one person's plate.
/// person: 'him' | 'her'.
double? plateQty(IngredientLine l, String person) {
  if (l.qty == null) return null;
  if (l.finisher) {
    final f = person == 'him' ? hisFinisherFactor : herFactor;
    return _round(l.qty! * f / tableFinisherPortions);
  }
  final f = person == 'him' ? hisFactor : herFactor;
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
