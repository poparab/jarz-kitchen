// Pure shopping-list logic: plan entries -> needs (no database access here).
import 'dart:math' as math;

import '../../core/db/database.dart';
import '../../core/models/models.dart';

/// Shop keys stored in ShoppingItems.shop / Ingredients.defaultShop.
const shopKeys = ['butcher', 'chicken_shop', 'fish_shop', 'grocery'];

/// Plan-entry statuses that do not need shopping.
const skippedStatuses = {'skipped', 'eaten_out'};

/// Lower-case, strips parentheses and punctuation, collapses spaces.
String normName(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'\(.*?\)'), ' ')
    .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Canonical unit and the factor that converts a quantity into it.
(String, double) normUnit(String? unit) {
  switch ((unit ?? '').trim().toLowerCase()) {
    case 'g':
    case 'gram':
    case 'grams':
      return ('g', 1);
    case 'kg':
      return ('g', 1000);
    case 'ml':
      return ('ml', 1);
    case 'l':
    case 'lt':
    case 'liter':
      return ('ml', 1000);
    case 'pc':
    case 'pcs':
    case 'piece':
    case 'pieces':
      return ('pc', 1);
    case 'tbsp':
      return ('tbsp', 1);
    case 'tsp':
      return ('tsp', 1);
    case 'to_taste':
      return ('to_taste', 1);
    default:
      return ((unit ?? '').trim().toLowerCase(), 1);
  }
}

/// Convert [q] between g and pc using the ingredient's grams per piece.
double? convertQty(double q, String from, String to, Ingredient? ing) {
  if (from == to) return q;
  final gpp = ing?.gramsPerPiece;
  if (gpp == null || gpp <= 0) return null;
  if (from == 'pc' && to == 'g') return q * gpp;
  if (from == 'g' && to == 'pc') return q / gpp;
  return null;
}

/// One thing to buy.
class Need {
  final String key;
  final String? ingredientId;
  final String name;
  final String? nameAr;
  final double? qty; // null = "some" (no quantity known)
  final String unit; // '' when unknown
  final String shop;
  const Need({
    required this.key,
    this.ingredientId,
    required this.name,
    this.nameAr,
    this.qty,
    required this.unit,
    required this.shop,
  });
}

class GeneratedList {
  final List<Need> needs;
  final List<String> notes;
  const GeneratedList(this.needs, this.notes);
}

String lineKey(IngredientLine l) => l.ingredientId ?? 'n:${normName(l.name)}';

/// Key used to match a stored ShoppingItem with a Need.
String itemKey(String? ingredientId, String name, String? unit) =>
    '${ingredientId ?? 'n:${normName(name)}'}|${normUnit(unit).$1}';

/// All ingredient lines of a dish for one table. Seeded and imported dishes list every
/// ingredient themselves (component refs are links only), so component lines are added
/// only for a dish that has no ingredient lines of its own — otherwise near-duplicate
/// names ("tahini" vs "tahini paste") would be bought twice.
List<IngredientLine> expandDishLines(Dish dish, Map<String, Component> components) {
  final own = decodeList(dish.ingredientsJson, IngredientLine.fromJson);
  if (own.isNotEmpty) return own;
  final seen = own.map(lineKey).toSet();
  final names = own.map((l) => normName(l.name)).toSet();
  final out = [...own];
  for (final ref in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
    final c = components[ref.componentId];
    if (c == null) continue;
    for (final l in decodeList(c.ingredientsJson, IngredientLine.fromJson)) {
      if (seen.contains(lineKey(l)) || names.contains(normName(l.name))) continue;
      out.add(l);
    }
  }
  return out;
}

bool _isKebab(Dish d) {
  final hay = '${d.name} ${d.tagsJson}'.toLowerCase();
  return RegExp(r'kebab|kofta|kafta|kabab').hasMatch(hay);
}

bool _isChicken(Dish d) => (d.proteinType ?? '').toLowerCase().contains('chicken');

/// Rounds a needed quantity "up" to something you can actually buy.
double roundNeed(double qty, String unit, {required String shop, String? category}) {
  switch (unit) {
    case 'g':
      final cat = (category ?? '').toLowerCase();
      final coarse = shop != 'grocery' ||
          cat.contains('meat') ||
          cat.contains('produce') ||
          cat.contains('veg') ||
          cat.contains('fruit') ||
          cat.contains('herb') ||
          cat.contains('fish') ||
          cat.contains('seafood') ||
          cat.contains('poultry');
      if (coarse) return math.max(50, (qty / 50).ceil() * 50.0);
      if (qty >= 100) return (qty / 50).ceil() * 50.0;
      return math.max(10, (qty / 10).ceil() * 10.0);
    case 'ml':
      if (qty >= 100) return (qty / 50).ceil() * 50.0;
      return math.max(10, (qty / 10).ceil() * 10.0);
    case 'pc':
    case 'tbsp':
    case 'tsp':
      return qty.ceilToDouble();
    default:
      return (qty * 10).ceilToDouble() / 10;
  }
}

class ShoppingInputs {
  final List<PlanEntry> entries;
  final DateTime weekStart;
  final Map<String, Dish> dishes;
  final Map<String, Component> components;
  final List<Ingredient> ingredients;
  final List<PantryStock> pantry;
  final bool includeBuffer;
  const ShoppingInputs({
    required this.weekStart,
    required this.entries,
    required this.dishes,
    this.components = const {},
    this.ingredients = const [],
    this.pantry = const [],
    this.includeBuffer = false,
  });
}

