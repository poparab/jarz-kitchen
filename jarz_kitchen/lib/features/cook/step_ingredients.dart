// Pure logic: which of a dish's ingredient lines does a step's text mention?
import '../../core/models/models.dart';
import '../shop/shopping_generator.dart' show lineKey;
import 'cook_dedupe.dart';

/// R7-B8: colour (and similar) words are never an ingredient on their own: "until green" is not the green beans.
const _colours = {'green', 'red', 'black', 'white', 'yellow', 'brown', 'golden', 'dark', 'light', 'pink', 'orange', 'purple', 'blue'};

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
  final full = words.map(_stem).join(' ');
  final out = <String>[if (full.length >= 3) full];
  final sig = words.where((w) => !_generic.contains(w)).toList();
  if (sig.length >= 2) {
    out.add(sig.map(_stem).join(' '));
    // trailing pair, e.g. "chicken thigh fillets" -> "thigh fillet"
    out.add(sig.sublist(sig.length - 2).map(_stem).join(' '));
  }
  // single main word (the last significant one), only if distinctive enough
  if (sig.isNotEmpty && sig.last.length >= 4 && !_colours.contains(sig.last)) out.add(_stem(sig.last));
  // leading noun, e.g. "garlic cloves" -> "garlic" (not for long names, to avoid loose hits)
  if (sig.length >= 2 && sig.length <= 3 && sig.first.length >= 5 && !_colours.contains(sig.first)) out.add(_stem(sig.first));
  return out.toSet().toList();
}

/// A recipe group's name as a step would say it: "Glaze (small jar, not frozen)" is the glaze (R7-B4 sweep).
String normGroupName(String g) => _normText(g.replaceAll(RegExp(r'\(.*?\)'), ' '));

String _normText(String t) => t
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map(_stem)
    .join(' ');

/// The normalised text of a step in both languages, padded with spaces (what [stepNamesGroup] reads).
String stepHay(String stepText, String? stepTextAr) => ' ${_normText(stepText)} ${_normText(stepTextAr ?? '')} ';

/// R6-U5: does the step name the recipe group [group] (already normalised)? Outright ("the chimichurri"), or by what
/// the group is for: a salad group is named by the nouns "salad", "salata", "dressing" and the Arabic "salad" (R7-B4: never by a verb such as
/// "season" / "dress" / Arabic "tabbel", which every marinade step uses).
bool stepNamesGroup(String group, String hay) {
  if (group.isEmpty) return false;
  if (hay.contains(' $group ')) return true;
  if (RegExp(r'salad|salata|سلطة|سلطه').hasMatch(group)) {
    return RegExp(r' (salad|salata|dressing) |سلطة|سلطه').hasMatch(hay);
  }
  return false;
}

class _Hit {
  final IngredientLine line;

  /// The step names only the bare main word ("onion"), not the specific name ("red onion").
  final bool bare;

  /// The main word (stem) the line is known by, to spot two different lines hit by the same word.
  final String word;
  _Hit(this.line, this.bare, this.word);
  String get group => normGroupName(line.group ?? '');
}

/// Lines whose name appears in [stepText]. Quantity-less lines (to taste) are included too.
///
/// When one bare word ("onion") hits two different ingredients (the kofta's yellow onion and the
/// salad's red onion), only the one that belongs to what the step is about stays: the group most of
/// the step's other ingredients belong to, else the group the step names, else the plainest name.
/// A specific name ("red onion") is never reduced to its bare word.
List<IngredientLine> matchStepIngredients(String stepText, List<IngredientLine> lines, {String? stepTextAr}) {
  final hay = ' ${_normText(stepText)} ${_normText(stepTextAr ?? '')} ';
  final hits = <_Hit>[];
  for (final l in lines) {
    if (l.name.trim().isEmpty) continue;
    final phrases = _phrases(l.name);
    final hit = phrases.where((p) => p.isNotEmpty && hay.contains(' $p ')).toList();
    if (hit.isEmpty) continue;
    final bare = hit.every((p) => !p.contains(' ')) && phrases.first.contains(' ');
    final sig = _clean(l.name).split(' ').where((w) => w.isNotEmpty && !_generic.contains(w)).toList();
    hits.add(_Hit(l, bare, sig.isEmpty ? hit.first : _stem(sig.last)));
  }
  // "Slice the red onion": the red onion hit the specific name, so the bare word "onion" does not
  // also pull in the yellow onion.
  final specific = [for (final o in hits) if (!o.bare) o];
  hits.removeWhere((h) => h.bare && specific.any((o) => o.word == h.word && lineKey(o.line) != lineKey(h.line)));
  // Ambiguous bare words: more than one distinct ingredient line behind the same word.
  final byWord = <String, List<_Hit>>{};
  for (final h in hits) {
    if (h.bare) byWord.putIfAbsent(h.word, () => []).add(h);
  }
  final drop = <_Hit>{};
  for (final e in byWord.entries) {
    final keys = {for (final h in e.value) lineKey(h.line)};
    if (keys.length < 2) continue;
    // Votes: the groups of every other ingredient the step names (not the ambiguous ones). A tie is
    // broken by a group the step names outright (a step may also just say "the kofta").
    final votes = <String, int>{};
    for (final h in hits) {
      if (e.value.contains(h)) continue;
      if (h.group.isNotEmpty) votes[h.group] = (votes[h.group] ?? 0) + 1;
    }
    List<_Hit> keep = e.value;
    if (votes.isNotEmpty) {
      final best = votes.values.reduce((a, b) => a > b ? a : b);
      final top = {for (final v in votes.entries) if (v.value == best) v.key};
      final inTop = e.value.where((h) => top.contains(h.group)).toList();
      if (inTop.isNotEmpty) keep = inTop;
    }
    if (keep.length > 1) {
      final named = keep.where((h) => stepNamesGroup(h.group, hay)).toList();
      if (named.isNotEmpty) keep = named;
    }
    if ({for (final h in keep) lineKey(h.line)}.length > 1) {
      // Still ambiguous: the plainest name (fewest words) is the one people mean by the bare word.
      int words(_Hit h) => _clean(h.line.name).split(' ').length;
      final fewest = keep.map(words).reduce((a, b) => a < b ? a : b);
      keep = keep.where((h) => words(h) == fewest).toList();
    }
    drop.addAll(e.value.where((h) => !keep.contains(h)));
  }
  return [for (final h in hits) if (!drop.contains(h)) h.line];
}

