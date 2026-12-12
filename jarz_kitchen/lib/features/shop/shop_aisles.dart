// Aisle grouping of the grocery list (pure Dart): produce, dairy & eggs, pantry & spices,
// bakery, frozen, other. The aisle comes from the ingredient's category (ingredients table).
import '../../core/db/database.dart';
import 'shopping_generator.dart' show normName;

enum Aisle { produce, dairy, pantry, bakery, frozen, other }

const aisleTitleEn = {
  Aisle.produce: 'Produce',
  Aisle.dairy: 'Dairy & eggs',
  Aisle.pantry: 'Pantry & spices',
  Aisle.bakery: 'Bakery',
  Aisle.frozen: 'Frozen',
  Aisle.other: 'Other',
};

const aisleTitleAr = {
  Aisle.produce: 'خضار وفاكهة',
  Aisle.dairy: 'ألبان وبيض',
  Aisle.pantry: 'بقالة وتوابل',
  Aisle.bakery: 'مخبوزات',
  Aisle.frozen: 'مجمدات',
  Aisle.other: 'أخرى',
};

/// Aisle of an ingredient category (the values of the ingredients seed), refined by name:
/// anything called "frozen" goes to Frozen whatever its category.
Aisle aisleOf(String? category, String name) {
  if (RegExp(r'frozen|مجمد', caseSensitive: false).hasMatch(name)) return Aisle.frozen;
  switch ((category ?? '').toLowerCase()) {
    case 'produce':
    case 'herbs':
    case 'vegetable':
    case 'vegetables':
    case 'fruit':
      return Aisle.produce;
    case 'dairy_eggs':
    case 'dairy':
    case 'eggs':
      return Aisle.dairy;
    case 'spices':
    case 'condiments':
    case 'oils_fats':
    case 'legumes':
    case 'grains_carbs':
    case 'nuts_seeds':
    case 'drinks':
    case 'pantry':
      return Aisle.pantry;
    case 'bakery':
    case 'bread':
      return Aisle.bakery;
    case 'frozen':
      return Aisle.frozen;
    default:
      return Aisle.other;
  }
}

/// Category lookup of the shopping items: by ingredient id, else by normalised name.
class CategoryLookup {
  final Map<String, String> _byId;
  final Map<String, String> _byName;
  CategoryLookup._(this._byId, this._byName);

  factory CategoryLookup(Iterable<Ingredient> ings) => CategoryLookup._(
        {for (final i in ings) i.id: i.category},
        {for (final i in ings) normName(i.nameEn): i.category},
      );

  Aisle aisle(ShoppingItem i) {
    final cat = (i.ingredientId == null ? null : _byId[i.ingredientId]) ?? _byName[normName(i.name)];
    return aisleOf(cat, i.name);
  }
}

/// [items] grouped by aisle in shopping order (empty aisles left out), each group A-Z.
List<(Aisle, List<ShoppingItem>)> groupByAisle(List<ShoppingItem> items, CategoryLookup lookup) {
  final by = <Aisle, List<ShoppingItem>>{};
  for (final i in items) {
    (by[lookup.aisle(i)] ??= []).add(i);
  }
  return [
    for (final a in Aisle.values)
      if (by[a] != null) (a, [...by[a]!]..sort((x, y) => x.name.toLowerCase().compareTo(y.name.toLowerCase()))),
  ];
}
