// Pure Dart: turns scraped / AI recipe data into an editable draft, maps ingredient lines to the
// pantry's Ingredients and flags household exclusions.
import '../../core/models/models.dart';
import 'jsonld_recipe.dart';

/// Minimal view of an Ingredient row for matching (keeps the matcher testable).
class IngredientRef {
  const IngredientRef(this.id, this.nameEn, [this.nameAr]);
  final String id;
  final String nameEn;
  final String? nameAr;
}

// ---------------------------------------------------------------- exclusions

const _exclusionPatterns = <String, String>{
  'oats': r'oats?|oatmeal|rolled oats',
  'quinoa': r'quinoa',
  'bulgur': r'bulgu?r|burghul',
  'wheat bran': r'bran',
  'pork': r'pork|bacon|ham|prosciutto|pancetta|chorizo|lard',
  'alcohol': r'wine|beer|mirin|sake|vodka|rum|brandy|bourbon|whisk(?:e)?y|liqueur',
  'cabbage': r'cabbage|coleslaw|slaw|sauerkraut|kimchi',
  'mushroom': r'mushrooms?',
  'okra': r'okra',
  'molokhia': r'molokh?ia|mulukhiyah?|jute',
  'capers': r'capers?',
  'scallion / spring onion': r'scallions?|spring onions?|green onions?',
  'salmon': r'salmon',
  'canned tuna / sardines': r'tuna|sardines?',
  'liver': r'liver',
};

/// Household exclusion warnings found in [text] (one entry per kind, with the matched word).
List<String> findExclusions(String text) {
  final out = <String>[];
  final lower = text.toLowerCase();
  _exclusionPatterns.forEach((label, pat) {
    final m = RegExp('\\b(?:$pat)\\b').firstMatch(lower);
    if (m != null) out.add('Contains ${m.group(0)} ($label): not for this household');
  });
  return out;
}

// ---------------------------------------------------------------- line parsing

const _vulgar = {'½': 0.5, '¼': 0.25, '¾': 0.75, '⅓': 1 / 3, '⅔': 2 / 3, '⅛': 0.125};

double? _parseQty(String s) {
  var t = s.trim();
  if (t.isEmpty) return null;
  _vulgar.forEach((k, v) => t = t.replaceAll(k, ' $v '));
  var total = 0.0;
  var any = false;
  for (final part in t.split(RegExp(r'\s+'))) {
    if (part.isEmpty) continue;
    final f = RegExp(r'^(\d+)/(\d+)$').firstMatch(part);
    if (f != null) {
      total += int.parse(f.group(1)!) / int.parse(f.group(2)!);
      any = true;
    } else {
      final d = double.tryParse(part);
      if (d == null) return any ? total : null;
      total += d;
      any = true;
    }
  }
  return any ? total : null;
}

class _Unit {
  const _Unit(this.unit, this.factor);
  final String unit;
  final double factor;
}

const _units = <String, _Unit>{
  'g': _Unit('g', 1), 'gram': _Unit('g', 1), 'grams': _Unit('g', 1), 'gr': _Unit('g', 1),
  'kg': _Unit('g', 1000), 'kilogram': _Unit('g', 1000), 'kilograms': _Unit('g', 1000),
  'oz': _Unit('g', 28.35), 'ounce': _Unit('g', 28.35), 'ounces': _Unit('g', 28.35),
  'lb': _Unit('g', 454), 'lbs': _Unit('g', 454), 'pound': _Unit('g', 454), 'pounds': _Unit('g', 454),
  'ml': _Unit('ml', 1), 'milliliter': _Unit('ml', 1), 'millilitre': _Unit('ml', 1),
  'l': _Unit('ml', 1000), 'liter': _Unit('ml', 1000), 'litre': _Unit('ml', 1000),
  'cup': _Unit('ml', 240), 'cups': _Unit('ml', 240),
  'tbsp': _Unit('tbsp', 1), 'tablespoon': _Unit('tbsp', 1), 'tablespoons': _Unit('tbsp', 1), 'tbs': _Unit('tbsp', 1),
  'tsp': _Unit('tsp', 1), 'teaspoon': _Unit('tsp', 1), 'teaspoons': _Unit('tsp', 1),
  'pc': _Unit('pc', 1), 'pcs': _Unit('pc', 1), 'piece': _Unit('pc', 1), 'pieces': _Unit('pc', 1),
  'clove': _Unit('pc', 1), 'cloves': _Unit('pc', 1),
};

