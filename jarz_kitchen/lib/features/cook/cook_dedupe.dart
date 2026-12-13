// Pure helpers that stop the Cook page from listing the same ingredient twice.
import '../../core/models/models.dart';
import '../shop/shopping_generator.dart' show lineKey, normUnit;

/// Merges lines that are the same ingredient (same id, or same name) into one row: quantities in
/// the same unit are added, "to taste" rows are absorbed, notes are joined once. Order is the order
/// of first appearance. Different units of the same ingredient stay separate rows (cannot be added).
List<IngredientLine> mergeIngredientLines(List<IngredientLine> lines) {
  final order = <String>[]; // bucket keys in first-seen order
  final buckets = <String, _Bucket>{};
  final tasteOnly = <String, _Bucket>{}; // key -> a to-taste row waiting for a quantity row
  for (final l in lines) {
    final key = lineKey(l);
    final hasQty = l.qty != null && (l.unit ?? '') != 'to_taste';
    if (!hasQty) {
      // Absorb into any existing quantity row of the same ingredient; else keep one to-taste row.
      final existing = order.map((k) => buckets[k]).whereType<_Bucket>().where((b) => b.key == key).firstOrNull;
      if (existing != null) {
        existing.addNote(l.note);
      } else if (tasteOnly.containsKey(key)) {
        tasteOnly[key]!.addNote(l.note);
      } else {
        final b = _Bucket(key, l, null, 0);
        tasteOnly[key] = b;
        order.add('t|$key');
        buckets['t|$key'] = b;
      }
      continue;
    }
    final (unit, factor) = normUnit(l.unit);
    final bk = '$key|$unit';
    final b = buckets[bk];
    if (b == null) {
      // A quantity row replaces a to-taste row that came first.
      final taste = tasteOnly.remove(key);
      final nb = _Bucket(key, l, unit, l.qty! * factor);
      if (taste != null) {
        nb.addNote(taste.firstNote);
        final at = order.indexOf('t|$key');
        order[at] = bk;
        buckets.remove('t|$key');
      } else {
        order.add(bk);
      }
      buckets[bk] = nb;
    } else {
      b.qty += l.qty! * factor;
      b.addNote(l.note);
    }
  }
  return [for (final k in order) buckets[k]!.toLine()];
}

class _Bucket {
  final String key;
  final IngredientLine first;
  final String? unit; // canonical, null for to-taste
  double qty;
  final List<String> notes = [];
  _Bucket(this.key, this.first, this.unit, this.qty) {
    addNote(first.note);
  }
  String? get firstNote => notes.isEmpty ? null : notes.first;
  void addNote(String? n) {
    final t = (n ?? '').trim();
    if (t.isNotEmpty && !notes.contains(t)) notes.add(t);
  }

  IngredientLine toLine() {
    final note = notes.isEmpty ? null : notes.join('; ');
    if (unit == null) {
      return IngredientLine(ingredientId: first.ingredientId, name: first.name, nameAr: first.nameAr, qty: first.qty, unit: first.unit, note: note, group: first.group, finisher: first.finisher);
    }
    return IngredientLine(ingredientId: first.ingredientId, name: first.name, nameAr: first.nameAr, qty: qty, unit: unit, note: note, group: first.group, finisher: first.finisher);
  }
}

const _modifiers = {'white', 'yellow', 'red', 'green', 'black', 'fresh', 'ground', 'dried', 'extra', 'virgin', 'flat', 'leaf', 'light', 'large', 'small', 'whole', 'baby'};

String _words(String s) => s.toLowerCase().replaceAll(RegExp(r'\(.*?\)'), ' ').replaceAll(RegExp(r'[^a-z0-9؀-ۿ]+'), ' ').trim();

/// Whether an ingredient [name] (e.g. "Parsley (flat-leaf)", "White / yellow onion") is already
/// spoken of in one of the [texts] (the dish's own finish lines). Compares the main word of the
/// name, so "Parsley (flat-leaf)" is covered by "add the parsley".
bool ingredientMentioned(Iterable<String> texts, String name) {
  final n = _words(name);
  if (n.isEmpty) return true;
  final tokens = n.split(' ').where((t) => t.isNotEmpty).toList();
  final head = tokens.firstWhere((t) => !_modifiers.contains(t), orElse: () => tokens.first);
  final re = RegExp('(^| )${RegExp.escape(head)}s?( |\$)');
  return texts.any((t) {
    final w = _words(t);
    return w.isNotEmpty && (re.hasMatch(w) || n.contains(w));
  });
}

/// Same, for a whole component finish step: skipped when it is contained in (or contains) one of the texts.
bool stepMentioned(Iterable<String> texts, String step) {
  final s = _words(step);
  if (s.isEmpty) return true;
  return texts.any((t) {
    final w = _words(t);
    return w.isNotEmpty && (w.contains(s) || s.contains(w));
  });
}
