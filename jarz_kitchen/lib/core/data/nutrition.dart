// Dish nutrition from ingredient lines (full table = 3 portions).
import '../db/database.dart';
import '../models/models.dart';
import '../rules/portions.dart' show tablePortions;

/// Totals for the full table (3 portions); `.perPortion` gives 1x.
class NutritionTotals {
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;

  /// Lines that had no usable amount or no nutrition data (so the total is an estimate).
  final int unresolvedLines;
  const NutritionTotals({
    this.kcal = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.fiber = 0,
    this.unresolvedLines = 0,
  });

  /// Per 1x portion (table total / 3).
  NutritionTotals get perPortion => dividedBy(tablePortions);

  /// Divide by [n].
  NutritionTotals dividedBy(double n) => NutritionTotals(
        kcal: kcal / n,
        protein: protein / n,
        carbs: carbs / n,
        fat: fat / n,
        fiber: fiber / n,
        unresolvedLines: unresolvedLines,
      );
}

/// Grams for a line, or null when unknown.
double? lineGrams(IngredientLine line, Ingredient? ing) {
  final q = line.qty;
  final u = line.unit;
  if (u == 'to_taste') return 0;
  if (q == null) return null;
  switch (u) {
    case 'g':
    case 'ml':
    case null:
      return q;
    case 'tbsp':
      return q * 15;
    case 'tsp':
      return q * 5;
    case 'pc':
      final g = ing?.gramsPerPiece;
      return g == null ? null : q * g;
    default:
      return null;
  }
}

NutritionTotals computeDishNutrition(List<IngredientLine> lines, Map<String, Ingredient> byId) {
  var kcal = 0.0, p = 0.0, c = 0.0, f = 0.0, fi = 0.0;
  var unresolved = 0;
  for (final l in lines) {
    final ing = l.ingredientId == null ? null : byId[l.ingredientId];
    final g = lineGrams(l, ing);
    if (l.unit == 'to_taste') continue;
    if (g == null || ing == null || ing.kcal100 == null) {
      unresolved++;
      continue;
    }
    final k = g / 100;
    kcal += k * (ing.kcal100 ?? 0);
    p += k * (ing.protein100 ?? 0);
    c += k * (ing.carbs100 ?? 0);
    f += k * (ing.fat100 ?? 0);
    fi += k * (ing.fiber100 ?? 0);
  }
  return NutritionTotals(kcal: kcal, protein: p, carbs: c, fat: f, fiber: fi, unresolvedLines: unresolved);
}
