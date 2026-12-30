// One definition of "at thaw" for the whole app (Prep, Today, Cook, the bag label, the thaw reminder).
//
// An item is "at thaw" when it is
//  - a marinade component that cannot be frozen and does not reach the cook day (its fridge life, or
//    its dish's "marinate, up to N h" window, ends first): the whole marinade is mixed on the cook day;
//  - an acid (lemon, lime, vinegar, orange or pomegranate juice or molasses) of a freezable marinade:
//    the marinade is frozen without it and the acid is added when the bag thaws;
//  - the dish's own `freezer.acidAtThaw` step ("add 30 g lime juice").
// The window fitter moving a batch to Saturday or mid-week never makes it at-thaw: that stays a real
// prep task. Pure Dart plus one provider.
import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import 'prep_constants.dart';
import 'prep_list.dart';

// "(fridge, up to 48 h)" and "(fridge 12-40 h)": the longest the marinade may sit.
final _window = RegExp(r'(?:up to\s+|\d+\s*[-–]\s*)(\d+)\s*h\b', caseSensitive: false);

/// Hours in "up to 48 h" (or the top of "12-40 h") of a prep task title, or null when the task has no time window.
int? marinateWindowHours(String title) {
  final m = _window.firstMatch(title);
  return m == null ? null : int.tryParse(m.group(1)!);
}

/// Hours from Friday evening's prep to the dinner of [cookDay] (whole days, so Sunday is 48 h).
int hoursFromFriday(DateTime cookDay, DateTime sessionDay) =>
    DateTime.utc(cookDay.year, cookDay.month, cookDay.day).difference(DateTime.utc(sessionDay.year, sessionDay.month, sessionDay.day)).inHours;

/// The longest and, when stated ("12-40 h"), the shortest time a marinade may sit.
({int? min, int max})? marinateWindow(String title) {
  final range = RegExp(r'(\d+)\s*[-–]\s*(\d+)\s*h\b', caseSensitive: false).firstMatch(title);
  if (range != null) return (min: int.tryParse(range.group(1)!), max: int.parse(range.group(2)!));
  final max = marinateWindowHours(title);
  return max == null ? null : (min: null, max: max);
}

/// The day a prep task of a session really runs: a `saturday` task runs on the Saturday of the prep week
/// even when the list is asked for from Friday (the session day given); anything else runs on [sessionDay].
DateTime taskSessionDay(PrepTask t, DateTime sessionDay) {
  final d = dateOnly(sessionDay);
  if (t.when != 'saturday') return d;
  final fri = prepWeekStart(d);
  final sat = DateTime(fri.year, fri.month, fri.day + 1);
  return d.isAfter(sat) ? d : sat;
}

/// True when a Friday or Saturday task with a time window ("fridge, up to 48 h", "fridge 12-40 h") would
/// run past it for the dinner of [cookDay]. Applies to every session a task can run in.
bool pastWindow(PrepTask t, DateTime cookDay, DateTime sessionDay) {
  if (t.when != 'friday' && t.when != 'saturday') return false;
  final w = marinateWindowHours(t.title);
  return w != null && hoursFromFriday(cookDay, taskSessionDay(t, sessionDay)) > w;
}

/// Real hours from the start of the session a [t] runs in to the dinner (19:00) of [cookDay].
int hoursToDinner(PrepTask t, DateTime cookDay, DateTime sessionDay) {
  final s = taskSessionDay(t, sessionDay);
  final start = DateTime(s.year, s.month, s.day, t.when == 'saturday' ? saturdayStartHour : fridayStartHour);
  final dinner = DateTime(cookDay.year, cookDay.month, cookDay.day, dinnerHour);
  return dinner.difference(start).inHours;
}

/// The minimum of a "12-40 h" window when the dinner comes sooner than that (hours it gets), else null.
int? belowWindowMinimum(PrepTask t, DateTime cookDay, DateTime sessionDay) {
  if (t.when != 'friday' && t.when != 'saturday') return null;
  final w = marinateWindow(t.title);
  if (w == null || w.min == null) return null;
  final h = hoursToDinner(t, cookDay, sessionDay);
  return h < w.min! ? h : null;
}

