import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/shop/shop_aisles.dart';

ShoppingItem item(String name, {String? ing}) => ShoppingItem(
    id: name, updatedAt: DateTime(2026), deleted: false, weekStart: DateTime(2026, 12, 11), ingredientId: ing, name: name, shop: 'grocery', checked: false, manual: false);

Ingredient ingredient(String id, String name, String category) =>
    Ingredient(id: id, updatedAt: DateTime(2026), deleted: false, nameEn: name, category: category, defaultShop: 'grocery', unit: 'g', approved: true, flagsJson: '[]');

void main() {
  test('categories map to aisles', () {
    expect(aisleOf('produce', 'Tomato'), Aisle.produce);
    expect(aisleOf('herbs', 'Parsley'), Aisle.produce);
    expect(aisleOf('dairy_eggs', 'Eggs'), Aisle.dairy);
    for (final c in ['spices', 'condiments', 'oils_fats', 'legumes', 'grains_carbs', 'nuts_seeds', 'drinks']) {
      expect(aisleOf(c, 'x'), Aisle.pantry, reason: c);
    }
    expect(aisleOf('bakery', 'Baladi bread'), Aisle.bakery);
    expect(aisleOf('other', 'Foil'), Aisle.other);
    expect(aisleOf(null, 'Mystery'), Aisle.other);
    expect(aisleOf('produce', 'Frozen peas'), Aisle.frozen);
  });

  test('groupByAisle: shopping order, headers only for aisles that have items, A-Z inside', () {
    final lookup = CategoryLookup([
      ingredient('ing-tomato', 'Tomato', 'produce'),
      ingredient('ing-cumin', 'Cumin', 'spices'),
      ingredient('ing-eggs', 'Eggs', 'dairy_eggs'),
      ingredient('ing-cucumber', 'Cucumber', 'produce'),
    ]);
    final groups = groupByAisle([item('Tomato', ing: 'ing-tomato'), item('Cumin', ing: 'ing-cumin'), item('Eggs', ing: 'ing-eggs'), item('Cucumber', ing: 'ing-cucumber'), item('Foil'), item('cucumber extra')], lookup);
    expect([for (final g in groups) g.$1], [Aisle.produce, Aisle.dairy, Aisle.pantry, Aisle.other]);
    expect([for (final i in groups.first.$2) i.name], ['Cucumber', 'Tomato']);
    expect(groups.last.$2.map((i) => i.name), ['Foil', 'cucumber extra']..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
  });

  test('manual items without an ingredient id fall back to the name', () {
    final lookup = CategoryLookup([ingredient('ing-lemon', 'Lemon', 'produce')]);
    expect(lookup.aisle(item('lemon')), Aisle.produce);
  });
}