/// Plan entries of the prep week that need shopping.
List<PlanEntry> weekEntries(List<PlanEntry> all, DateTime weekStart) {
  final from = DateTime(weekStart.year, weekStart.month, weekStart.day);
  final to = from.add(const Duration(days: 7));
  return all
      .where((e) =>
          !e.deleted &&
          e.dishId != null &&
          !skippedStatuses.contains(e.status) &&
          !e.day.isBefore(from) &&
          e.day.isBefore(to))
      .toList();
}

GeneratedList generateNeeds(ShoppingInputs inp) {
  final notes = <String>[];
  final byId = {for (final i in inp.ingredients) i.id: i};
  final byName = <String, Ingredient>{};
  for (final i in inp.ingredients) {
    byName.putIfAbsent(normName(i.nameEn), () => i);
  }

  final dishList = <Dish>[];
  for (final e in weekEntries(inp.entries, inp.weekStart)) {
    final d = inp.dishes[e.dishId];
    if (d != null) dishList.add(d);
  }

  if (inp.includeBuffer) {
    final kebab = dishList.where(_isKebab).firstOrNull;
    final chicken = dishList.where(_isChicken).firstOrNull;
    if (kebab != null) {
      dishList.add(kebab);
      notes.add('Buffer: +1 kebab log (${kebab.name})');
    }
    if (chicken != null) {
      dishList.add(chicken);
      notes.add('Buffer: +1 marinated chicken (${chicken.name})');
    }
    if (kebab == null && chicken == null) {
      notes.add('Buffer: no kebab or chicken dish in this week to double');
    }
  }

  final totals = <String, _Acc>{};
  for (final d in dishList) {
    for (final l in expandDishLines(d, inp.components)) {
      final (u0, f) = normUnit(l.unit);
      if (u0 == 'to_taste' || l.name.trim().isEmpty) continue;
      final ing = (l.ingredientId != null ? byId[l.ingredientId] : null) ?? byName[normName(l.name)];
      var unit = u0;
      double? qty = l.qty == null ? null : l.qty! * f;
      if (qty != null && ing != null) {
        final (iu, _) = normUnit(ing.unit);
        if ((iu == 'g' || iu == 'pc') && unit != iu) {
          final c = convertQty(qty, unit, iu, ing);
          if (c != null) {
            qty = c;
            unit = iu;
          }
        }
      }
      final id = ing?.id ?? l.ingredientId;
      final key = '${id ?? 'n:${normName(l.name)}'}|$unit';
      final acc = totals.putIfAbsent(
          key,
          () => _Acc(
                key: key,
                id: id,
                name: ing?.nameEn ?? l.name,
                nameAr: ing?.nameAr,
                unit: unit,
                ing: ing,
              ));
      if (qty == null) {
        acc.hasUnknown = true;
      } else {
        acc.qty += qty;
        acc.hasQty = true;
      }
    }
  }

  final needs = <Need>[];
  for (final a in totals.values) {
    final shop = shopKeys.contains(a.ing?.defaultShop) ? a.ing!.defaultShop : 'grocery';
    double? qty = a.hasQty ? a.qty : null;
    if (qty != null) {
      var have = 0.0;
      var covered = false;
      for (final s in inp.pantry) {
        if (s.deleted) continue;
        final same = (a.id != null && s.ingredientId == a.id) || normName(s.name) == normName(a.name);
        if (!same) continue;
        if (s.qty == null) {
          covered = true;
          break;
        }
        final (su, sf) = normUnit(s.unit);
        final c = convertQty(s.qty! * sf, su, a.unit, a.ing);
        if (c != null) have += c;
      }
      if (covered) continue;
      qty -= have;
      if (qty <= 0) continue;
      qty = roundNeed(qty, a.unit, shop: shop, category: a.ing?.category);
    } else {
      // No quantity known: skip if anything is in the pantry.
      final stocked = inp.pantry.any((s) =>
          !s.deleted && ((a.id != null && s.ingredientId == a.id) || normName(s.name) == normName(a.name)));
      if (stocked) continue;
    }
    needs.add(Need(key: a.key, ingredientId: a.id, name: a.name, nameAr: a.nameAr, qty: qty, unit: a.unit, shop: shop));
  }
  needs.sort((x, y) {
    final s = shopKeys.indexOf(x.shop).compareTo(shopKeys.indexOf(y.shop));
    return s != 0 ? s : x.name.toLowerCase().compareTo(y.name.toLowerCase());
  });
  return GeneratedList(needs, notes);
}

class _Acc {
  final String key;
  final String? id;
  final String name;
  final String? nameAr;
  final String unit;
  final Ingredient? ing;
  double qty = 0;
  bool hasQty = false;
  bool hasUnknown = false;
  _Acc({required this.key, this.id, required this.name, this.nameAr, required this.unit, this.ing});
}

/// What regenerate should do with the rows already stored for the week.
class MergePlan {
  final List<Need> toInsert;
  final Map<String, Need> toUpdate; // item id -> new need
  final List<String> toDelete; // item ids no longer needed
  const MergePlan(this.toInsert, this.toUpdate, this.toDelete);
}

/// Manual items are never touched; ticked generated items are kept even if no longer needed.
MergePlan planMerge(List<ShoppingItem> existing, List<Need> needs) {
  final generated = <String, ShoppingItem>{};
  for (final i in existing.where((i) => !i.deleted && !i.manual)) {
    generated.putIfAbsent(itemKey(i.ingredientId, i.name, i.unit), () => i);
  }
  final insert = <Need>[];
  final update = <String, Need>{};
  final matched = <String>{};
  for (final n in needs) {
    final hit = generated[n.key];
    if (hit == null) {
      insert.add(n);
    } else {
      update[hit.id] = n;
      matched.add(hit.id);
    }
  }
  final delete = [
    for (final i in existing.where((i) => !i.deleted && !i.manual))
      if (!matched.contains(i.id) && !i.checked) i.id,
  ];
  return MergePlan(insert, update, delete);
}
