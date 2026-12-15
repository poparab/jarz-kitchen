// Pure shopping-list logic: plan entries -> needs (no database access here).
import 'dart:math' as math;

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart' show addDays, dateOnly;
import '../freezer/freezer_logic.dart' show bagIsActive, isCommissaryStockBag;
import '../prep/prep_list.dart' show isAssembly, isReheatEntry, reheatShare;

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

/// Grams per ml for an ingredient bought by weight but written in ml (default 1, like water or
/// oil). Bones for broth: about 500 g of bones makes a litre.
const _gramsPerMl = {'ing-bones-broth': 0.5};

/// Grams in one teaspoon and one tablespoon, for a spice or an oil bought by weight.
const gramsPerTsp = 5.0;
const gramsPerTbsp = 15.0;

/// A line quantity in the ingredient's own buying unit ([toUnit]: g or ml) when it can be
/// converted without guessing wildly: spoons, and g <-> ml. Null when it cannot.
double? toBuyingUnit(double q, String from, String toUnit, Ingredient ing) {
  if (from == toUnit) return q;
  final spoon = switch (from) { 'tsp' => gramsPerTsp, 'tbsp' => gramsPerTbsp, _ => null };
  if (spoon != null && (toUnit == 'g' || toUnit == 'ml')) return q * spoon;
  final d = _gramsPerMl[ing.id] ?? 1.0;
  if (from == 'ml' && toUnit == 'g') return q * d;
  if (from == 'g' && toUnit == 'ml') return q / d;
  // A whole spice (cinnamon stick, cardamom pod, bay leaf, clove) with no weight on file: about 3 g.
  if (from == 'pc' && toUnit == 'g' && ing.category == 'spices' && (ing.gramsPerPiece ?? 0) <= 0) return q * spicePieceGrams;
  return null;
}

/// Weight assumed for one whole spice when the ingredient has no grams-per-piece.
const spicePieceGrams = 3.0;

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

  /// Needed only after the shopping was (partly) done: stored with [addedAfterShoppingNote] (R3-U3).
  final bool after;
  const Need({
    required this.key,
    this.ingredientId,
    required this.name,
    this.nameAr,
    this.qty,
    required this.unit,
    required this.shop,
    this.after = false,
  });

  Need copyWith({double? qty, bool? after}) =>
      Need(key: key, ingredientId: ingredientId, name: name, nameAr: nameAr, qty: qty ?? this.qty, unit: unit, shop: shop, after: after ?? this.after);
}

/// The note stored on a shopping row that was added after the week's shopping started; the Shop screen shows these
/// in their own "Added after shopping" group.
const addedAfterShoppingNote = 'added-after-shopping';

bool isAddedAfterShopping(ShoppingItem i) => i.note == addedAfterShoppingNote;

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
/// Assembly dishes (tag `assembly`) list ONLY their own lines; their components are bought
/// through the weekly prep list ([ShoppingInputs.componentLines]), never from here.
List<IngredientLine> expandDishLines(Dish dish, Map<String, Component> components) {
  final own = decodeList(dish.ingredientsJson, IngredientLine.fromJson);
  if (own.isNotEmpty || isAssembly(dish)) return own;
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

bool _isRawProteinLine(IngredientLine l, Ingredient? ing) =>
    ing != null &&
    (const {'poultry', 'red_meat', 'seafood'}.contains(ing.category) ||
        const {'butcher', 'chicken_shop', 'fish_shop'}.contains(ing.defaultShop));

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
  final List<FreezerBag> freezerBags;
  final bool includeBuffer;

  /// Scaled ingredient lines of the component batches the week's prep list makes (already net of
  /// the active prep stock). Added once on top of the assembly dishes' own lines.
  final List<IngredientLine> componentLines;
  const ShoppingInputs({
    required this.weekStart,
    required this.entries,
    required this.dishes,
    this.components = const {},
    this.ingredients = const [],
    this.pantry = const [],
    this.freezerBags = const [],
    this.includeBuffer = false,
    this.componentLines = const [],
  });
}

