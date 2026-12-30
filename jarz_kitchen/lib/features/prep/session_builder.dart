// Turns the week's planned dishes into the task list of one prep session
// (Friday or Saturday), adding the standard batch tasks. Pure Dart.
import '../../core/providers.dart' show addDays, daysBetweenDates;
import '../../core/models/models.dart';
import 'dart:developer' as developer;

import '../freezer/freezer_logic.dart' show planStorage;
import 'at_thaw.dart';
import 'prep_list.dart' show PlannedBatch;
import 'scheduler.dart';

/// A dish planned in the prep week (one plan entry).
class PlannedDish {
  final String dishId;
  final String name;
  final String? nameAr;

  /// dinner | breakfast | lunch | snack
  final String slot;

  /// Day it is eaten/cooked (00:00 local).
  final DateTime day;
  final String? proteinType;
  final String? splitNote;
  final FreezerInfo freezer;
  final List<PrepTask> tasks;

  /// Component ids the dish uses and its tags (the Saturday routine jobs read them).
  final List<String> componentIds;
  final List<String> tags;
  const PlannedDish({
    required this.dishId,
    required this.name,
    this.nameAr,
    required this.slot,
    required this.day,
    this.proteinType,
    this.splitNote,
    this.freezer = const FreezerInfo(),
    this.tasks = const [],
    this.componentIds = const [],
    this.tags = const [],
  });
  bool get isDinner => slot == 'dinner';
}

