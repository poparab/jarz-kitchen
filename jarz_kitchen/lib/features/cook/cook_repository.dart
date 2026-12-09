import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../shop/shopping_generator.dart' show expandDishLines;
import '../../core/models/models.dart';
import 'dish_status.dart';

/// verdict: keep | tweak | drop
class PersonVerdict {
  final String verdict;
  final String? note;
  const PersonVerdict(this.verdict, [this.note]);
}

class CookDish {
  final Dish dish;
  final List<IngredientLine> lines;
  const CookDish(this.dish, this.lines);
  List<CookStep> get steps => decodeList(dish.stepsJson, CookStep.fromJson);
}

final cookRepositoryProvider = Provider<CookRepository>((ref) => CookRepository(ref.watch(dbProvider)));

final cookDishProvider = FutureProvider.family<CookDish?, String>((ref, id) => ref.watch(cookRepositoryProvider).load(id));

String ratingDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CookRepository {
  final AppDatabase db;
  CookRepository(this.db);

  Future<CookDish?> load(String dishId) async {
    final dish = await (db.select(db.dishes)..where((t) => t.id.equals(dishId) & t.deleted.equals(false))).getSingleOrNull();
    if (dish == null) return null;
    final comps = await (db.select(db.components)..where((t) => t.deleted.equals(false))).get();
    return CookDish(dish, expandDishLines(dish, {for (final c in comps) c.id: c}));
  }

  /// Writes one Rating per person, appends tweak notes to the dish, marks today's plan entry cooked.
  /// Returns true when today's planned dinner (this dish) was marked cooked.
  Future<bool> submitRatings(String dishId, Map<String, PersonVerdict> verdicts, {DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    final day = dateOnly(stamp);
    var marked = false;
    await db.transaction(() async {
      final notes = <String>[];
      for (final e in verdicts.entries) {
        final note = (e.value.note ?? '').trim();
        await db.into(db.ratings).insert(RatingsCompanion.insert(
              id: newId(),
              dishId: dishId,
              person: e.key,
              day: day,
              verdict: e.value.verdict,
              note: Value(note.isEmpty ? null : note),
              updatedAt: Value(stamp),
            ));
        if (e.value.verdict == 'tweak' && note.isNotEmpty) notes.add('${ratingDate(day)} ${e.key}: $note');
      }
      if (notes.isNotEmpty) {
        final dish = await (db.select(db.dishes)..where((t) => t.id.equals(dishId))).getSingleOrNull();
        if (dish != null) {
          final prev = (dish.tweakNotes ?? '').trim();
          final joined = [if (prev.isNotEmpty) prev, ...notes].join('\n');
          await (db.update(db.dishes)..where((t) => t.id.equals(dishId)))
              .write(DishesCompanion(tweakNotes: Value(joined), updatedAt: Value(stamp)));
        }
      }
      final n = await (db.update(db.planEntries)
            ..where((t) =>
                t.dishId.equals(dishId) &
                t.slot.equals('dinner') &
                t.day.equals(day) &
                t.deleted.equals(false) &
                t.status.isNotIn(const ['cooked', 'skipped', 'eaten_out'])))
          .write(PlanEntriesCompanion(status: const Value('cooked'), updatedAt: Value(stamp)));
      marked = n > 0;
      await syncDishStatus(db, dishId);
    });
    return marked;
  }
}
