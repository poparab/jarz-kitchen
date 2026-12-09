// Pure Dart: extract a schema.org Recipe from a web page's JSON-LD.
import 'dart:convert';

class ParsedRecipe {
  const ParsedRecipe({
    required this.name,
    this.description,
    this.ingredients = const [],
    this.steps = const [],
    this.totalMin,
    this.activeMin,
    this.cookMin,
    this.yieldText,
    this.imageUrl,
    this.sourceUrl,
  });
  final String name;
  final String? description;
  final List<String> ingredients;
  final List<String> steps;
  final int? totalMin;
  final int? activeMin;
  final int? cookMin;
  final String? yieldText;
  final String? imageUrl;
  final String? sourceUrl;
}

/// ISO-8601 duration ("PT1H30M", "P0DT45M", "PT90S") to whole minutes; null when unparseable.
int? parseIsoDuration(String? s) {
  if (s == null) return null;
  final m = RegExp(r'^\s*P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+(?:\.\d+)?)H)?(?:(\d+(?:\.\d+)?)M)?(?:(\d+(?:\.\d+)?)S)?)?\s*$',
          caseSensitive: false)
      .firstMatch(s);
  if (m == null) return null;
  double g(int i) => m.group(i) == null ? 0 : double.parse(m.group(i)!);
  final minutes = g(1) * 7 * 24 * 60 + g(2) * 24 * 60 + g(3) * 60 + g(4) + g(5) / 60;
  if (minutes == 0 && m.group(0)!.trim().length <= 2) return null;
  return minutes.round();
}

String _clean(String s) => s
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&#39;', "'")
    .replaceAll('&quot;', '"')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

bool _isRecipe(Map m) {
  final t = m['@type'];
  if (t is String) return t.toLowerCase() == 'recipe';
  if (t is List) return t.any((e) => e.toString().toLowerCase() == 'recipe');
  return false;
}

Map? _findRecipe(Object? node) {
  if (node is List) {
    for (final e in node) {
      final r = _findRecipe(e);
      if (r != null) return r;
    }
  } else if (node is Map) {
    if (_isRecipe(node)) return node;
    for (final key in ['@graph', 'mainEntity', 'mainEntityOfPage', 'itemListElement', 'item']) {
      if (node[key] != null) {
        final r = _findRecipe(node[key]);
        if (r != null) return r;
      }
    }
  }
  return null;
}

void _collectSteps(Object? node, List<String> out) {
  if (node == null) return;
  if (node is String) {
    for (final line in node.split(RegExp(r'\r?\n'))) {
      final c = _clean(line);
      if (c.isNotEmpty) out.add(c);
    }
  } else if (node is List) {
    for (final e in node) {
      _collectSteps(e, out);
    }
  } else if (node is Map) {
    final type = node['@type']?.toString().toLowerCase() ?? '';
    if (type.contains('howtosection') || node['itemListElement'] != null) {
      _collectSteps(node['itemListElement'], out);
    } else {
      final t = node['text'] ?? node['name'];
      if (t != null) _collectSteps(t.toString(), out);
    }
  }
}

String? _yield(Object? y) {
  if (y == null) return null;
  if (y is List) {
    final parts = y.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    // Prefer the entry that mentions "serv"; else the first.
    return parts.firstWhere((e) => e.toLowerCase().contains('serv'), orElse: () => parts.isEmpty ? '' : parts.first);
  }
  final s = y.toString().trim();
  if (s.isEmpty) return null;
  return RegExp(r'^\d+(\.\d+)?$').hasMatch(s) ? '$s servings' : s;
}

String? _image(Object? i) {
  if (i == null) return null;
  if (i is String) return i;
  if (i is List) return i.isEmpty ? null : _image(i.first);
  if (i is Map) return i['url']?.toString();
  return null;
}

ParsedRecipe? recipeFromJsonLd(Object? json, {String? sourceUrl}) {
  final m = _findRecipe(json);
  if (m == null) return null;
  final name = _clean((m['name'] ?? '').toString());
  final ings = <String>[];
  final raw = m['recipeIngredient'] ?? m['ingredients'];
  if (raw is List) {
    for (final e in raw) {
      final c = _clean(e.toString());
      if (c.isNotEmpty) ings.add(c);
    }
  } else if (raw is String) {
    _collectSteps(raw, ings);
  }
  final steps = <String>[];
  _collectSteps(m['recipeInstructions'], steps);
  final total = parseIsoDuration(m['totalTime']?.toString());
  final prep = parseIsoDuration(m['prepTime']?.toString());
  final cook = parseIsoDuration(m['cookTime']?.toString());
  return ParsedRecipe(
    name: name.isEmpty ? 'Imported recipe' : name,
    description: m['description'] == null ? null : _clean(m['description'].toString()),
    ingredients: ings,
    steps: steps,
    totalMin: total ?? ((prep ?? 0) + (cook ?? 0) > 0 ? (prep ?? 0) + (cook ?? 0) : null),
    activeMin: prep,
    cookMin: cook,
    yieldText: _yield(m['recipeYield']),
    imageUrl: _image(m['image']),
    sourceUrl: sourceUrl,
  );
}

/// Finds the first schema.org Recipe in all `<script type="application/ld+json">` blocks.
ParsedRecipe? extractRecipeFromHtml(String html, {String? sourceUrl}) {
  final re = RegExp(r'''<script[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>(.*?)</script>''',
      caseSensitive: false, dotAll: true);
  for (final m in re.allMatches(html)) {
    var body = m.group(1)!.trim();
    body = body.replaceAll(RegExp(r'^\s*<!\[CDATA\[|\]\]>\s*$'), '').trim();
    try {
      final r = recipeFromJsonLd(jsonDecode(body), sourceUrl: sourceUrl);
      if (r != null) return r;
    } catch (_) {
      // malformed block: try the next one
    }
  }
  return null;
}