/// "1 1/2 tbsp olive oil, divided" -> IngredientLine(qty 1.5, unit tbsp, name "olive oil", note "divided").
IngredientLine parseIngredientLine(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  final m = RegExp(r'^([\d½¼¾⅓⅔⅛][\d\s/.½¼¾⅓⅔⅛]*)(?:\s*[-–]\s*[\d/.]+)?\s+(.*)$').firstMatch(s);
  double? qty;
  String? unit;
  if (m != null) {
    qty = _parseQty(m.group(1)!);
    s = m.group(2)!;
    final um = RegExp(r'^([A-Za-z]+)\.?\s+(.*)$').firstMatch(s);
    if (um != null && _units.containsKey(um.group(1)!.toLowerCase())) {
      final u = _units[um.group(1)!.toLowerCase()]!;
      unit = u.unit;
      if (qty != null) qty = double.parse((qty * u.factor).toStringAsFixed(2));
      s = um.group(2)!.replaceFirst(RegExp(r'^of\s+', caseSensitive: false), '');
    } else if (qty != null) {
      unit = 'pc';
    }
  }
  String? note;
  final comma = s.indexOf(',');
  if (comma > 0) {
    note = s.substring(comma + 1).trim();
    s = s.substring(0, comma);
  }
  final paren = RegExp(r'\(([^)]*)\)').firstMatch(s);
  if (paren != null) {
    note = [if (note != null && note.isNotEmpty) note, paren.group(1)!].join('; ');
    s = s.replaceAll(RegExp(r'\s*\([^)]*\)'), '');
  }
  s = s.trim();
  if (s.isEmpty) s = raw.trim();
  return IngredientLine(name: s, qty: qty, unit: unit ?? (qty == null ? 'to_taste' : null), note: (note ?? '').isEmpty ? null : note);
}

// ---------------------------------------------------------------- matching

const _stop = {'fresh', 'chopped', 'large', 'small', 'medium', 'finely', 'sliced', 'diced', 'minced', 'a', 'of', 'the', 'and', 'or', 'whole', 'raw', 'extra', 'virgin',
  // quantities / units: never part of an ingredient's name
  'g', 'gr', 'gram', 'kg', 'kilogram', 'mg', 'ml', 'l', 'liter', 'litre', 'oz', 'lb', 'tbsp', 'tbs', 'tablespoon', 'tsp',
  'teaspoon', 'cup', 'pc', 'pcs', 'piece', 'pinch', 'clove', 'dash', 'handful', 'bunch', 'can', 'pack', 'slice', 'stick',
  'to', 'taste', 'for', 'serving'};

/// One-word names that are too generic to match a longer pantry name ("oil" is not "olive oil").
const _generic = {'oil', 'sauce', 'paste', 'powder', 'cheese', 'flour', 'vinegar', 'stock', 'juice', 'seed', 'spice', 'salt', 'pepper'};

Set<String> _tokens(String s) {
  final out = <String>{};
  final cleaned = s.toLowerCase().replaceAll('yoghurt', 'yogurt').replaceAll(RegExp(r'[^a-z؀-ۿ\s]'), ' ');
  for (final w in cleaned.split(RegExp(r'\s+'))) {
    if (w.isEmpty || _stop.contains(w)) continue;
    var t = w;
    if (t.length > 4 && t.endsWith('ies')) {
      t = '${t.substring(0, t.length - 3)}y';
    } else if (t.length > 3 && t.endsWith('es') && (t.endsWith('ches') || t.endsWith('shes') || t.endsWith('oes'))) {
      t = t.substring(0, t.length - 2);
    } else if (t.length > 3 && t.endsWith('s') && !t.endsWith('ss')) {
      t = t.substring(0, t.length - 1);
    }
    out.add(t);
  }
  return out;
}

double matchScore(String a, String b) {
  final ta = _tokens(a), tb = _tokens(b);
  if (ta.isEmpty || tb.isEmpty) return 0;
  final common = ta.intersection(tb).length;
  if (common == 0) return 0;
  final mn = ta.length < tb.length ? ta.length : tb.length;
  final mx = ta.length > tb.length ? ta.length : tb.length;
  if (mn == 1 && mx > 1) {
    // "oil" must not match "olive oil", but "yogurt" may match "greek yogurt" (head noun, not generic).
    final shortTok = (ta.length < tb.length ? ta : tb).first;
    final longer = ta.length < tb.length ? b : a;
    final head = _tokens(longer).last;
    return (mx == 2 && head == shortTok && !_generic.contains(shortTok)) ? 0.75 : 0.5;
  }
  return 0.5 * common / mx + 0.5 * common / mn;
}

