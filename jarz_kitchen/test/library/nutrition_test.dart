import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/library/nutrition.dart';

Ingredient ing(String id, {double kcal = 100, double p = 10, double c = 5, double fi = 1, double? gpp}) => Ingredient(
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
      fiber100: fi,
      approved: true,
      flagsJson: '[]',
    );

void main() {
  final byId = {
    'a': ing('a'),
    'egg': ing('egg', kcal: 140, p: 12, c: 1, fi: 0, gpp: 50),
    'oil': ing('oil', kcal: 900, p: 0, c: 0, fi: 0),
  };

  test('grams and ml count as grams; per portion is table / 3', () {
    final e = estimatePerPortion(const [
      IngredientLine(ingredientId: 'a', name: 'a', qty: 300, unit: 'g'),
      IngredientLine(ingredientId: 'a', name: 'a', qty: 300, unit: 'ml'),
    ], byId);
    expect(e.kcal, 200);
    expect(e.protein, 20);
    expect(e.fiber, closeTo(2, 1e-9));
    expect(e.himKcal, closeTo(400, 1e-9)); // his plate: 2 portions of plain lines
    expect(e.missing, 0);
  });

  test('pieces, tbsp, tsp and to_taste', () {
    final e = estimatePerPortion(const [
      IngredientLine(ingredientId: 'egg', name: 'egg', qty: 6, unit: 'pc'), // 300 g -> 420 kcal
      IngredientLine(ingredientId: 'oil', name: 'oil', qty: 2, unit: 'tbsp'), // 30 g -> 270
      IngredientLine(ingredientId: 'oil', name: 'oil', qty: 2, unit: 'tsp'), // 10 g -> 90
      IngredientLine(ingredientId: 'a', name: 'salt', unit: 'to_taste'),
    ], byId);
    expect(e.kcal, closeTo(260, 1e-9));
    expect(e.missing, 0);
  });

  test('finisher lines are shared by 2.3, not 3 (the one calculator applies the finisher rule)', () {
    final e = estimatePerPortion(const [
      IngredientLine(ingredientId: 'oil', name: 'oil', qty: 23, unit: 'g', finisher: true), // 207 kcal
    ], byId);
    expect(e.kcal, closeTo(90, 1e-9)); // 207 / 2.3, not 69
    expect(e.himKcal, closeTo(117, 1e-9)); // 207 * 1.3 / 2.3: his 1.3x, not 2x
  });

  test('unknown ingredient or piece weight is counted as missing', () {
    final e = estimatePerPortion(const [
      IngredientLine(name: 'mystery', qty: 100, unit: 'g'),
      IngredientLine(ingredientId: 'a', name: 'a', qty: 2, unit: 'pc'), // no gramsPerPiece
      IngredientLine(ingredientId: 'a', name: 'a', qty: 300, unit: 'g'),
    ], byId);
    expect(e.missing, 2);
    expect(e.kcal, 100);
  });
}
