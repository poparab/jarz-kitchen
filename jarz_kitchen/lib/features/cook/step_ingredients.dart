// Pure logic: which of a dish's ingredient lines does a step's text mention?
import '../../core/models/models.dart';
import '../shop/shopping_generator.dart' show lineKey;
import 'cook_dedupe.dart';

const _generic = {'fresh', 'dried', 'ground', 'whole', 'large', 'small', 'boneless', 'skinless', 'extra', 'virgin', 'sweet'};

String _clean(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'\(.*?\)'), ' ')
    .split(',')
    .first
    .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _stem(String w) {
  if (w.length > 4 && w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (w.length > 4 && w.endsWith('es') && !w.endsWith('ses')) return w.substring(0, w.length - 2);
  if (w.length > 3 && w.endsWith('s')) return w.substring(0, w.length - 1);
  return w;
}

/// Search phrases for one ingredient name, most specific first.
List<String> _phrases(String name) {
  final words = _clean(name).split(' ').where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  final out = <String>[words.map(_stem).join(' ')];
  final sig = words.where((w) => !_generic.contains(w)).toList();
  if (sig.length >= 2) {
    out.add(sig.map(_stem).join(' '));
    // trailing pair, e.g. "chicken thigh fillets" -> "thigh fillet"
    out.add(sig.sublist(sig.length - 2).map(_stem).join(' '));
  }
  // single main word (the last significant one), only if distinctive enough
  if (sig.isNotEmpty && sig.last.length >= 4) out.add(_stem(sig.last));
  // leading noun, e.g. "garlic cloves" -> "garlic" (not for long names, to avoid loose hits)
  if (sig.length >= 2 && sig.length <= 3 && sig.first.length >= 5) out.add(_stem(sig.first));
  return out.toSet().toList();
}

String _normText(String t) => t
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map(_stem)
    .join(' ');

/// Lines whose name appears in [stepText]. Quantity-less lines (to taste) are included too.
List<IngredientLine> matchStepIngredients(String stepText, List<IngredientLine> lines) {
  final hay = ' ${_normText(stepText)} ';
  final out = <IngredientLine>[];
  for (final l in lines) {
    if (l.name.trim().isEmpty) continue;
    final hit = _phrases(l.name).any((p) => p.isNotEmpty && hay.contains(' $p '));
    if (hit) out.add(l);
  }
  return out;
}

/// Step text in the app language; Arabic falls back to the English text when no translation exists.
String stepTextFor(CookStep step, {required bool arabic}) =>
    arabic && (step.textAr ?? '').trim().isNotEmpty ? step.textAr! : step.text;

/// The quantity cards for one step, from the dish's unmerged lines (one per recipe group). The
/// same ingredient in two groups (parsley for the kofta and for the salad) shows only the group the
/// step names; when the step names neither, each card says its group, so nobody adds the salad's
/// share to the kofta. Repeats within one group are merged.
List<IngredientLine> stepQuantityLines(String stepText, List<IngredientLine> rawLines) {
  final matched = matchStepIngredients(stepText, rawLines);
  final hay = ' ${_normText(stepText)} ';
  final byKey = <String, List<IngredientLine>>{};
  for (final l in matched) {
    byKey.putIfAbsent(lineKey(l), () => []).add(l);
  }
  final out = <IngredientLine>[];
  for (final group in byKey.values) {
    final groups = {for (final l in group) (l.group ?? '').trim()};
    if (groups.length <= 1) {
      out.addAll(mergeIngredientLines(group));
      continue;
    }
    final named = group.where((l) {
      final g = _normText(l.group ?? '');
      return g.isNotEmpty && hay.contains(' $g ');
    }).toList();
    if (named.isNotEmpty) {
      out.addAll(mergeIngredientLines(named));
      continue;
    }
    for (final g in groups) {
      for (final l in mergeIngredientLines([for (final x in group) if ((x.group ?? '').trim() == g) x])) {
        out.add(g.isEmpty
            ? l
            : IngredientLine(ingredientId: l.ingredientId, name: '${l.name} (${g.toLowerCase()})', qty: l.qty, unit: l.unit, note: l.note, group: l.group, finisher: l.finisher));
      }
    }
  }
  return out;
}
