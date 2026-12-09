// Turns the week's planned dishes into the task list of one prep session
// (Friday or Saturday), adding the standard batch tasks. Pure Dart.
import '../../core/models/models.dart';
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
      return !fri;
    case 'day_before':
      // Weekend dinners get their day-before work done in the big Friday session.
      return fri && dish.isDinner && (cook.weekday == DateTime.saturday || cook.weekday == DateTime.sunday);
    case 'cook_day':
      // The dinner that cooks itself mid-prep (Friday) / chef's night (Saturday).
      return dish.isDinner && cook == _d(sessionDay);
    default: // at_thaw
      return false;
  }
}

/// Builds the session's task list. [kind] is friday | saturday; [sessionDay] its date.
/// Dishes appearing in several entries contribute their prep tasks once; each
/// dinner entry gets its own "Pack & label" task on Friday (unless it is cooked
/// the same day).
List<SessionTask> buildSessionTasks({
  required String kind,
  required DateTime sessionDay,
  required List<PlannedDish> planned,
  bool autoTasks = true,
}) {
  final out = <SessionTask>[];
  final seen = <String>{};
  final fri = kind == 'friday';

  for (final dish in planned) {
    final included = <PrepTask>[];
    if (seen.add(dish.dishId)) {
      for (final t in dish.tasks) {
        if (_taskInSession(t, dish, kind, sessionDay)) included.add(t);
      }
      for (final t in included) {
        out.add(SessionTask(dish.dishId, t));
      }
    }
  }

  if (!autoTasks) return out;

  if (fri) {
    final dinners = planned.where((p) => p.isDinner).toList();
    if (dinners.isNotEmpty) {
      out.add(const SessionTask(
        'session',
        PrepTask(id: 'greens', title: 'Wash & spin greens', titleAr: 'اغسل وجفف الورقيات', who: 'her', kind: 'hands', minutes: 15),
      ));
    }
    final packedIds = <String>{};
    for (final dish in dinners) {
      final cook = _d(dish.day);
      if (cook == _d(sessionDay)) continue; // cooked tonight, nothing to store
      final id = packTaskId(cook);
      if (!packedIds.add('${dish.dishId}:$id')) continue;
      // Pack after the dish's hands work (passive marinating happens in the bag).
      final prepIds = <String>{};
      final used = <String>{};
      for (final t in dish.tasks) {
        if (t.when == 'cook_day' || t.when == 'at_thaw' || t.kind == 'passive') continue;
        if (!_taskInSession(t, dish, kind, sessionDay)) continue;
        prepIds.add(t.id);
        used.addAll(t.dependsOn);
      }
      final terminals = prepIds.where((i) => !used.contains(i)).toList()..sort();
      out.add(SessionTask(
        dish.dishId,
        PrepTask(
          id: id,
          title: 'Pack & label: ${dish.name}',
          titleAr: 'تعبئة وتسمية: ${dish.nameAr ?? dish.name}',
          who: 'her',
          kind: 'hands',
          minutes: 8,
          dependsOn: terminals,
        ),
      ));
    }
  }
  return out;
}