/// Step text in the app language; Arabic falls back to the English text when no translation exists.
String stepTextFor(CookStep step, {required bool arabic}) =>
    arabic && (step.textAr ?? '').trim().isNotEmpty ? step.textAr! : step.text;

/// The quantity cards for one step, from the dish's unmerged lines (one per recipe group). The
/// same ingredient in two groups (parsley for the kofta and for the salad) shows only the group the
/// step names; when the step names neither, each card says its group, so nobody adds the salad's
/// share to the kofta. Repeats within one group are merged.
List<IngredientLine> stepQuantityLines(String stepText, List<IngredientLine> rawLines, {String? stepTextAr}) {
  final matched = [...matchStepIngredients(stepText, rawLines, stepTextAr: stepTextAr)];
  final hay = ' ${_normText(stepText)} ${_normText(stepTextAr ?? '')} ';
  // R4-U3: a step that works "the meat" / "the steaks" names the protein by its kind, not by the line's own name;
  // and a step that names a recipe group ("stir the chimichurri") needs every line of that group.
  if (RegExp(r' (meat|steaks?|beef|lamb|chicken|fish|fillets?|shrimp|protein|chops|kebabs?|kofta|wings|thighs?|skewers) ').hasMatch(hay)) {
    final protein = rawLines.where((l) => (l.group ?? '').trim().toLowerCase() == 'protein' && (l.qty ?? 0) >= 300).toList()
      ..sort((a, b) => (b.qty ?? 0).compareTo(a.qty ?? 0));
    if (protein.isNotEmpty && !matched.any((l) => identical(l, protein.first))) matched.insert(0, protein.first);
  }
  for (final l in rawLines) {
    final g = normGroupName(l.group ?? '');
    // "stir the chimichurri", "mix the dressing": a verb that makes the group (not "grill the kofta", "serve over the salad")
    if (g.length >= 5 && g != 'protein' && RegExp(' (stir|mix|whisk|blend|chop|combine|toss|make|prepare) (the )?${RegExp.escape(g)} ').hasMatch(hay) && !matched.any((m) => identical(m, l))) matched.add(l);
  }
  final byKey = <String, List<IngredientLine>>{};
  for (final l in matched) {
    byKey.putIfAbsent(lineKey(l), () => []).add(l);
  }
  // R7-B4: the groups of the step's other ingredients (those that sit in one group only) say which group an ambiguous
  // line belongs to when the step names no group ("Season fillets with salt, pepper and paprika": the marinade's).
  final votes = <String, int>{};
  for (final grp in byKey.values) {
    if ({for (final l in grp) (l.group ?? '').trim()}.length > 1) continue;
    final gn = normGroupName(grp.first.group ?? '');
    if (gn.isNotEmpty && gn != 'protein') votes[gn] = (votes[gn] ?? 0) + 1;
  }
  String? voted;
  if (votes.isNotEmpty) {
    final ranked = votes.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
    if (ranked.length == 1 || ranked[0].value > ranked[1].value) voted = ranked[0].key;
  }
  final out = <IngredientLine>[];
  for (final group in byKey.values) {
    final groups = {for (final l in group) (l.group ?? '').trim()};
    if (groups.length <= 1) {
      out.addAll(mergeIngredientLines(group));
      continue;
    }
    final named = group.where((l) {
      return stepNamesGroup(normGroupName(l.group ?? ''), hay);
    }).toList();
    if (named.isNotEmpty) {
      out.addAll(mergeIngredientLines(named));
      continue;
    }
    final byVote = voted == null ? const <IngredientLine>[] : [for (final l in group) if (normGroupName(l.group ?? '') == voted) l];
    if (byVote.isNotEmpty) {
      out.addAll(mergeIngredientLines(byVote));
      continue;
    }
    for (final g in groups) {
      for (final l in mergeIngredientLines([for (final x in group) if ((x.group ?? '').trim() == g) x])) {
        out.add(g.isEmpty
            ? l
            : IngredientLine(ingredientId: l.ingredientId, name: '${l.name} (${g.toLowerCase()})', nameAr: l.nameAr, qty: l.qty, unit: l.unit, note: l.note, group: l.group, finisher: l.finisher));
      }
    }
  }
  return out;
}