/// Best pantry ingredient for [name], or null when nothing is close enough.
IngredientRef? matchIngredient(String name, List<IngredientRef> pantry, {double threshold = 0.7}) {
  IngredientRef? best;
  var bestScore = 0.0;
  for (final p in pantry) {
    var sc = matchScore(name, p.nameEn);
    final ar = p.nameAr;
    if (ar != null && ar.isNotEmpty) {
      if (ar.trim() == name.trim()) {
        sc = 1;
      } else {
        final a2 = matchScore(name, ar);
        if (a2 > sc) sc = a2;
      }
    }
    if (sc > bestScore) {
      bestScore = sc;
      best = p;
    }
  }
  return bestScore >= threshold ? best : null;
}

// ---------------------------------------------------------------- draft

class DraftLine {
  DraftLine(this.line);
  IngredientLine line;
  bool get matched => line.ingredientId != null;
}

class ImportDraft {
  ImportDraft({
    required this.name,
    this.lines = const [],
    this.steps = const [],
    this.warnings = const [],
    this.sourceUrl,
    this.summary,
    this.activeMin,
    this.totalMin,
    this.yieldText,
    this.photoUrl,
    this.mealType = 'dinner',
    this.proteinType,
    this.tradition,
    this.heat = 1,
    this.tags = const [],
  });

  String name;
  List<DraftLine> lines;
  List<String> steps;
  List<String> warnings;
  String? sourceUrl;
  String? summary;
  int? activeMin;
  int? totalMin;
  String? yieldText;
  String? photoUrl;
  String mealType;
  String? proteinType;
  String? tradition;
  int heat;
  List<String> tags;

  /// Re-runs ingredient matching and exclusion checks (call after edits).
  void refresh(List<IngredientRef> pantry, {List<String> extraWarnings = const []}) {
    for (final l in lines) {
      if (l.line.ingredientId == null) {
        final m = matchIngredient(l.line.name, pantry);
        if (m != null) {
          l.line = IngredientLine(
              ingredientId: m.id, name: l.line.name, qty: l.line.qty, unit: l.line.unit, note: l.line.note, group: l.line.group, finisher: l.line.finisher);
        }
      }
    }
    final text = [name, ...lines.map((l) => l.line.name), ...steps].join('\n');
    final seen = <String>{};
    final pantryWarn = RegExp(r'ingredient line.{0,4} (?:are|is) not in the pantry');
    final missing = lines.where((l) => !l.matched).length;
    warnings = [
      ...extraWarnings.where((w) => !pantryWarn.hasMatch(w) && seen.add(w)),
      ...findExclusions(text).where(seen.add),
      if (yieldText != null) 'Quantities are as written in the source ($yieldText). Scale to 3 portions.',
      if (missing > 0) missing == 1 ? '1 ingredient line is not in the pantry yet.' : '$missing ingredient lines are not in the pantry yet.',
    ];
    proteinType ??= guessProteinType(lines.map((l) => l.line.name));
  }

  Map<String, dynamic> toDishJson() => {
        'name': name,
        'mealType': mealType,
        if (proteinType != null) 'proteinType': proteinType,
        if (tradition != null) 'tradition': tradition,
        'heat': heat,
        if (activeMin != null) 'activeMin': activeMin,
        if (totalMin != null) 'totalMin': totalMin,
        if (summary != null) 'summary': summary,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
        if (photoUrl != null) 'photoUrl': photoUrl,
        'ingredients': [for (final l in lines) l.line.toJson()],
        'steps': [for (final s in steps) CookStep(text: s).toJson()],
        'tags': tags,
      };

  static ImportDraft fromParsed(ParsedRecipe r, List<IngredientRef> pantry) {
    final d = ImportDraft(
      name: r.name,
      lines: [for (final s in r.ingredients) DraftLine(parseIngredientLine(s))],
      steps: r.steps,
      sourceUrl: r.sourceUrl,
      summary: r.description,
      activeMin: r.activeMin ?? r.cookMin,
      totalMin: r.totalMin,
      yieldText: r.yieldText,
      photoUrl: r.imageUrl,
    );
    d.refresh(pantry);
    return d;
  }

