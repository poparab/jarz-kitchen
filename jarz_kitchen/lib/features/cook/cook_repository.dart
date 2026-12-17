import '../../core/service_card_of.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../prep/at_thaw.dart' show atThawItemsForDish, atThawItemsNote, ingredientNamesAr;
import '../prep/prep_list.dart' show MiseComponent;
import 'service_widgets.dart' show PullNeed, pullNeedFor;
import '../../core/db/database.dart';
import '../../core/clock.dart';
import '../../core/providers.dart';
import '../library/library_repository.dart' show componentsProvider;
import '../shop/shopping_generator.dart' show expandDishLines;
import 'cook_dedupe.dart';
import '../../core/models/models.dart';
import '../freezer/freezer_repository.dart';
import '../prep/prep_repository.dart' show PrepRepository;
import '../prep/prep_stock.dart';
import '../prep/dish_status_service.dart';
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

  /// pull item index -> what stock it expects (W3-01); missing = fromPrep.
  final Map<int, PullNeed> needs;

  /// componentId -> the day of the prep session that will make it before this dinner (not made yet).
  final Map<String, DateTime> scheduled;

  /// componentId -> grams (or ml, pc) of it this dinner takes, so "in stock" can say "only N left, need M".
  final Map<String, double> needQty;

  /// componentId -> everything left of it across all its good jars (R8-U6).
  final Map<String, double> totalLeft;
  const CookDish(this.dish, this.lines, {this.totalLeft = const {}, List<IngredientLine>? stepLines, this.card = const ServiceCard(), this.finishes = const [], this.batches = const {}, this.atThaw, this.atThawAr, this.needs = const {}, this.scheduled = const {}, this.needQty = const {}}) : stepLines = stepLines ?? lines;

  PullNeed needOf(int pullIndex) => needs[pullIndex] ?? PullNeed.fromPrep;

  /// The recipe steps; a step that makes a component already in stock reads "from the fridge".
  List<CookStep> get steps => stepsWithStock(decodeList(dish.stepsJson, CookStep.fromJson), card, batches.containsKey);

  /// The fire list with the same in-stock replacement.
  List<FireStep> get fire => fireWithStock(card, batches.containsKey);
}

/// How much of each component the dish uses (its component refs' amounts; refs without one are left out).
Map<String, double> needQtyByComponent(Dish dish) {
  final out = <String, double>{};
  for (final r in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
    if (r.qty != null && r.qty! > 0) out[r.componentId] = (out[r.componentId] ?? 0) + r.qty!;
  }
  return out;
}

final cookRepositoryProvider = Provider<CookRepository>((ref) => CookRepository(ref.watch(dbProvider)));

/// Re-loads when the prepped stock, the components or the day change, so Cook shows the same jars as
/// Today without reopening (W3-02). The screen keeps the old value on screen while it reloads.
final cookDishProvider = FutureProvider.family<CookDish?, String>((ref, id) async {
  final stock = await ref.watch(prepBatchesProvider.future);
  ref.watch(componentsProvider);
  final day = ref.watch(todayProvider);
  return ref.watch(cookRepositoryProvider).load(id, stock: stock, day: day);
});

String ratingDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CookRepository {
  final AppDatabase db;
  CookRepository(this.db);

  Future<CookDish?> load(String dishId, {List<PrepBatch>? stock, DateTime? day}) async {
    final dish = await (db.select(db.dishes)..where((t) => t.id.equals(dishId) & t.deleted.equals(false))).getSingleOrNull();
    if (dish == null) return null;
    final comps = await (db.select(db.components)..where((t) => t.deleted.equals(false))).get();
    final byId = {for (final c in comps) c.id: c};
    final cookDay = dateOnly(day ?? DateTime.now());
    final card = serviceCardOf(dish, cookDay: cookDay, namesAr: await ingredientNamesAr(db));
    final finishes = <ComponentFinish>[];
    final finishStepLines = <IngredientLine>[];
    final batches = <String, PrepBatch>{};
    final totalLeft = <String, double>{};
    if (!card.isEmpty) {
      final all = stock ??
          await (db.select(db.prepBatches)
                ..where((t) => t.deleted.equals(false) & t.status.equals('active') & t.qtyLeft.isBiggerThanValue(0))
                ..orderBy([(t) => OrderingTerm.asc(t.useBy)]))
              .get();
      // Same lookup as Today's "From the fridge": pull ids and the dish's component refs.
      final ids = {
        for (final p in card.pull) if (p.componentId != null) p.componentId!,
        for (final r in decodeList(dish.componentsJson, DishComponentRef.fromJson)) r.componentId,
      };
      final need = needQtyByComponent(dish);
      for (final id in ids) {
        final b = stockForPull(all, id, cookDay, needQty: need[id]);
        if (b != null) {
          batches[id] = b;
          totalLeft[id] = stockLeftFor(all, id, cookDay);
        }
      }
      for (final ref in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
        final c = byId[ref.componentId];
        if (c == null) continue;
        final lines = decodeList(c.finishJson, IngredientLine.fromJson);
        final steps = ComponentPrep.parse(c.prepJson).finishSteps;
        if (lines.isEmpty && steps.isEmpty) continue;
        finishes.add(ComponentFinish(c.id, c.name, c.nameAr, lines, steps));
        // R6-U5: the component's own finishing lines (the salad's veg at the salad's amounts) are lines of a group of their own,
        // so a step that dices and dresses the salad lists these and not the tray's or the grill's amounts.
        for (final l in lines) {
          finishStepLines.add(IngredientLine(
              ingredientId: l.ingredientId, name: l.name, nameAr: l.nameAr, qty: l.qty, unit: l.unit, note: l.note, finisher: l.finisher, group: ref.role == 'salad' ? 'Salad' : c.name));
        }
      }
    }
    final raw = expandDishLines(dish, byId);
    final planned = await (db.select(db.planEntries)
          ..where((t) => t.deleted.equals(false) & t.dishId.equals(dishId) & t.day.equals(cookDay)))
        .get();
    final mise = {for (final c in comps) c.id: MiseComponent.fromRow(c)};
    final scheduled = planned.isEmpty ? const <String, DateTime>{} : await PrepRepository(db).scheduledBatchDays(cookDay, now: cookDay);
    final needs = {
      for (var i = 0; i < card.pull.length; i++)
        i: pullNeedFor(
            item: card.pull[i], dish: dish, components: mise, cookDay: cookDay, plannedOnCookDay: planned.isNotEmpty, scheduledOn: scheduled[card.pull[i].componentId]),
    };
    final thawItems = await atThawItemsForDish(db, dish, cookDay, components: mise);
    return CookDish(dish, mergeIngredientLines(raw), totalLeft: totalLeft, stepLines: [...raw, ...finishStepLines], card: card, finishes: finishes, batches: batches,
        // R7-U4: a dinner that was already cooked took its share of the jars: "only 4 g left, need 25 g" is not a shortage
        needQty: planned.any((e) => e.status == 'cooked') ? const {} : needQtyByComponent(dish),
        atThaw: atThawItemsNote(thawItems), atThawAr: atThawItemsNote(thawItems, arabic: true), needs: needs, scheduled: scheduled);
  }

  /// R8-U1: today's dinner of this dish was marked skipped or eaten out (and none is planned): finishing it asks first.
  Future<bool> hasAwayDinner(String dishId, {DateTime? now}) async {
    final day = dateOnly(now ?? DateTime.now());
    final rows = await (db.select(db.planEntries)
          ..where((t) => t.dishId.equals(dishId) & t.slot.equals('dinner') & t.day.equals(day) & t.deleted.equals(false)))
        .get();
    return rows.isNotEmpty && rows.every((e) => e.status == 'skipped' || e.status == 'eaten_out');
  }

  /// Writes one Rating per person, appends tweak notes to the dish, marks today's plan entry cooked.
  /// Returns true when today's planned dinner (this dish) was marked cooked.
  Future<bool> submitRatings(String dishId, Map<String, PersonVerdict> verdicts, {DateTime? now, bool markSkipped = false}) async {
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
                t.status.isNotIn(markSkipped ? const ['cooked'] : const ['cooked', 'skipped', 'eaten_out'])))
          .get();
      // R8-U1: the one "mark cooked" path (DishStatusService): status, jars, bag and the undo record, same as Today and Plan.
      // A dinner skipped or eaten out is left alone unless [markSkipped] (the screen asked first).
      final svc = DishStatusService(db);
      for (final e in todo) {
        await svc.setStatus(e.id, 'cooked', now: stamp);
        marked = true;
      }
      if (todo.isEmpty) await FreezerRepository(db).markUsedForCooked(dishId, day);
      await syncDishStatus(db, dishId);
    });
    return marked;
  }
}