/// The step with an honest note when the dinner is sooner than the window's minimum.
PrepTask withShortWindowNote(PrepTask t, int hours, int minHours) {
  final h = hours < 0 ? 0 : hours;
  return PrepTask(
    id: t.id,
    title: '${t.title} (only about $h h before dinner, shorter than the usual $minHours h: marinate now and keep the acid for the last hour)',
    titleAr: '${t.titleAr ?? t.title} (قبل العشا بحوالي $h ساعة بس، أقل من $minHours ساعة المعتادة: تتبّل دلوقتي وسيب الحمض لآخر ساعة)',
    who: t.who,
    when: t.when,
    kind: t.kind,
    minutes: t.minutes,
    dependsOn: t.dependsOn,
    maxWaitMin: t.maxWaitMin,
    steps: t.steps,
  );
}

/// The Friday step without the marinating: portion, bag flat, freeze; the marinade goes on at thaw.
PrepTask splitMarinateTask(PrepTask t, {required String dishName, String? dishNameAr, String? protein}) {
  final p = (protein ?? '').trim().isEmpty ? 'protein' : protein!.trim().toLowerCase();
  final pAr = switch (p) {
    'chicken' => 'فراخ',
    'beef' => 'لحمة',
    'lamb' => 'ضاني',
    'fish' => 'سمك',
    'shrimp' => 'جمبري',
    'seafood' => 'مأكولات بحرية',
    _ => 'البروتين',
  };
  return PrepTask(
    id: t.id,
    title: 'Portion the $p for $dishName, bag it flat and freeze (the marinade goes on at thaw)',
    titleAr: 'قسّم ${pAr == 'البروتين' ? pAr : 'الـ$pAr'} لـ${(dishNameAr ?? '').isNotEmpty ? dishNameAr : dishName} وكيّسه مسطّح وجمّده (التتبيلة بتتحط وقت الفك)',
    who: t.who,
    when: t.when,
    kind: t.kind,
    minutes: t.minutes,
    dependsOn: t.dependsOn,
    maxWaitMin: t.maxWaitMin,
    steps: t.steps,
  );
}

/// One thing to do when the protein thaws on [cookDay]: mix a marinade, add an acid, or the dish's
/// own at-thaw step. EN and AR text; the bag label and the thaw reminder use the same text.
class AtThawItem {
  /// The marinade component the item belongs to ('' for the dish's own step).
  final String componentId;
  final String? dishId;
  final String textEn;
  final String textAr;
  final DateTime cookDay;

  /// The acid goes on a few hours before cooking (its window is shorter than the night-before thaw
  /// move): it belongs to the cook-day list, not to tonight's "for tomorrow" list.
  final bool onCookDay;
  const AtThawItem({required this.componentId, this.dishId, required this.textEn, required this.textAr, required this.cookDay, this.onCookDay = false});
  String text(bool arabic) => arabic && textAr.isNotEmpty ? textAr : textEn;

  @override
  String toString() => 'AtThawItem($componentId, $textEn)';
}

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;

/// Whether [c] has something to do at thaw on [cookDay] for a prep made on [sessionDay] (the Friday of
/// the cook day's week when null): the whole marinade (see [needIsAtThaw]) or the acid of a freezable
/// marinade. [windowPassed]: the dish's Friday marinate step ran out before this dinner.
bool isAtThaw(MiseComponent c, {required DateTime cookDay, required DateTime? sessionDay, bool windowPassed = false}) {
  if (c.role != 'marinade') return false;
  final s = sessionDay ?? prepWeekStart(cookDay);
  if (needIsAtThaw(c, _daysBetween(cookDay, s), windowPassed: windowPassed)) return true;
  return c.freezable && atThawLinesOf(c).isNotEmpty;
}

/// The acid lines a freezable marinade holds back: acid ingredients still in its list (a seed that
/// forgot to move them) and everything in its `finish` list.
List<IngredientLine> atThawLinesOf(MiseComponent c) {
  if (c.role != 'marinade' || !c.freezable) return const [];
  return [for (final l in c.lines) if (isAcidLine(l)) l, ...c.finish];
}