  /// From a seed-shaped dish map (backend `import-recipe` reply, or a saved ImportJob result).
  static ImportDraft fromDishJson(Map<String, dynamic> j, List<IngredientRef> pantry, {List<String> warnings = const []}) {
    final ings = (j['ingredients'] as List? ?? const []).whereType<Map>().map((m) => IngredientLine.fromJson(Map<String, dynamic>.from(m)));
    final steps = (j['steps'] as List? ?? const [])
        .map((e) => e is Map ? (e['text'] ?? '').toString() : e.toString())
        .where((s) => s.trim().isNotEmpty)
        .toList();
    final d = ImportDraft(
      name: (j['name'] ?? 'Imported recipe').toString(),
      lines: [for (final i in ings) DraftLine(i)],
      steps: steps,
      sourceUrl: j['sourceUrl'] as String?,
      summary: j['summary'] as String?,
      activeMin: (j['activeMin'] as num?)?.round(),
      totalMin: (j['totalMin'] as num?)?.round(),
      photoUrl: j['photoUrl'] as String?,
      mealType: (j['mealType'] as String?) ?? 'dinner',
      proteinType: j['proteinType'] as String?,
      tradition: j['tradition'] as String?,
      heat: (j['heat'] as num?)?.round() ?? 1,
      tags: (j['tags'] as List? ?? const []).map((e) => e.toString()).toList(),
    );
    d.refresh(pantry, extraWarnings: warnings);
    return d;
  }
}

String? guessProteinType(Iterable<String> names) {
  final all = names.join(' ').toLowerCase();
  bool has(String p) => RegExp('\\b(?:$p)\\b').hasMatch(all);
  if (has('chicken')) return 'chicken';
  if (has('lamb|mutton')) return 'lamb';
  if (has('beef|steak|tenderloin|veal|brisket|sirloin')) return 'beef';
  if (has('shrimps?|prawns?')) return 'shrimp';
  if (has('calamari|squid|cuttlefish|mussels?|seafood')) return 'seafood';
  if (has('fish|sea bass|sea bream|tilapia|cod|sole|snapper|haddock')) return 'fish';
  if (has('eggs?')) return 'eggs';
  if (has('chickpeas?|lentils?|beans?|ful|fava')) return 'legumes';
  return null;
}

// ---------------------------------------------------------------- plain text

/// Very small heuristic for pasted recipe text: needs an "Ingredients" heading.
ParsedRecipe? parseRecipeText(String text) {
  final lines = text.split(RegExp(r'\r?\n')).map((l) => l.trim()).toList();
  final ingHead = RegExp(r'^(ingredients?|what you.ll need)\s*:?$', caseSensitive: false);
  final stepHead = RegExp(r'^(method|directions?|instructions?|steps?|preparation)\s*:?$', caseSensitive: false);
  final i = lines.indexWhere(ingHead.hasMatch);
  if (i < 0) return null;
  var j = lines.indexWhere(stepHead.hasMatch, i + 1);
  final ings = <String>[], steps = <String>[];
  final stop = j < 0 ? lines.length : j;
  for (var k = i + 1; k < stop; k++) {
    final l = lines[k].replaceFirst(RegExp(r'^[-*•\u2022]\s*'), '');
    if (l.isNotEmpty) ings.add(l);
  }
  if (j >= 0) {
    for (var k = j + 1; k < lines.length; k++) {
      final l = lines[k].replaceFirst(RegExp(r'^(\d+[.)]|[-*•])\s*'), '');
      if (l.isNotEmpty) steps.add(l);
    }
  }
  final name = lines.firstWhere((l) => l.isNotEmpty, orElse: () => 'Imported recipe');
  return ParsedRecipe(name: ingHead.hasMatch(name) ? 'Imported recipe' : name, ingredients: ings, steps: steps);
}

IngredientLine copyLine(IngredientLine l, {String? name, double? qty, String? unit, String? ingredientId}) => IngredientLine(
      ingredientId: ingredientId,
      name: name ?? l.name,
      nameAr: l.nameAr,
      qty: qty,
      unit: unit,
      note: l.note,
      group: l.group,
      finisher: l.finisher,
    );
