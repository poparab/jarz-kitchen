// Per-portion nutrition estimate from ingredient lines (pure Dart).
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import 'library_widgets.dart';

class NutritionEstimate {
  final double kcal, protein, carbs, fiber;
  final int missing; // lines that could not be counted
  const NutritionEstimate(this.kcal, this.protein, this.carbs, this.fiber, this.missing);
}

/// Table lines (3 portions) -> per 1x portion.
NutritionEstimate estimatePerPortion(List<IngredientLine> lines, Map<String, Ingredient> ings, {double portions = 3}) {
  double k = 0, p = 0, c = 0, f = 0;
  var missing = 0;
  for (final l in lines) {
    final ing = l.ingredientId == null ? null : ings[l.ingredientId];
    final g = lineGrams(l, ing);
    if (ing == null || g == null || ing.kcal100 == null) {
      if (l.unit != 'to_taste') missing++;
      continue;
    }
    k += g * ing.kcal100! / 100;
    p += g * (ing.protein100 ?? 0) / 100;
    c += g * (ing.carbs100 ?? 0) / 100;
    f += g * (ing.fiber100 ?? 0) / 100;
  }
  return NutritionEstimate(k / portions, p / portions, c / portions, f / portions, missing);
}
