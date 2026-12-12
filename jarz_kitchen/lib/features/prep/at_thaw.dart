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

/// True when a Friday task with a time window ("fridge, up to 48 h") would run past it.
bool pastWindow(PrepTask t, DateTime cookDay, DateTime sessionDay) {
  if (t.when != 'friday') return false;
  final w = marinateWindowHours(t.title);
  return w != null && hoursFromFriday(cookDay, sessionDay) > w;
}

/// The Friday step without the marinating: portion, bag flat, freeze; the marinade goes on at thaw.
PrepTask splitMarinateTask(PrepTask t, {required String dishName, String? protein}) {
  final p = (protein ?? '').trim().isEmpty ? 'protein' : protein!.trim().toLowerCase();
  return PrepTask(
    id: t.id,
    title: 'Portion the $p for $dishName, bag it flat and freeze (the marinade goes on at thaw)',
    titleAr: 'قسّم الـ$p لـ$dishName وكيّسه مسطّح وجمّده (التتبيلة بتتحط وقت الفك)',
    who: t.who,
    when: t.when,
    kind: t.kind,
    minutes: t.minutes,
    dependsOn: t.dependsOn,
    maxWaitMin: t.maxWaitMin,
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
  const AtThawItem({required this.componentId, this.dishId, required this.textEn, required this.textAr, required this.cookDay});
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

String _lineText(IngredientLine l, double f, {required bool ar}) {
  final q = l.qty;
  final unit = (l.unit ?? '').isEmpty || l.unit == 'to_taste' ? '' : (ar ? _arUnit(l.unit!) : l.unit!);
  final amount = q == null || q <= 0 || l.unit == 'to_taste' ? '' : '${_qty(q * f)}${unit.isEmpty ? '' : ' $unit'} ';
  return '$amount${l.name}'.trim();
}

String _arUnit(String u) => switch (u) { 'g' => 'ج', 'ml' => 'مل', 'pc' => 'حبة', 'tbsp' => 'ملعقة كبيرة', 'tsp' => 'ملعقة صغيرة', _ => u };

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
}) {
  final day = dateOnly(cookDay);
  final session = dateOnly(sessionDay ?? prepWeekStart(cookDay));
  final windowPassed = tasks.any((t) => pastWindow(t, day, session));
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
    out.add(AtThawItem(
      componentId: c.id,
      dishId: dishId,
      textEn: 'At thaw: add ${held.map((l) => _lineText(l, f, ar: false)).join(' and ')} (the ${c.name} is frozen without it)',
      textAr: 'وقت الفك: ضيف ${held.map((l) => _lineText(l, f, ar: true)).join(' و')} (الـ${(c.nameAr ?? '').isNotEmpty ? c.nameAr! : c.name} بتتجمد من غيرها)',
      cookDay: day,
    ));
  }
  // The dish's own acid-at-thaw step.
  if (freezer.acidAtThaw) {
    final own = [for (final t in tasks) if (t.when == 'at_thaw') t];
    final shown = <AtThawItem>[];
    for (final t in own) {
      // "Move the bag to the fridge and add 30 g lime juice": the move is the thaw reminder's job (and a
      // Fri-Sun dinner never left the fridge), so only the acid part is the item.
      final en = stripMoveClause(t.title);
      final ar = stripMoveClause((t.titleAr ?? '').isNotEmpty ? t.titleAr! : t.title);
      if (en.isNotEmpty) shown.add(AtThawItem(componentId: '', dishId: dishId, textEn: en, textAr: ar.isEmpty ? en : ar, cookDay: day));
    }
    if (shown.isNotEmpty) {
      out.addAll(shown);
    } else {
      final note = freezer.labelNote ?? 'Add the lemon juice / vinegar when it thaws';
      out.add(AtThawItem(componentId: '', dishId: dishId, textEn: note, textAr: note, cookDay: day));
    }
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

final _dinnerDayTick = StreamProvider.autoDispose.family<int, DateTime>((ref, day) {
  final db = ref.watch(dbProvider);
  final d = dateOnly(day);
  return (db.select(db.planEntries)..where((e) => e.deleted.equals(false) & e.day.equals(d))).watch().map((rows) => rows.length);
});

/// The at-thaw items for the dinners cooked on a day (the key is that day): marinade mixing, acids held
/// out of freezable marinades and each dish's own acid-at-thaw step. Refreshes when the plan changes.
final atThawItemsProvider = Provider.autoDispose.family<AsyncValue<List<AtThawItem>>, DateTime>((ref, cookDay) {
  final day = dateOnly(cookDay);
  final tick = ref.watch(_dinnerDayTick(day));
  if (tick.hasError) return AsyncValue.error(tick.error!, tick.stackTrace ?? StackTrace.empty);
  if (!tick.hasValue) return const AsyncValue.loading();
  final db = ref.watch(dbProvider);
  return ref.watch(_atThawFuture((db: db, day: day, n: tick.value!)));
});

final _atThawFuture = FutureProvider.autoDispose.family<List<AtThawItem>, ({AppDatabase db, DateTime day, int n})>((ref, k) => atThawItemsOnDay(k.db, k.day));