String _qty(double q) => q >= 100 ? q.round().toString() : (q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(1));

String _lineText(IngredientLine l, double f, {required bool ar, Map<String, String> namesAr = const {}}) {
  final q = l.qty;
  final unit = (l.unit ?? '').isEmpty || l.unit == 'to_taste' ? '' : (ar ? _arUnit(l.unit!) : l.unit!);
  final amount = q == null || q <= 0 || l.unit == 'to_taste' ? '' : '${_qty(q * f)}${unit.isEmpty ? '' : ' $unit'} ';
  final name = ar ? ((l.ingredientId != null ? namesAr[l.ingredientId] : null) ?? l.name) : l.name;
  return '$amount$name'.trim();
}

String _arUnit(String u) => switch (u) { 'g' => 'ج', 'ml' => 'مل', 'pc' => 'حبة', 'tbsp' => 'ملعقة كبيرة', 'tsp' => 'ملعقة صغيرة', _ => u };


/// Longest lead of an acid that is still a cook-day job: the thaw move happens the night before (about
/// 20 h ahead), so a window of this many hours or less cannot be met by adding it at the thaw move.
const cookDayAcidMaxHours = 12;

/// How long before cooking an acid goes on, read from dish text such as "2 to 4 h before cooking",
/// "add the lime 2-4 h before cooking", "up to 4 h before cooking", "30 min before cooking" or "2-4 h
/// (cook day)". Null when the text has no such window (the caller then keeps the night-before thaw).
({double min, double max, bool upTo, bool minutes})? acidLeadWindow(String text) {
  final tail = r'(?=[^.;]{0,30}\b(?:before\s+(?:you\s+)?(?:the\s+)?(?:cook|dinner|grill|serv|fir)|\(?cook[ -]day)|\s*\(cook day\))';
  final range = RegExp(r'(\d+(?:\.\d+)?)\s*(?:-|–|to)\s*(\d+(?:\.\d+)?)(\s*(?:hours?|hrs?|h|minutes?|mins?|min)\b)' + tail, caseSensitive: false).firstMatch(text);
  if (range != null) {
    final unit = range.group(3)!.trim().toLowerCase();
    final mins = unit.startsWith('m');
    return (min: double.parse(range.group(1)!), max: double.parse(range.group(2)!), upTo: false, minutes: mins);
  }
  final upTo = RegExp(r'up to\s+(\d+(?:\.\d+)?)(\s*(?:hours?|hrs?|h|minutes?|mins?|min)\b)' + tail, caseSensitive: false).firstMatch(text);
  if (upTo != null) {
    final mins = upTo.group(2)!.trim().toLowerCase().startsWith('m');
    return (min: 0, max: double.parse(upTo.group(1)!), upTo: true, minutes: mins);
  }
  final one = RegExp(r'(\d+(?:\.\d+)?)(\s*(?:hours?|hrs?|h|minutes?|mins?|min)\b)' + tail, caseSensitive: false).firstMatch(text);
  if (one != null) {
    final mins = one.group(2)!.trim().toLowerCase().startsWith('m');
    final v = double.parse(one.group(1)!);
    return (min: v, max: v, upTo: false, minutes: mins);
  }
  return null;
}

double _leadHours(({double min, double max, bool upTo, bool minutes}) w) => w.minutes ? w.max / 60 : w.max;

