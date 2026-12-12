// Reads the data an at-thaw marinade note needs (dish + components) and returns its text.
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import 'at_thaw.dart';
import 'prep_list.dart';

/// "Mix the <marinade> and add it to the <protein> as it thaws" for [dish] cooked on [cookDay], or
/// null when the marinade is not an at-thaw job (made Friday, frozen in, or the dish has none).
Future<String?> atThawNoteFor(AppDatabase db, Dish dish, DateTime cookDay, {bool arabic = false}) async {
  final refs = decodeList(dish.componentsJson, DishComponentRef.fromJson);
  if (refs.isEmpty) return null;
  final comps = {
    for (final c in await (db.select(db.components)..where((t) => t.deleted.equals(false))).get()) c.id: MiseComponent.fromRow(c),
  };
  final day = dateOnly(cookDay);
  return atThawText(
    atThawMarinades(
      tasks: decodeList(dish.prepTasksJson, PrepTask.fromJson),
      refs: refs,
      components: comps,
      cookDay: day,
      sessionDay: prepWeekStart(day),
    ),
    dish.proteinType,
    arabic: arabic,
  );
}
