// Per-portion nutrition estimate from ingredient lines (pure Dart). The one nutrition calculator.
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/rules/portions.dart';
import 'library_widgets.dart';

/// Nutrition of ONE portion (HER plate: [kcal], [protein], [carbs], [fiber]) and the matching
/// numbers for HIS plate ([himKcal], [himProtein]). Calorie-dense finisher lines are written for
/// 2.3 "finisher portions" (her 1x + his 1.3x), everything else for 3 (her 1x + his 2x).
class NutritionEstimate {
  final double kcal, protein, carbs, fiber;
  final double himKcal, himProtein;
  final int missing; // lines that could not be counted
  const NutritionEstimate(this.kcal, this.protein, this.carbs, this.fiber, this.missing, {this.himKcal = 0, this.himProtein = 0});
}

/// Table lines (3 portions) -> per 1x portion. Finisher lines are shared out by
/// [tableFinisherPortions] instead of 3, so a drizzle of oil is not counted as 1/3 per plate.
NutritionEstimate estimatePerPortion(List<IngredientLine> lines, Map<String, Ingredient> ings, {double portions = tablePortions}) {
  // [0] plain lines, [1] finisher lines: kcal, protein, carbs, fiber
  final plain = [0.0, 0.0, 0.0, 0.0], fin = [0.0, 0.0, 0.0, 0.0];
  var missing = 0;
  for (final l in lines) {
    final ing = l.ingredientId == null ? null : ings[l.ingredientId];
    final g = lineGrams(l, ing);
    if (ing == null || g == null || ing.kcal100 == null) {
      if (l.unit != 'to_taste') missing++;
      continue;
    }
    final t = l.finisher ? fin : plain;
    t[0] += g * ing.kcal100! / 100;
    t[1] += g * (ing.protein100 ?? 0) / 100;
    t[2] += g * (ing.carbs100 ?? 0) / 100;
    t[3] += g * (ing.fiber100 ?? 0) / 100;
  }
  final finPortions = portions == tablePortions ? tableFinisherPortions : portions;
  double her(int i) => plain[i] / portions + fin[i] / finPortions;
  double him(int i) => plain[i] * hisFactor / portions + fin[i] * hisFinisherFactor / finPortions;
  return NutritionEstimate(her(0), her(1), her(2), her(3), missing, himKcal: him(0), himProtein: him(1));
}
