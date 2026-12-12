import 'dart:convert';
import 'dart:io';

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

  // W3-07: the kofta knead step used to list the salad's red onion beside the kofta onion.
  group('seed dishes: a bare "onion" is the one the step is about', () {
    final dishes = <Object?, Map?>{for (final d in jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List) (d as Map)['id']: d};
    List<IngredientLine> linesOf(String id) => [for (final i in (dishes[id]!['ingredients'] as List)) IngredientLine.fromJson(Map<String, dynamic>.from(i as Map))];
    String stepWith(String id, String word) => [for (final s in (dishes[id]!['steps'] as List)) (s as Map)['text'] as String].firstWhere((t) => t.toLowerCase().contains(word));

    for (final id in ['dish-lib-main-002', 'dish-lib-main-024']) {
      test('$id knead step shows only the yellow onion', () {
        final out = stepQuantityLines(stepWith(id, 'knead'), linesOf(id)).where((l) => (l.ingredientId ?? '').contains('onion')).toList();
        expect(out.map((l) => l.name), ['White / yellow onion']);
      });
    }
    test('dish-lib-main-003 knead step shows the yellow onion, the onion-salad step the red one', () {
      const id = 'dish-lib-main-003';
      final knead = stepQuantityLines(stepWith(id, 'knead'), linesOf(id)).where((l) => (l.ingredientId ?? '').contains('onion'));
      expect(knead.map((l) => l.name), ['White / yellow onion']);
      final toss = stepQuantityLines('Toss the onion with sumac and parsley.', linesOf(id)).where((l) => (l.ingredientId ?? '').contains('onion'));
      expect(toss.map((l) => l.name), ['Red onion']);
    });
    test('kofta el hati: the tomato-onion salad step names the salad onion, not the kofta onion', () {
      const id = 'dish-scout-kofta-el-hati';
      final out = stepQuantityLines(stepWith(id, 'onion'), linesOf(id)).where((l) => (l.ingredientId ?? '').contains('onion')).toList();
      expect(out.map((l) => l.name.split(' (').first), ['Red onion']);
    });
    test('a step that says "red onion" still gets the red onion', () {
      final out = matchStepIngredients('Slice the red onion thin', linesOf('dish-lib-main-002')).where((l) => (l.ingredientId ?? '').contains('onion'));
      expect(out.map((l) => l.name), ['Red onion']);
    });
  });
}
