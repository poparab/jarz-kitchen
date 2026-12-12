import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';

void main() {
  const raw = [
    IngredientLine(ingredientId: 'parsley', name: 'Parsley', qty: 10, unit: 'g', group: 'Kofta'),
    IngredientLine(ingredientId: 'onion', name: 'Onion', qty: 100, unit: 'g', group: 'Kofta'),
    IngredientLine(ingredientId: 'parsley', name: 'Parsley', qty: 15, unit: 'g', group: 'Salad'),
    IngredientLine(ingredientId: 'salt', name: 'Salt', unit: 'to_taste', group: 'Salad'),
    IngredientLine(ingredientId: 'salt', name: 'Salt', qty: 5, unit: 'g', group: 'Salad'),
  ];

  test('a step that names the group shows only that group share', () {
    final out = stepQuantityLines('Toss the salad with the parsley', raw);
    expect(out.where((l) => l.ingredientId == 'parsley').map((l) => l.qty), [15]);
  });

  test('a step that names no group labels each share, never sums them', () {
    final out = stepQuantityLines('Chop all the parsley', raw).where((l) => l.ingredientId == 'parsley').toList();
    expect(out.map((l) => l.qty), [10, 15]);
    expect(out.map((l) => l.name), ['Parsley (kofta)', 'Parsley (salad)']);
  });

  test('repeats within one group merge into one card', () {
    final out = stepQuantityLines('Season with salt', raw).where((l) => l.ingredientId == 'salt').toList();
    expect(out.length, 1);
    expect(out.single.qty, 5);
  });
}
