import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/nutrition.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';

Ingredient ing(String id, {double kcal = 100, double p = 10, double c = 5, double f = 2, double fi = 1, double? gpp}) =>
    Ingredient(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      nameEn: id,
      category: 'other',
      defaultShop: 'grocery',
      unit: 'g',
      gramsPerPiece: gpp,
      kcal100: kcal,
      protein100: p,
      carbs100: c,
      fat100: f,
      fiber100: fi,
      approved: true,
      flagsJson: '[]',
    );

void main() {
  final byId = {
    'a': ing('a'),
    'egg': ing('egg', kcal: 140, p: 12, c: 1, f: 10, fi: 0, gpp: 50),
    'oil': ing('oil', kcal: 900, p: 0, c: 0, f: 100, fi: 0),
  };

  test('grams and ml count as grams; per portion is table / 3', () {
    final t = computeDishNutrition(const [
      IngredientLine(ingredientId: 'a', name: 'a', qty: 300, unit: 'g'),
      IngredientLine(ingredientId: 'a', name: 'a', qty: 300, unit: 'ml'),
    ], byId);
    expect(t.kcal, 600);
    expect(t.protein, 60);
    expect(t.perPortion.kcal, 200);
    expect(t.perPortion.fiber, closeTo(2, 1e-9));
    expect(t.unresolvedLines, 0);
  });

  test('pieces, tbsp, tsp and to_taste', () {
    final t = computeDishNutrition(const [
      IngredientLine(ingredientId: 'egg', name: 'egg', qty: 6, unit: 'pc'), // 300 g -> 420 kcal
      IngredientLine(ingredientId: 'oil', name: 'oil', qty: 2, unit: 'tbsp'), // 30 g -> 270
      IngredientLine(ingredientId: 'oil', name: 'oil', qty: 2, unit: 'tsp'), // 10 g -> 90
      IngredientLine(ingredientId: 'a', name: 'salt', unit: 'to_taste'),
    ], byId);
    expect(t.kcal, closeTo(780, 1e-9));
    expect(t.perPortion.kcal, closeTo(260, 1e-9));
    expect(t.unresolvedLines, 0);
  });

  test('unknown ingredient or piece weight is counted as unresolved', () {
    final t = computeDishNutrition(const [
      IngredientLine(name: 'mystery', qty: 100, unit: 'g'),
      IngredientLine(ingredientId: 'a', name: 'a', qty: 2, unit: 'pc'), // no gramsPerPiece
      IngredientLine(ingredientId: 'a', name: 'a', qty: 100, unit: 'g'),
    ], byId);
    expect(t.unresolvedLines, 2);
    expect(t.kcal, 100);
  });
}