String _numText(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// "2–4 h before cooking" / "30 min before cooking" / "up to 4 h before cooking". In Arabic a range reads
/// "قبل الطبخ من ساعتين لـ 4 ساعات" (R3-A4).
String acidLeadText(({double min, double max, bool upTo, bool minutes}) w, {bool ar = false}) {
  if (!ar) {
    final unit = w.minutes ? 'min' : 'h';
    final amount = w.upTo ? 'up to ${_numText(w.max)}' : (w.min == w.max ? _numText(w.max) : '${_numText(w.min)}–${_numText(w.max)}');
    return '$amount $unit before cooking';
  }
  // Arabic counted nouns: 1 ساعة, 2 ساعتين, 3-10 ساعات, 11+ ساعة; minutes: 2 دقيقتين, 3-10 دقايق, 11+ دقيقة
  String counted(double v) {
    final n = _numText(v);
    final whole = v == v.roundToDouble();
    final i = v.round();
    final (one, two, few, many) = w.minutes ? ('دقيقة', 'دقيقتين', 'دقايق', 'دقيقة') : ('ساعة', 'ساعتين', 'ساعات', 'ساعة');
    if (!whole) return '$n ${w.minutes ? 'دقيقة' : 'ساعة'}';
    if (i == 1) return one;
    if (i == 2) return two;
    return '$n ${i >= 3 && i <= 10 ? few : many}';
  }

  if (w.upTo) return 'قبل الطبخ لحد ${counted(w.max)}';
  if (w.min == w.max) return 'قبل الطبخ بـ ${counted(w.max)}';
  // a range: the first bound without its noun when it is a plain count ("من ساعتين لـ 4 ساعات")
  final lo = w.min.round() == 2 || w.min.round() == 1 ? counted(w.min) : _numText(w.min);
  return 'قبل الطبخ من $lo لـ ${counted(w.max)}';
}

/// The acid window of a dish: the first at-thaw / cook-day task or label note that states one; null when
/// the dish gives none, or when the window is long enough for the night-before thaw move.
({double min, double max, bool upTo, bool minutes})? dishAcidWindow(List<PrepTask> tasks, FreezerInfo freezer) {
  final texts = [
    for (final t in tasks) if (t.when == 'at_thaw') t.title,
    for (final t in tasks) if (t.when == 'cook_day') t.title,
    if ((freezer.labelNote ?? '').isNotEmpty) freezer.labelNote!,
  ];
  for (final x in texts) {
    final w = acidLeadWindow(x);
    if (w != null && _leadHours(w) <= cookDayAcidMaxHours) return w;
  }
  return null;
}

const _acidWords = {'lemon', 'lime', 'vinegar', 'orange', 'pomegranate', 'tamarind', 'citrus', 'yuzu'};

/// The at-thaw items of one dinner (pure). [tasks] are the dish's prep tasks (the Friday marinate step's
/// window and its own `at_thaw` step), [refs] its component refs.
List<AtThawItem> atThawItemsFor({
  required String dishId,
  required String? proteinType,
  required List<DishComponentRef> refs,
  required List<PrepTask> tasks,
  required FreezerInfo freezer,
  required Map<String, MiseComponent> components,
  required DateTime cookDay,
  DateTime? sessionDay,

  /// ingredient id -> Arabic name, so the Arabic text names the acid in Arabic.
  Map<String, String> ingredientNamesAr = const {},
}) {
  final day = dateOnly(cookDay);
  final session = dateOnly(sessionDay ?? prepWeekStart(cookDay));
  final windowPassed = tasks.any((t) => pastWindow(t, day, session));
  final lead = dishAcidWindow(tasks, freezer);
  final p = (proteinType ?? '').trim().toLowerCase();
  final out = <AtThawItem>[];
  for (final r in refs) {
    final c = components[r.componentId];
    if (c == null || c.role != 'marinade') continue;
    if (needIsAtThaw(c, _daysBetween(day, session), windowPassed: windowPassed)) {
      out.add(AtThawItem(
        componentId: c.id,
        dishId: dishId,
        textEn: 'Mix the ${c.name} and add it to the ${p.isEmpty ? 'protein' : p} as it thaws',
        textAr: 'اخلط ${(c.nameAr ?? '').isNotEmpty ? c.nameAr! : c.name} وضيفها على البروتين وهو بيفك',
        cookDay: day,
      ));
      continue;
    }
    final held = atThawLinesOf(c);
    if (held.isEmpty) continue;
    final y = c.yieldQty;
    final f = (y != null && y > 0) ? (r.qty ?? y) / y : 1.0;
    final cn = (c.nameAr ?? '').isNotEmpty ? c.nameAr! : c.name;
    out.add(AtThawItem(
      componentId: c.id,
      dishId: dishId,
      textEn: lead == null
          ? 'At thaw: add ${held.map((l) => _lineText(l, f, ar: false)).join(' and ')} (the ${c.name} is frozen without it)'
          : 'On the day, ${acidLeadText(lead)}: add ${held.map((l) => _lineText(l, f, ar: false)).join(' and ')} (the ${c.name} is frozen without it)',
      textAr: lead == null
          ? 'وقت الفك: ضيف ${held.map((l) => _lineText(l, f, ar: true, namesAr: ingredientNamesAr)).join(' و')} (الـ$cn بتتجمد من غيرها)'
          : 'يوم الطبخ، ${acidLeadText(lead, ar: true)}: ضيف ${held.map((l) => _lineText(l, f, ar: true, namesAr: ingredientNamesAr)).join(' و')} (الـ$cn بتتجمد من غيرها)',
      cookDay: day,
      onCookDay: lead != null,
    ));
  }
  // Acid words of the component items above: a dish step that names the same acid is the same instruction.
  final heldWords = <String>{
    for (final r in refs)
      if (components[r.componentId] case final c? when out.any((i) => i.componentId == c.id))
        for (final l in atThawLinesOf(c))
          for (final w in RegExp(r'[a-z]{4,}').allMatches(l.name.toLowerCase()).map((m) => m.group(0)!))
            if (_acidWords.contains(w)) w,
  };
  bool duplicatesHeld(String text) => heldWords.isNotEmpty && RegExp(r'[a-z]{4,}').allMatches(text.toLowerCase()).any((m) => heldWords.contains(m.group(0)));
  // The dish's own acid-at-thaw step.
  if (freezer.acidAtThaw) {
    final ownTasks = [for (final t in tasks) if (t.when == 'at_thaw') t];
    final shown = <AtThawItem>[];
    var dropped = false;
    for (final t in ownTasks) {
      // "Move the bag to the fridge and add 30 g lime juice": the move is the thaw reminder's job (and a
      // Fri-Sun dinner never left the fridge), so only the acid part is the item.
      final en = stripMoveClause(t.title);
      final ar = stripMoveClause((t.titleAr ?? '').isNotEmpty ? t.titleAr! : t.title);
      final lead = acidLeadWindow(t.title);
      final cookDayOnly = lead != null && _leadHours(lead) <= cookDayAcidMaxHours;
      if (en.isEmpty) continue;
      if (duplicatesHeld(en)) {
        dropped = true; // the component item above already says it
        continue;
      }
      shown.add(AtThawItem(componentId: '', dishId: dishId, textEn: en, textAr: ar.isEmpty ? en : ar, cookDay: day, onCookDay: cookDayOnly));
    }
    if (shown.isNotEmpty) {
      out.addAll(shown);
    } else if (!dropped) {
      final note = freezer.labelNote ?? 'Add the lemon juice / vinegar when it thaws';
      final w = acidLeadWindow(note);
      out.add(AtThawItem(componentId: '', dishId: dishId, textEn: note, textAr: note, cookDay: day, onCookDay: w != null && _leadHours(w) <= cookDayAcidMaxHours));
    }
  }
  // A cook-day step that adds the acid a few hours before cooking ("Add the citrus ... 2-4 h before
  // cooking (cook-day afternoon)"): shown on the cook day, never in a prep session and never the night before.
  for (final t in tasks) {
    if (t.when != 'cook_day') continue;
    final lead = acidLeadWindow(t.title);
    if (lead == null || _leadHours(lead) > cookDayAcidMaxHours) continue;
    if (!RegExp(r'[a-z]{4,}').allMatches(t.title.toLowerCase()).any((m) => _acidWords.contains(m.group(0)))) continue;
    final en = t.title.trim();
    if (out.any((i) => i.textEn == en)) continue;
    out.add(AtThawItem(componentId: '', dishId: dishId, textEn: en, textAr: (t.titleAr ?? '').isNotEmpty ? t.titleAr! : en, cookDay: day, onCookDay: true));
  }
  return out;
}

final _moveWord = RegExp(r'^(?:move|take|put|pull)\b', caseSensitive: false);
final _clauseEnd = RegExp(r'\s*(?:[,;.]|\band\b|\bthen\b)\s*', caseSensitive: false);

/// A thaw step without its "Move the bag to the fridge" clause; empty when nothing else is left.
String stripMoveClause(String text) {
  final t = text.trim();
  if (!_moveWord.hasMatch(t)) return t.isEmpty ? '' : t[0].toUpperCase() + t.substring(1);
  final end = _clauseEnd.firstMatch(t);
  final first = end == null ? t : t.substring(0, end.start);
  if (!RegExp(r'\b(?:fridge|freezer)\b', caseSensitive: false).hasMatch(first)) return t[0].toUpperCase() + t.substring(1);
  final rest = end == null ? '' : t.substring(end.end).trim();
  return rest.isEmpty ? '' : rest[0].toUpperCase() + rest.substring(1);
}

/// True when the marinade [c] of [dish] goes into the bag ON the protein (made on prep day, frozen or fridged with it):
/// a freezable marinade of a freezable dish whose whole mixing does not move to the cook day. Its jar is not pulled
/// at cook time (only its held-back acid is added at thaw), so the pull list leaves it out (R3-U9).
bool marinadeIsInBag({required Dish dish, required MiseComponent c, required DateTime cookDay, DateTime? sessionDay}) {
  if (c.role != 'marinade' || !c.freezable || !FreezerInfo.parse(dish.freezerJson).freezable) return false;
  final day = dateOnly(cookDay);
  final session = dateOnly(sessionDay ?? prepWeekStart(cookDay));
  final windowPassed = decodeList(dish.prepTasksJson, PrepTask.fromJson).any((t) => pastWindow(t, day, session));
  return !needIsAtThaw(c, _daysBetween(day, session), windowPassed: windowPassed);
}

/// Component ids of [dish] that are mixed or finished at thaw on [cookDay] (the pull list shows them as
/// "mixed when the protein thaws", never as a missing prepped batch).
Set<String> atThawComponentIds({
  required Dish dish,
  required Map<String, MiseComponent> components,
  required DateTime cookDay,
  DateTime? sessionDay,
}) =>
    {
      for (final i in atThawItemsFor(
        dishId: dish.id,
        proteinType: dish.proteinType,
        refs: decodeList(dish.componentsJson, DishComponentRef.fromJson),
        tasks: decodeList(dish.prepTasksJson, PrepTask.fromJson),
        freezer: FreezerInfo.parse(dish.freezerJson),
        components: components,
        cookDay: cookDay,
        sessionDay: sessionDay,
      ))
        if (i.componentId.isNotEmpty) i.componentId,
    };

/// The marinades of a dish that are mixed on the cook day (whole marinade, not the acid of a frozen one).
List<MiseComponent> atThawMarinades({
  required List<PrepTask> tasks,
  required List<DishComponentRef> refs,
  required Map<String, MiseComponent> components,
  required DateTime cookDay,
  required DateTime sessionDay,
}) {
  final days = _daysBetween(cookDay, sessionDay);
  if (days <= 0) return const [];
  final split = tasks.any((t) => pastWindow(t, cookDay, sessionDay));
  return [
    for (final r in refs)
      if (components[r.componentId] case final c? when needIsAtThaw(c, days, windowPassed: split)) c,
  ];
}

/// "Mix the Shish tawook marinade and add it to the chicken as it thaws" (null when nothing to mix).
String? atThawText(List<MiseComponent> marinades, String? proteinType, {bool arabic = false}) {
  if (marinades.isEmpty) return null;
  final p = (proteinType ?? '').trim().toLowerCase();
  if (arabic) {
    final names = marinades.map((c) => (c.nameAr ?? '').isNotEmpty ? c.nameAr! : c.name).join(' و');
    return 'اخلط $names وضيفها على البروتين وهو بيفك';
  }
  return 'Mix the ${marinades.map((c) => c.name).join(' and the ')} and add it to the ${p.isEmpty ? 'protein' : p} as it thaws';
}

/// All of a dinner's at-thaw items as one note (bag label, thaw reminder, cook-day card); null when none.
String? atThawItemsNote(List<AtThawItem> items, {bool arabic = false}) {
  if (items.isEmpty) return null;
  return items.map((i) => i.text(arabic)).join(arabic ? '. ' : '. ');
}

/// ingredient id -> Arabic name (for the Arabic at-thaw text).
Future<Map<String, String>> ingredientNamesAr(AppDatabase db) async => {
      for (final i in await db.select(db.ingredients).get())
        if ((i.nameAr ?? '').isNotEmpty) i.id: i.nameAr!,
    };

Future<Map<String, MiseComponent>> _components(AppDatabase db) async => {
      for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
    };

/// The at-thaw items of one dish row cooked on [cookDay].
Future<List<AtThawItem>> atThawItemsForDish(AppDatabase db, Dish dish, DateTime cookDay, {Map<String, MiseComponent>? components}) async => atThawItemsFor(
      dishId: dish.id,
      proteinType: dish.proteinType,
      refs: decodeList(dish.componentsJson, DishComponentRef.fromJson),
      tasks: decodeList(dish.prepTasksJson, PrepTask.fromJson),
      freezer: FreezerInfo.parse(dish.freezerJson),
      components: components ?? await _components(db),
      cookDay: dateOnly(cookDay),
      ingredientNamesAr: await ingredientNamesAr(db),
    );

/// Every at-thaw item of the dinners planned on [cookDay].
Future<List<AtThawItem>> atThawItemsOnDay(AppDatabase db, DateTime cookDay) async {
  final day = dateOnly(cookDay);
  final entries = await (db.select(db.planEntries)
        ..where((e) => e.deleted.equals(false) & e.slot.equals('dinner') & e.day.equals(day) & e.dishId.isNotNull() & e.status.isNotIn(const ['skipped', 'eaten_out'])))
      .get();
  if (entries.isEmpty) return const [];
  final comps = await _components(db);
  final out = <AtThawItem>[];
  final seen = <String>{};
  for (final e in entries) {
    if (!seen.add(e.dishId!)) continue;
    final dish = await (db.select(db.dishes)..where((d) => d.id.equals(e.dishId!))).getSingleOrNull();
    if (dish == null) continue;
    out.addAll(await atThawItemsForDish(db, dish, day, components: comps));
  }
  return out;
}

/// A key of everything on the plan of [day] that changes what is at thaw: which dish sits in which slot, its
/// status, deleted rows. A swap or a new dish changes it even when the row count stays the same.
final _dinnerDayTick = StreamProvider.autoDispose.family<int, DateTime>((ref, day) {
  final db = ref.watch(dbProvider);
  final d = dateOnly(day);
  return (db.select(db.planEntries)..where((e) => e.deleted.equals(false) & e.day.equals(d)))
      .watch()
      .map((rows) => Object.hashAll([for (final r in (List.of(rows)..sort((a, b) => a.id.compareTo(b.id)))) Object.hash(r.id, r.dishId, r.slot, r.status, r.day)]));
});

/// The at-thaw items for the dinners cooked on a day (the key is that day): marinade mixing, acids held
/// out of freezable marinades and each dish's own acid-at-thaw step. Refreshes on any plan change of the day.
final atThawItemsProvider = Provider.autoDispose.family<AsyncValue<List<AtThawItem>>, DateTime>((ref, cookDay) {
  final day = dateOnly(cookDay);
  final tick = ref.watch(_dinnerDayTick(day));
  if (tick.hasError) return AsyncValue.error(tick.error!, tick.stackTrace ?? StackTrace.empty);
  if (!tick.hasValue) return const AsyncValue.loading();
  final db = ref.watch(dbProvider);
  return ref.watch(_atThawFuture((db: db, day: day, n: tick.value!)));
});

final _atThawFuture = FutureProvider.autoDispose.family<List<AtThawItem>, ({AppDatabase db, DateTime day, int n})>((ref, k) => atThawItemsOnDay(k.db, k.day));
