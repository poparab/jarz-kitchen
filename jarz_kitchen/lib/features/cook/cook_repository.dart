import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../prep/at_thaw_repo.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../shop/shopping_generator.dart' show expandDishLines;
import 'cook_dedupe.dart';
import '../../core/models/models.dart';
import '../freezer/freezer_repository.dart';
import '../prep/prep_stock.dart';
import '../track/track_repository.dart' show ratingId;
import 'dish_status.dart';
import 'from_fridge.dart';

/// verdict: keep | tweak | drop
class PersonVerdict {
  final String verdict;
  final String? note;
  const PersonVerdict(this.verdict, [this.note]);
}

/// Fresh-at-service lines and steps one component adds to the Finish list.
class ComponentFinish {
  final String componentId;
  final String name;
  final String? nameAr;
  final List<IngredientLine> lines;
  final List<BiText> steps;
  const ComponentFinish(this.componentId, this.name, this.nameAr, this.lines, this.steps);
}

class CookDish {
  final Dish dish;
  final List<IngredientLine> lines;

  /// The same lines before merging, one per recipe group; step cards pick by group from these.
  final List<IngredientLine> stepLines;

  /// Service card (pull / fire / finish); empty for dishes without one.
  final ServiceCard card;

  /// Component finish lines of the dish's refs (full table, as written on the component).
  final List<ComponentFinish> finishes;

  /// componentId -> the batch the dish pulls from (oldest use-by first), when one is in stock.
  final Map<String, PrepBatch> batches;

  /// "Mix the <marinade> and add it to the <protein> as it thaws" when the marinade is mixed on the
  /// cook day (English / Arabic); null otherwise.
  final String? atThaw, atThawAr;
  const CookDish(this.dish, this.lines, {List<IngredientLine>? stepLines, this.card = const ServiceCard(), this.finishes = const [], this.batches = const {}, this.atThaw, this.atThawAr}) : stepLines = stepLines ?? lines;

  /// The recipe steps; a step that makes a component already in stock reads "from the fridge".
  List<CookStep> get steps => stepsWithStock(decodeList(dish.stepsJson, CookStep.fromJson), card, batches.containsKey);

  /// The fire list with the same in-stock replacement.
  List<FireStep> get fire => fireWithStock(card, batches.containsKey);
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
    final byId = {for (final c in comps) c.id: c};
    final card = ServiceCard.parse(dish.serviceJson);
    final finishes = <ComponentFinish>[];
    final batches = <String, PrepBatch>{};
    if (!card.isEmpty) {
      final stock = await (db.select(db.prepBatches)
            ..where((t) => t.deleted.equals(false) & t.status.equals('active') & t.qtyLeft.isBiggerThanValue(0))
            ..orderBy([(t) => OrderingTerm.asc(t.useBy)]))
          .get();
      // Same lookup as Today's "From the fridge": pull ids and the dish's component refs.
      final day = dateOnly(DateTime.now());
      final ids = {
        for (final p in card.pull) if (p.componentId != null) p.componentId!,
        for (final r in decodeList(dish.componentsJson, DishComponentRef.fromJson)) r.componentId,
      };
      for (final id in ids) {
        final b = stockForPull(stock, id, day);
        if (b != null) batches[id] = b;
      }
      for (final ref in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
        final c = byId[ref.componentId];
        if (c == null) continue;
        final lines = decodeList(c.finishJson, IngredientLine.fromJson);
        final steps = ComponentPrep.parse(c.prepJson).finishSteps;
        if (lines.isEmpty && steps.isEmpty) continue;
        finishes.add(ComponentFinish(c.id, c.name, c.nameAr, lines, steps));
      }
    }
    final raw = expandDishLines(dish, byId);
    final cookDay = dateOnly(DateTime.now());
    return CookDish(dish, mergeIngredientLines(raw), stepLines: raw, card: card, finishes: finishes, batches: batches,
        atThaw: await atThawNoteFor(db, dish, cookDay), atThawAr: await atThawNoteFor(db, dish, cookDay, arabic: true));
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
        await db.into(db.ratings).insertOnConflictUpdate(RatingsCompanion(
              id: Value(ratingId(dishId, e.key, day)),
              dishId: Value(dishId),
              person: Value(e.key),
              day: Value(day),
              verdict: Value(e.value.verdict),
              note: Value(note.isEmpty ? null : note),
              deleted: const Value(false),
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
      final todo = await (db.select(db.planEntries)
            ..where((t) =>
                t.dishId.equals(dishId) &
                t.slot.equals('dinner') &
                t.day.equals(day) &
                t.deleted.equals(false) &
                t.status.isNotIn(const ['cooked', 'skipped', 'eaten_out'])))
          .get();
      final n = await (db.update(db.planEntries)
            ..where((t) =>
                t.dishId.equals(dishId) &
                t.slot.equals('dinner') &
                t.day.equals(day) &
                t.deleted.equals(false) &
                t.status.isNotIn(const ['cooked', 'skipped', 'eaten_out'])))
          .write(PlanEntriesCompanion(status: const Value('cooked'), updatedAt: Value(stamp)));
      marked = n > 0;
      // The prepped components of this dinner are used up (FIFO by use-by).
      await PrepStockRepository(db).consumeForCookedEntries(todo, now: stamp); // also uses up the bag
      if (todo.isEmpty) await FreezerRepository(db).markUsedForCooked(dishId, day);
      await syncDishStatus(db, dishId);
    });
    return marked;
  }
}