/// Plan entries of the prep week that need shopping.
List<PlanEntry> weekEntries(List<PlanEntry> all, DateTime weekStart) {
  final from = DateTime(weekStart.year, weekStart.month, weekStart.day);
  final to = addDays(from, 7);
  return all
      .where((e) =>
          !e.deleted &&
          e.dishId != null &&
          !skippedStatuses.contains(e.status) &&
          !e.day.isBefore(from) &&
          e.day.isBefore(to))
      .toList();
}

/// Ingredient flag for things that are always at home (tap water): never on the shopping list (R5-B6).
const alwaysThereFlag = 'always_there';

GeneratedList generateNeeds(ShoppingInputs inp) {
  final notes = <String>[];
  final byId = {for (final i in inp.ingredients) i.id: i};
  final byName = <String, Ingredient>{};
  for (final i in inp.ingredients) {
    byName.putIfAbsent(normName(i.nameEn), () => i);
  }

  final dishList = <Dish>[];
  // "Cook once, eat twice": a reheat lunch adds a third of the dish (4/3 in total) and belongs
  // to the week of the day it is cooked (the day before).
  final scales = <Dish, double>{};
  final from = DateTime(inp.weekStart.year, inp.weekStart.month, inp.weekStart.day);
  final to = addDays(from, 7);
  for (final e in inp.entries) {
    if (e.deleted || e.dishId == null || skippedStatuses.contains(e.status)) continue;
    final reheat = isReheatEntry(e);
    final cook = reheat ? addDays(e.day, -1) : e.day;
    final cd = DateTime(cook.year, cook.month, cook.day);
    if (cd.isBefore(from) || !cd.isBefore(to)) continue;
    final d = inp.dishes[e.dishId];
    if (d == null) continue;
    if (reheat) {
      scales[d] = (scales[d] ?? 0) + reheatShare;
    } else {
      dishList.add(d);
    }
  }
  final extra = <(Dish, double)>[
    for (final en in scales.entries) (en.key, en.value),
  ];

  final bufferDishes = <Dish>[];
  if (inp.includeBuffer) {
    final kebab = dishList.where(_isKebab).firstOrNull;
    final chicken = dishList.where(_isChicken).firstOrNull;
    if (kebab != null) {
      bufferDishes.add(kebab);
      notes.add('Buffer: +1 kebab log (${kebab.name})');
    }
    if (chicken != null) {
      bufferDishes.add(chicken);
      notes.add('Buffer: +1 marinated chicken (${chicken.name})');
    }
    if (kebab == null && chicken == null) {
      notes.add('Buffer: no kebab or chicken dish in this week to double');
    }
  }

  final totals = <String, _Acc>{};
  void addLine(IngredientLine l, double scale) {
      final (u0, f) = normUnit(l.unit);
      if (u0 == 'to_taste' || l.name.trim().isEmpty) return;
      final ing = (l.ingredientId != null ? byId[l.ingredientId] : null) ?? byName[normName(l.name)];
      var unit = u0;
      double? qty = l.qty == null ? null : l.qty! * f * scale;
      if (qty != null && ing != null) {
        final (iu, _) = normUnit(ing.unit);
        if ((iu == 'g' || iu == 'pc' || iu == 'ml') && unit != iu) {
          final c = (iu == 'pc' ? null : toBuyingUnit(qty, unit, iu, ing)) ?? convertQty(qty, unit, iu, ing);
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

  final stockPool = <String, List<FreezerBag>>{};
  for (final b in inp.freezerBags) {
    if (b.deleted || !bagIsActive(b) || b.emergencyBuffer || b.dishId == null) continue;
    if (!isCommissaryStockBag(b) && !dateOnly(b.packedOn).isBefore(from)) continue;
    stockPool.putIfAbsent(b.dishId!, () => []).add(b);
  }
  for (final list in stockPool.values) {
    list.sort((a, b) => a.packedOn.compareTo(b.packedOn));
  }

  for (final d in dishList) {
    final pool = stockPool[d.id];
    final fromStock = pool != null && pool.isNotEmpty;
    if (fromStock) {
      pool.removeAt(0);
      notes.add('From freezer stock: ${d.name} (protein skipped)');
    }
    for (final l in expandDishLines(d, inp.components)) {
      if (fromStock) {
        final ing = byId[l.ingredientId] ?? byName[normName(l.name)];
        if (_isRawProteinLine(l, ing)) continue;
      }
      addLine(l, 1);
    }
  }
  for (final d in bufferDishes) {
    for (final l in expandDishLines(d, inp.components)) {
      addLine(l, 1);
    }
  }
  for (final (d, scale) in extra) {
    for (final l in expandDishLines(d, inp.components)) {
      addLine(l, scale);
    }
  }
  for (final l in inp.componentLines) {
    addLine(l, 1);
  }

  final needs = <Need>[];
  for (final a in totals.values) {
    // R5-B6: tap water (and anything else flagged always_there) is never bought, so it is never a shopping row
    if (a.ing != null && decodeStrings(a.ing!.flagsJson).contains(alwaysThereFlag)) continue;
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

/// "qty|unit|shop" of a shopping row: what the generator wrote, and what the row holds now (R7-B3).
String shopRowSig(double? qty, String? unit, String shop) => '${qty == null ? '' : qty.toStringAsFixed(3)}|${unit ?? ''}|$shop';

/// What a plan entry's status means for the list: only skipped / eaten-out dinners change it. Cooking a dinner does not
/// (R7-B3), so it never triggers a refresh.
String shopStatusOf(String status) => skippedStatuses.contains(status) ? 'off' : 'on';

bool _sameQty(double? a, double? b) => a == null || b == null ? a == b : (a - b).abs() < 0.0005;

/// Manual items are never touched; ticked generated items are kept even if no longer needed.
///
/// R3-U3: once any generated row is ticked (the shopping started), what the plan needs beyond it is a separate
/// row marked [addedAfterShoppingNote]: a new ingredient is inserted marked, and when an already bought row's
/// need grew, only the difference becomes a marked row (the bought row keeps what was bought, nothing is bought twice).
///
/// R7-B3: a row is updated only when its quantity, unit, shop or "added after" mark really differs from the need,
/// and never when the household changed it by hand: [generated] maps a row id to the [shopRowSig] the generator last
/// wrote; a row that no longer matches it was edited and is left alone.
MergePlan planMerge(List<ShoppingItem> existing, List<Need> needs, {Map<String, String> generated = const {}}) {
  final rows = [for (final i in existing) if (!i.deleted && !i.manual) i];
  final started = rows.any((i) => i.checked);
  final base = <String, ShoppingItem>{};
  final delta = <String, ShoppingItem>{};
  for (final i in rows) {
    final k = itemKey(i.ingredientId, i.name, i.unit);
    if (isAddedAfterShopping(i)) {
      delta.putIfAbsent(k, () => i);
    } else {
      base.putIfAbsent(k, () => i);
    }
  }
  bool edited(ShoppingItem r) {
    final g = generated[r.id];
    return g != null && g != shopRowSig(r.qty, r.unit, r.shop);
  }

  bool differs(ShoppingItem r, Need n) =>
      !_sameQty(r.qty, n.qty) || (r.unit ?? '') != n.unit || r.shop != n.shop || isAddedAfterShopping(r) != n.after;

  final insert = <Need>[];
  final update = <String, Need>{};
  final matched = <String>{};
  void put(ShoppingItem r, Need n) {
    if (!edited(r) && differs(r, n)) update[r.id] = n;
  }

  for (final n in needs) {
    final b = base[n.key];
    final d = delta[n.key];
    if (b == null && d == null) {
      insert.add(started ? n.copyWith(after: true) : n);
      continue;
    }
    if (b == null) {
      // only the marked row is left (the base row was removed): it carries the whole need
      put(d!, n.copyWith(after: true));
      matched.add(d.id);
      continue;
    }
    matched.add(b.id);
    final bought = b.checked && n.qty != null && b.qty != null && n.qty! > b.qty! + (n.unit == 'g' || n.unit == 'ml' ? 5 : 0.5);
    if (!bought) {
      put(b, n);
      if (d != null) matched.remove(d.id); // folded back into the base row, dropped below
      continue;
    }
    // bought already: the base row keeps what was bought; the rest is a marked row
    final rest = n.qty! - b.qty!;
    if (d != null) {
      put(d, n.copyWith(qty: rest, after: true));
      matched.add(d.id);
    } else {
      insert.add(n.copyWith(qty: rest, after: true));
    }
  }
  final delete = [
    for (final i in rows)
      if (!matched.contains(i.id) && !i.checked) i.id,
  ];
  return MergePlan(insert, update, delete);
}
