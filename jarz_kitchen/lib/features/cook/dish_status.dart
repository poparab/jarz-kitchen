// Dish status from ratings: pure rule + the DB sync + the drop confirmation dialog.
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/tap_guard.dart';

/// The dish status after ratings. [latest] = the most recent verdict per person (keep | tweak | drop).
/// Any drop wins, then any tweak; both of them keep = keep; a single keep moves want_to_try to active
/// and otherwise leaves the status alone. No ratings = unchanged.
String nextDishStatus(String current, Map<String, String> latest) {
  if (latest.isEmpty) return current;
  final v = latest.values;
  if (v.contains('drop')) return 'drop';
  if (v.contains('tweak')) return 'tweak';
  if (latest.length >= 2 && v.every((x) => x == 'keep')) return 'keep';
  return current == 'want_to_try' ? 'active' : current;
}

/// Latest verdict per person for [dishId] (newest day, then newest update, wins).
Future<Map<String, String>> latestVerdicts(AppDatabase db, String dishId) async {
  final rows = await (db.select(db.ratings)
        ..where((t) => t.dishId.equals(dishId) & t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.desc(t.day), (t) => OrderingTerm.desc(t.updatedAt)]))
      .get();
  final out = <String, String>{};
  for (final r in rows) {
    out.putIfAbsent(r.person, () => r.verdict);
  }
  return out;
}

/// Recomputes and stores Dish.status from the ratings on file. Returns the new status (null = no dish).
Future<String?> syncDishStatus(AppDatabase db, String dishId) async {
  final dish = await (db.select(db.dishes)..where((t) => t.id.equals(dishId))).getSingleOrNull();
  if (dish == null) return null;
  final next = nextDishStatus(dish.status, await latestVerdicts(db, dishId));
  if (next != dish.status) {
    await (db.update(db.dishes)..where((t) => t.id.equals(dishId)))
        .write(DishesCompanion(status: Value(next), updatedAt: Value(DateTime.now())));
  }
  return next;
}

/// Whether saving [newVerdicts] (person -> verdict) on top of the existing ratings would drop the dish.
Future<bool> wouldDropDish(AppDatabase db, String dishId, Map<String, String> newVerdicts) async {
  final merged = {...await latestVerdicts(db, dishId), ...newVerdicts};
  return merged.values.contains('drop');
}

Future<bool> confirmDropDialog(BuildContext context, String dishName) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(c.tr('Drop this dish?', 'نشيل الأكلة دي؟')),
      content: Text(c.tr('$dishName will leave the rotation and will not be suggested again.', '$dishName هتخرج من الخطة ومش هتتقترح تاني.')),
      actions: [
        TextButton(onPressed: () => popOnce(c, false), child: Text(c.tr('Cancel', 'إلغاء'))),
        FilledButton(onPressed: () => popOnce(c, true), child: Text(c.tr('Drop it', 'شيلها'))),
      ],
    ),
  );
  return ok ?? false;
}
