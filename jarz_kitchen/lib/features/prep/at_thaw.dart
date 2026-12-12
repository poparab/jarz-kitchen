// Acid marinades go on at thaw, not into the freezer (house rule). Two cases put a marinade on the
// cook day instead of in a prep session: the dish's Friday "marinate (fridge, up to N h)" step would
// run longer than N hours before the dinner, or the marinade's own fridge life does not reach the
// dinner. Pure Dart.
import '../../core/models/models.dart';
import 'prep_list.dart';

final _window = RegExp(r'up to (\d+)\s*h\b', caseSensitive: false);

/// Hours in "up to 48 h" of a prep task title, or null when the task has no time window.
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

/// The marinades of a dish that are mixed on the cook day: its marinade components that cannot be
/// frozen (acid / yogurt), when the Friday marinate step is past its window or the jar would not keep
/// until the dinner.
List<MiseComponent> atThawMarinades({
  required List<PrepTask> tasks,
  required List<DishComponentRef> refs,
  required Map<String, MiseComponent> components,
  required DateTime cookDay,
  required DateTime sessionDay,
}) {
  final hours = hoursFromFriday(cookDay, sessionDay);
  if (hours <= 0) return const [];
  final split = tasks.any((t) => pastWindow(t, cookDay, sessionDay));
  final days = hours ~/ 24;
  return [
    for (final r in refs)
      if (components[r.componentId] case final c? when c.role == 'marinade' && !c.freezable && (split || days > c.fridgeDays)) c,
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
