// R2-S8: a dish marked "not for the freezer" with a short fridge life (freezer.keepsDaysFridge) only keeps
// from the prep session that makes it. The window is read from the dish data (freezerJson + prepTasksJson),
// never from a list of names, so it follows whatever the seed says.
import '../../../core/db/database.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';

/// Fridge life of raw fish and seafood that does not freeze: 1 day (bought Friday, cooked Friday or Saturday;
/// household rule, trying to conceive). Anything for a later day freezes flat and thaws the night before (R3-U2).
const fridgeSeafoodDays = 1;

/// 1 when the dish is made in the Saturday session only (it has prep tasks and none on Friday), else 0:
/// the protein is bought and packed on Friday.
int _sessionOffset(Dish d) {
  final tasks = decodeList(d.prepTasksJson, PrepTask.fromJson);
  if (tasks.isEmpty) return 0;
  final onFriday = tasks.any((t) => t.when == 'friday');
  final onSaturday = tasks.any((t) => t.when == 'saturday');
  return !onFriday && onSaturday ? 1 : 0;
}

/// Last cook day of a fridge-only dish, as days after the prep Friday of its week; null when the dish
/// freezes or has no stated fridge life (no limit).
int? fridgeLastCookOffset(Dish d) {
  final keeps = fridgeOnlyDays(d);
  return keeps == null ? null : _sessionOffset(d) + keeps;
}

/// Fridge life in days of a fridge-only dish (null when it freezes or none is stated).
///
/// A fresh fish, shrimp or seafood dinner that does not freeze and states no fridge life uses [fridgeSeafoodDays]
/// (bought Friday, cooked by Sunday); other proteins without a stated life are unlimited.
int? fridgeOnlyDays(Dish d) {
  final f = FreezerInfo.parse(d.freezerJson);
  if (f.freezable) return null;
  final keeps = f.keepsDaysFridge;
  if (keeps != null && keeps > 0) return keeps;
  const seafood = {'fish', 'shrimp', 'seafood'};
  if (d.mealType == 'dinner' && seafood.contains((d.proteinType ?? '').toLowerCase())) return fridgeSeafoodDays;
  return null;
}

/// May [d] be cooked on [day]? Always true for dishes that freeze or have no stated fridge life.
/// [friday] is the prep Friday of the week (derived from [day] when null).
bool fridgeLifeOk(Dish d, DateTime day, [DateTime? friday]) {
  final last = fridgeLastCookOffset(d);
  if (last == null) return true;
  return daysBetweenDates(friday ?? prepWeekStart(day), day) <= last;
}