String dayStamp(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

DateTime _d(DateTime d) => DateTime(d.year, d.month, d.day);

/// Task id of the "Pack & label" task for a dinner cooked on [cookDay].
String packTaskId(DateTime cookDay) => 'pack-${dayStamp(cookDay)}';

/// Parses a pack task key ("dish-a1:pack-20261211") -> (dishId, cookDay), or null.
({String dishId, DateTime cookDay})? parsePackKey(String key) {
  final i = key.lastIndexOf(':pack-');
  if (i < 0) return null;
  final stamp = key.substring(i + 6);
  if (stamp.length != 8) return null;
  final y = int.tryParse(stamp.substring(0, 4));
  final m = int.tryParse(stamp.substring(4, 6));
  final d = int.tryParse(stamp.substring(6, 8));
  if (y == null || m == null || d == null) return null;
  return (dishId: key.substring(0, i), cookDay: DateTime(y, m, d));
}

bool _taskInSession(PrepTask t, PlannedDish dish, String kind, DateTime sessionDay) {
  if (kind == 'midweek') return false; // the mid-week session only holds component batches
  final cook = _d(dish.day);
  final fri = kind == 'friday';
  switch (t.when) {
    case 'friday':
      return fri;
    case 'saturday':
      // A Saturday step with a time window ("fridge, up to 40 h") for a dinner further out than the window
      // is done on Friday as portion, bag, freeze (the marinade goes on at thaw): Saturday never holds it.
      if (dish.isDinner && pastWindow(t, cook, _d(sessionDay))) return fri;
      return !fri;
    case 'day_before':
      // Weekend dinners get their day-before work done in the big Friday session.
      return fri && dish.isDinner && (cook.weekday == DateTime.saturday || cook.weekday == DateTime.sunday);
    case 'cook_day':
      // Only the Friday dinner that cooks itself mid-prep is part of a session. Saturday's chef's
      // night is cooked in the evening (Today / Cook mode), not in the morning prep window.
      return fri && dish.isDinner && cook == _d(sessionDay);
    default: // at_thaw
      return false;
  }
}

const _packMin = 8;

PrepTask _rewire(PrepTask t, String from, String to) => PrepTask(
      id: t.id,
      title: t.title,
      titleAr: t.titleAr,
      who: t.who,
      when: t.when,
      kind: t.kind,
      minutes: t.minutes,
      dependsOn: [for (final d in t.dependsOn) d == from ? to : d],
      maxWaitMin: t.maxWaitMin,
      steps: t.steps,
    );

PrepTask _withDeps(PrepTask t, List<String> deps) => PrepTask(
      id: t.id,
      title: t.title,
      titleAr: t.titleAr,
      who: t.who,
      when: t.when,
      kind: t.kind,
      minutes: t.minutes,
      dependsOn: deps,
      maxWaitMin: t.maxWaitMin,
      steps: t.steps,
    );

// ------------------------------------------------------------------ storage wording (fridge vs freezer)

/// A dinner packed for [cookDay] goes in the fridge (not the freezer) when the cook day is within the raw
/// shelf life: Friday to Sunday. Mon-Thu dinners are frozen.
bool dinnerStaysInFridge(PlannedDish dish, DateTime sessionDay) =>
    planStorage(
      proteinType: dish.proteinType,
      packedOn: sessionDay,
      cookDay: dish.day,
      keepsDaysFridge: dish.freezer.keepsDaysFridge,
    ).location ==
    'fridge';

/// A dinner whose dish says "not for the freezer" and gives a short fridge life, planned further out than
/// that life: the pack step says so instead of quietly freezing it (R2-S8). Null when nothing is wrong.
({String en, String ar})? fridgeOnlyWarning(PlannedDish dish, DateTime sessionDay) {
  final keeps = dish.freezer.keepsDaysFridge;
  if (dish.freezer.freezable || keeps == null || keeps <= 0) return null;
  final days = daysBetweenDates(sessionDay, dish.day);
  if (days <= keeps) return null;
  return (
    en: ' (not for the freezer and keeps $keeps days in the fridge, but dinner is $days days out: move it to Fri-Sun or freeze it flat and expect a softer texture)',
    ar: ' (مش للفريزر وبيعيش $keeps يوم في التلاجة، والعشا بعد $days يوم: انقله من الجمعة للأحد أو جمّده مسطّح وهتلاقي القوام أطرى)',
  );
}

final _bagFreeze = RegExp(r'\b(?:bag(?: it)?)(?:,| and)\s+freezes?(?: flat)?(?: in a bag)?\b', caseSensitive: false);
final _plainFreeze = RegExp(r'\s*[;,]?\s*(?:and\s+|then\s+)?\bfreezes?\b(?: wings)?(?: flat)?(?: in a bag)?(?!\w)', caseSensitive: false);
final _arFreeze = RegExp(r'\s*[،,]?\s*(?:و)?جمّد(?:ه|ها)?(?: مسطّح)?', caseSensitive: false);

/// "Coat the leg quarters in the marinade, bag, freeze flat" -> "..., bag it" for a dinner that stays in
/// the fridge. Titles without a freeze fragment are returned unchanged.
String fridgeWording(String title) {
  if (!RegExp(r'\bfreezes?\b', caseSensitive: false).hasMatch(title)) return title;
  var t = title.replaceAll(_bagFreeze, 'bag it');
  t = t.replaceAll(_plainFreeze, '');
  t = t.replaceAll(RegExp(r'\s{2,}'), ' ').replaceAll(RegExp(r'\s+([,;.])'), r'$1').trim();
  return t.isEmpty ? title : t;
}

String fridgeWordingAr(String title) => title.contains('جمّد') ? title.replaceAll(_arFreeze, '').replaceAll(RegExp(r'\s{2,}'), ' ').trim() : title;

final _fromFreezer = RegExp(r'from (?:the )?freezer|out of the freezer|thaw', caseSensitive: false);

/// A task that only moves a bag from the freezer to the fridge: pointless in the Friday session, where the
/// bag is packed that evening (the thaw reminder covers frozen dinners).
bool isThawMoveTask(PrepTask t) => t.when == 'day_before' && (t.id == 'thaw' || _fromFreezer.hasMatch(t.title)) && !RegExp(r'marinat|rub|coat', caseSensitive: false).hasMatch(t.title);

PrepTask _fridgeTask(PrepTask t) {
  final title = fridgeWording(t.title);
  final ar = t.titleAr == null ? null : fridgeWordingAr(t.titleAr!);
  if (title == t.title && ar == t.titleAr) return t;
  return PrepTask(
      id: t.id, title: title, titleAr: ar, who: t.who, when: t.when, kind: t.kind, minutes: t.minutes, dependsOn: t.dependsOn, maxWaitMin: t.maxWaitMin, steps: t.steps);
}

String _normTitle(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0600-\u06ff ]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Receives every dependency the builder had to drop because the task it names is not in this session.
void Function(String taskKey, String missingDep)? onDroppedSessionDependency;

/// Jobs that are made once for the week and shared by several dishes ("Boil 12 eggs for the week",
/// "Make tzatziki"): the same job on another dish is done once and names every dish it serves.
final _sharedJob = RegExp(r'^(make|mix|whisk|blend|prepare|cook|roast|grind|boil|simmer|weigh)\b', caseSensitive: false);

const _chickpeaId = 'cmp-roasted-spiced-chickpeas';
const _labnehId = 'cmp-labneh';

/// The routine Saturday jobs of the week's plan (E3): roasted-chickpea snack bags when a planned dish uses
/// them, strain labneh when any planned dish uses it, Sunday's office breakfast box when Sunday's
/// breakfast is an office dish. A week without those items has an empty Saturday session.
List<SessionTask> saturdayRoutineTasks(List<PlannedDish> planned, DateTime sessionDay) {
  final sunday = addDays(_d(sessionDay), 1);
  final out = <SessionTask>[];
  if (planned.any((p) => p.componentIds.contains(_chickpeaId))) {
    out.add(const SessionTask(
        'session',
        PrepTask(
            id: 'sat-chickpeas',
            title: 'Roast the spiced chickpeas and bag the snack portions',
            titleAr: 'حمّص مشوي بالتوابل وقسّمه أكياس سناك',
            who: 'him',
            when: 'saturday',
            kind: 'oven',
            minutes: 25)));
  }
  if (planned.any((p) => p.componentIds.contains(_labnehId))) {
    out.add(const SessionTask(
        'session',
        PrepTask(
            id: 'sat-labneh',
            title: 'Strain the yogurt for labneh (sets overnight)',
            titleAr: 'صفّي الزبادي للبنة (بتتماسك بالليل)',
            who: 'her',
            when: 'saturday',
            kind: 'hands',
            minutes: 5)));
  }
  if (planned.any((p) => p.slot == 'breakfast' && _d(p.day) == sunday && p.tags.contains('office'))) {
    out.add(const SessionTask(
        'session',
        PrepTask(
            id: 'sat-office-box',
            title: "Pack Sunday's office breakfast box",
            titleAr: 'جهّز علبة فطار المكتب بتاعة الأحد',
            who: 'her',
            when: 'saturday',
            kind: 'hands',
            minutes: 10)));
  }
  return out;
}

/// Builds the session's task list. [kind] is friday | saturday; [sessionDay] its date.
/// Dishes appearing in several entries contribute their prep tasks once; each dinner entry gets its own
/// "Pack & label" task on Friday (unless it is cooked the same day). Identical jobs of several dishes
/// ("Boil 12 eggs") appear once. [laterMarinades] are marinade batches the window fitter made in a later
/// session: the dish's Friday marinate step names the day they are made.
List<SessionTask> buildSessionTasks({
  required String kind,
  required DateTime sessionDay,
  required List<PlannedDish> planned,
  bool autoTasks = true,
  List<PlannedBatch> laterMarinades = const [],
  Set<String> stockedDishIds = const {},
}) {
  final out = <SessionTask>[];
  final seen = <String>{};
  final fri = kind == 'friday';
  // '<dish>:<task id>' of the identical jobs left out of this session -> the key of the one that stays.
  final dropped = <String, String>{};
  final survivors = <String, int>{};
  final survivorDishes = <int, List<({String en, String ar})>>{};

  for (final dish in planned) {
    if (!seen.add(dish.dishId)) continue;
    // A dinner already in the freezer (commissary bag) needs no prep of its own in any session: only its cook-day steps.
    final stockedFri = dish.isDinner && stockedDishIds.contains(dish.dishId);
    final stays = fri && dish.isDinner && dinnerStaysInFridge(dish, sessionDay);
    final included = <PrepTask>[];
    for (final t in dish.tasks) {
      if (stockedFri && t.when != 'cook_day') continue;
      if (!_taskInSession(t, dish, kind, sessionDay)) continue;
      if (fri && isThawMoveTask(t)) continue; // no "move the bag from the freezer" on packing day
      included.add(t);
    }
    final ids = {for (final t in included) t.id};
    for (var t in included) {
      // A "marinate (fridge, up to 48 h)" step for a dinner further out than its window keeps only
      // the hands work (portion, bag flat, freeze); the marinade goes on at thaw.
      final split = dish.isDinner && pastWindow(t, _d(dish.day), _d(sessionDay));
      if (split) {
        t = splitMarinateTask(t, dishName: dish.name, dishNameAr: dish.nameAr, protein: dish.proteinType);
      } else if (stays) {
        t = _fridgeTask(t);
      }
      // A dinner sooner than the window's minimum ("12-40 h") says so instead of promising the window.
      if (!split && dish.isDinner) {
        final short = belowWindowMinimum(t, _d(dish.day), _d(sessionDay));
        if (short != null) t = withShortWindowNote(t, short, marinateWindow(t.title)!.min!);
      }
      // The marinade of this dish was made in a later session: say so on the step that uses it.
      if (fri && !split && RegExp(r'marinat|coat', caseSensitive: false).hasMatch(t.title)) {
        final later = [for (final b in laterMarinades) if (b.forDishes.contains(dish.name)) b];
        if (later.isNotEmpty) {
          final day = later.first.session == 'saturday' ? 'Saturday' : 'mid-week';
          final dayAr = later.first.session == 'saturday' ? 'السبت' : 'منتصف الأسبوع';
          t = PrepTask(
              id: t.id,
              title: '${t.title} (marinade ${later.first.name} is made $day: add it then)',
              titleAr: '${t.titleAr ?? t.title} (التتبيلة بتتعمل $dayAr: ضيفها وقتها)',
              who: t.who,
              when: t.when,
              kind: t.kind,
              minutes: t.minutes,
              dependsOn: t.dependsOn,
              maxWaitMin: t.maxWaitMin,
              steps: t.steps);
        }
      }
      // The same job on another dish ("Boil 12 eggs for the week") is done once. Only a job nothing
      // else of its dish waits for and that waits for nothing can be left out.
      final sig = '${t.when}|${_normTitle(t.title)}';
      final free = _sharedJob.hasMatch(t.title) && t.dependsOn.where(ids.contains).isEmpty;
      if (free && survivors.containsKey(sig) && out[survivors[sig]!].dishId != dish.dishId) {
        survivorDishes[survivors[sig]!]!.add((en: dish.name, ar: (dish.nameAr ?? '').isEmpty ? dish.name : dish.nameAr!));
        dropped['${dish.dishId}:${t.id}'] = out[survivors[sig]!].key;
        continue;
      }
      out.add(SessionTask(dish.dishId, t));
      if (free) {
        survivors.putIfAbsent(sig, () => out.length - 1);
        survivorDishes.putIfAbsent(out.length - 1, () => [(en: dish.name, ar: (dish.nameAr ?? '').isEmpty ? dish.name : dish.nameAr!)]);
      }
    }
  }
  // Shared jobs name every dish they serve.
  survivorDishes.forEach((i, names) {
    if (names.length < 2) return;
    final s = out[i];
    out[i] = SessionTask(
        s.dishId,
        PrepTask(
            id: s.task.id,
            title: '${s.task.title} (for ${names.map((n) => n.en).join(', ')})',
            titleAr: '${s.task.titleAr ?? s.task.title} (لـ${names.map((n) => n.ar).join('، ')})',
            who: s.task.who,
            when: s.task.when,
            kind: s.task.kind,
            minutes: s.task.minutes,
            dependsOn: s.task.dependsOn,
            maxWaitMin: s.task.maxWaitMin,
            steps: s.task.steps),
        rank: s.rank);
  });

  if (dropped.isNotEmpty) {
    for (var i = 0; i < out.length; i++) {
      final o = out[i];
      if (!o.task.dependsOn.any((d) => dropped.containsKey('${o.dishId}:$d'))) continue;
      out[i] = SessionTask(o.dishId, _withDeps(o.task, [for (final d in o.task.dependsOn) dropped['${o.dishId}:$d'] ?? d]), rank: o.rank);
    }
  }
  if (!autoTasks) return _cleanDeps(out);

  if (!fri && kind == 'saturday') out.addAll(saturdayRoutineTasks(planned, sessionDay));

  if (fri) {
    final dinners = planned.where((p) => p.isDinner).toList();
    if (dinners.isNotEmpty) {
      out.add(const SessionTask(
        'session',
        PrepTask(id: 'greens', title: 'Wash & spin greens', titleAr: 'اغسل وجفف الورقيات', who: 'her', kind: 'hands', minutes: 15),
      ));
    }
    final packedIds = <String>{};
    // terminal task id -> merged pack task id, per dish (a dish planned twice packs the second
    // dinner after the first one).
    final merged = <String, String>{};
    for (final dish in dinners) {
      if (stockedDishIds.contains(dish.dishId)) continue;
      final cook = _d(dish.day);
      if (cook == _d(sessionDay)) continue; // cooked tonight, nothing to store
      final id = packTaskId(cook);
      if (!packedIds.add('${dish.dishId}:$id')) continue;
      // Pack after the dish's hands work (passive marinating happens in the bag).
      final prepIds = <String>{};
      final used = <String>{};
      final sharedDeps = <String>[];
      for (final t in dish.tasks) {
        if (t.when == 'cook_day' || t.when == 'at_thaw' || t.kind == 'passive') continue;
        if (!_taskInSession(t, dish, kind, sessionDay)) continue;
        if (isThawMoveTask(t)) continue;
        final dup = dropped['${dish.dishId}:${t.id}'];
        if (dup != null) {
          sharedDeps.add(dup); // the shared job is done once, in another dish's name
          continue;
        }
        prepIds.add(t.id);
        used.addAll(t.dependsOn);
      }
      final terminals = prepIds.where((i) => !used.contains(i)).toList()..sort();
      final dependsOn = [for (final t in terminals) merged['${dish.dishId}:$t'] ?? t, ...sharedDeps];
      // One tick for "do the last step + pack + label": Pack & label joins whoever owns the dish's last
      // task (a task nothing else in the session waits for): his coat-and-bag step, or the oven / burner
      // step the dish ends with. The tick keeps the pack key, so ticking it still creates the bag. A
      // separate Reem task stays only when the dish has no task of its own in this session.
      PrepTask? mergeInto;
      var mergeAt = -1;
      var mergeRank = -1;
      for (final tid in terminals) {
        if (merged.containsKey('${dish.dishId}:$tid')) continue;
        final idx = out.indexWhere((e) => e.dishId == dish.dishId && e.task.id == tid);
        if (idx < 0) continue;
        final t = out[idx].task;
        final rank = t.kind == 'hands' ? 2 : 1; // a hands step beats an appliance step
        if (rank > mergeRank || (rank == mergeRank && idx > mergeAt)) {
          mergeInto = t;
          mergeAt = idx;
          mergeRank = rank;
        }
      }
      if (mergeInto != null) {
        final t = mergeInto;
        out.removeAt(mergeAt);
        for (var k = 0; k < out.length; k++) {
          final o = out[k];
          if (o.dishId == dish.dishId && o.task.dependsOn.contains(t.id)) {
            out[k] = SessionTask(o.dishId, _rewire(o.task, t.id, id), rank: o.rank);
          }
        }
        merged['${dish.dishId}:${t.id}'] = id;
        out.add(SessionTask(
          dish.dishId,
          PrepTask(
            id: id,
            title: '${t.title} + pack & label${fridgeOnlyWarning(dish, sessionDay)?.en ?? ''}',
            titleAr: '${t.titleAr ?? t.title} + تعبئة وتسمية${fridgeOnlyWarning(dish, sessionDay)?.ar ?? ''}',
            who: t.who,
            kind: t.kind,
            minutes: t.minutes + _packMin,
            maxWaitMin: t.maxWaitMin,
            steps: t.steps,
            // The other last tasks of the dish still finish before the bag is packed.
            dependsOn: [...t.dependsOn, for (final d in dependsOn) if (d != t.id && d != id) d],
          ),
        ));
        continue;
      }
      out.add(SessionTask(
        dish.dishId,
        PrepTask(
          id: id,
          title: 'Pack & label: ${dish.name}${fridgeOnlyWarning(dish, sessionDay)?.en ?? ''}',
          titleAr: 'تعبئة وتسمية: ${dish.nameAr ?? dish.name}${fridgeOnlyWarning(dish, sessionDay)?.ar ?? ''}',
          who: 'her',
          kind: 'hands',
          minutes: _packMin,
          dependsOn: dependsOn,
        ),
      ));
    }
  }
  return _cleanDeps(out);
}

/// A dependency id is a task of the same dish, or a full 'dish:task' key (a shared job done once).
String _depKey(String dishId, String d) => d.contains(':') ? d : '$dishId:$d';

/// Drops dependencies on tasks that are not in this session (they run in another session, earlier by
/// `when`), and says so instead of dropping them silently.
List<SessionTask> _cleanDeps(List<SessionTask> tasks) {
  final keys = {for (final t in tasks) t.key};
  return [
    for (final t in tasks)
      if (t.task.dependsOn.every((d) => keys.contains(_depKey(t.dishId, d))))
        t
      else
        () {
          final keep = <String>[];
          for (final d in t.task.dependsOn) {
            if (keys.contains(_depKey(t.dishId, d))) {
              keep.add(d);
            } else {
              developer.log('Dropped dependency ${t.key} -> $d (not in this session)', name: 'prep.session');
              onDroppedSessionDependency?.call(t.key, d);
            }
          }
          return SessionTask(t.dishId, _withDeps(t.task, keep), rank: t.rank);
        }(),
  ];
}
