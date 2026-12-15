// Library repository + providers (dishes, components, ingredients, ratings, people).
import 'dart:convert';

import 'package:drift/drift.dart' hide Component;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';

final dishesProvider = StreamProvider<List<Dish>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.dishes)
        ..where((t) => t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch();
});

final dishProvider = Provider.family<Dish?, String>((ref, id) {
  final list = ref.watch(dishesProvider).value;
  if (list == null) return null;
  for (final d in list) {
    if (d.id == id) return d;
  }
  return null;
});

final componentsProvider = StreamProvider<List<Component>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.components)
        ..where((t) => t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch();
});

final ingredientsProvider = StreamProvider<List<Ingredient>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.ingredients)
        ..where((t) => t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.nameEn)]))
      .watch();
});

final substitutionsProvider = StreamProvider<List<Substitution>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.substitutions)..where((t) => t.deleted.equals(false))).watch();
});

final peopleProvider = StreamProvider<List<Person>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.people)..where((t) => t.deleted.equals(false))).watch();
});

final allRatingsProvider = StreamProvider<List<Rating>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.ratings)
        ..where((t) => t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.desc(t.day)]))
      .watch();
});

/// ingredient id -> Arabic name, for screens that show an ingredient line in Arabic.
final ingredientNamesArProvider = Provider<Map<String, String>>((ref) =>
    {for (final i in ref.watch(ingredientsProvider).value ?? const <Ingredient>[]) if ((i.nameAr ?? '').isNotEmpty) i.id: i.nameAr!});

/// Maps for rule checks.
final ingredientMapProvider = Provider<Map<String, Ingredient>>((ref) =>
    {for (final i in ref.watch(ingredientsProvider).value ?? const <Ingredient>[]) i.id: i});
final componentMapProvider = Provider<Map<String, Component>>((ref) =>
    {for (final c in ref.watch(componentsProvider).value ?? const <Component>[]) c.id: c});

/// One rating as a score out of 5: its stars, else its verdict (keep 4, tweak 3, drop 1). Coach and the Library use this
/// one rule, so a dish Coach scores 3.5 is never "unrated" in the Library (R6-P3).
double ratingScore(Rating r) => r.stars?.toDouble() ?? const {'keep': 4.0, 'tweak': 3.0, 'drop': 1.0}[r.verdict] ?? 3.0;

/// Average score per dish id (both people), absent when the dish has no rating at all.
final avgRatingProvider = Provider<Map<String, double>>((ref) {
  final sums = <String, List<double>>{};
  for (final r in ref.watch(allRatingsProvider).value ?? const <Rating>[]) {
    if (!r.deleted) (sums[r.dishId] ??= []).add(ratingScore(r));
  }
  return {for (final e in sums.entries) e.key: e.value.reduce((a, b) => a + b) / e.value.length};
});

/// Last cooked/rated day per dish id.
final lastCookedProvider = StreamProvider<Map<String, DateTime>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.planEntries)
        ..where((t) => t.deleted.equals(false) & t.status.equals('cooked')))
      .watch()
      .map((rows) {
    final m = <String, DateTime>{};
    for (final r in rows) {
      final id = r.dishId;
      if (id == null) continue;
      if (m[id] == null || r.day.isAfter(m[id]!)) m[id] = r.day;
    }
    return m;
  });
});

class LibraryRepository {
  final AppDatabase db;
  LibraryRepository(this.db);

  /// Insert or update a dish; always bumps updatedAt.
  Future<void> saveDish(DishesCompanion c) async {
    await db.into(db.dishes).insertOnConflictUpdate(c.copyWith(updatedAt: Value(DateTime.now())));
  }

  Future<void> setStatus(String dishId, String status) async {
    await (db.update(db.dishes)..where((t) => t.id.equals(dishId)))
        .write(DishesCompanion(status: Value(status), updatedAt: Value(DateTime.now())));
  }

  Future<void> deleteDish(String dishId) async {
    await (db.update(db.dishes)..where((t) => t.id.equals(dishId)))
        .write(DishesCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())));
  }

  /// Brings a deleted dish back (the Undo of a delete).
  Future<void> undeleteDish(String dishId) async {
    await (db.update(db.dishes)..where((t) => t.id.equals(dishId)))
        .write(DishesCompanion(deleted: const Value(false), updatedAt: Value(DateTime.now())));
  }

  /// Copy a dish under a new id; returns the new id.
  Future<String> duplicate(Dish d) async {
    final id = newId();
    await db.into(db.dishes).insert(DishesCompanion.insert(
          id: id,
          name: '${d.name} (copy)',
          mealType: d.mealType,
          nameAr: Value(d.nameAr),
          proteinType: Value(d.proteinType),
          tradition: Value(d.tradition),
          heat: Value(d.heat),
          difficulty: Value(d.difficulty),
          activeMin: Value(d.activeMin),
          totalMin: Value(d.totalMin),
          status: const Value('active'),
          source: const Value('manual'),
          equipment: Value(d.equipment),
          summary: Value(d.summary),
          componentsJson: Value(d.componentsJson),
          ingredientsJson: Value(d.ingredientsJson),
          stepsJson: Value(d.stepsJson),
          prepTasksJson: Value(d.prepTasksJson),
          freezerJson: Value(d.freezerJson),
          safetyJson: Value(d.safetyJson),
          splitNote: Value(d.splitNote),
          carbSide: Value(d.carbSide),
          kcalPerPortion: Value(d.kcalPerPortion),
          proteinPerPortion: Value(d.proteinPerPortion),
          carbsPerPortion: Value(d.carbsPerPortion),
          fiberPerPortion: Value(d.fiberPerPortion),
          tagsJson: Value(d.tagsJson),
          updatedAt: Value(DateTime.now()),
        ));
    return id;
  }

  Future<void> saveComponent(ComponentsCompanion c) async {
    await db.into(db.components).insertOnConflictUpdate(c.copyWith(updatedAt: Value(DateTime.now())));
  }
}

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) => LibraryRepository(ref.watch(dbProvider)));

// ---------------------------------------------------------------------------
// Library filters (pure, tested)
// ---------------------------------------------------------------------------

enum DishSort { rating, recent, name }

class DishFilter {
  final String query;
  final String? mealType;
  final String? protein;
  final String? tradition;
  final int? heat; // exact
  final String? difficulty;
  final String? status;
  final int? maxActiveMin;
  final DishSort sort;
  const DishFilter({
    this.query = '',
    this.mealType,
    this.protein,
    this.tradition,
    this.heat,
    this.difficulty,
    this.status,
    this.maxActiveMin,
    this.sort = DishSort.name,
  });

  DishFilter copyWith({
    String? query,
    Object? mealType = _keep,
    Object? protein = _keep,
    Object? tradition = _keep,
    Object? heat = _keep,
    Object? difficulty = _keep,
    Object? status = _keep,
    Object? maxActiveMin = _keep,
    DishSort? sort,
  }) =>
      DishFilter(
        query: query ?? this.query,
        mealType: identical(mealType, _keep) ? this.mealType : mealType as String?,
        protein: identical(protein, _keep) ? this.protein : protein as String?,
        tradition: identical(tradition, _keep) ? this.tradition : tradition as String?,
        heat: identical(heat, _keep) ? this.heat : heat as int?,
        difficulty: identical(difficulty, _keep) ? this.difficulty : difficulty as String?,
        status: identical(status, _keep) ? this.status : status as String?,
        maxActiveMin: identical(maxActiveMin, _keep) ? this.maxActiveMin : maxActiveMin as int?,
        sort: sort ?? this.sort,
      );

  bool get hasFilters =>
      mealType != null || protein != null || tradition != null || heat != null || difficulty != null || status != null || maxActiveMin != null;
}

const _keep = Object();

List<Dish> applyDishFilter(List<Dish> dishes, DishFilter f,
    {Map<String, double> ratings = const {}, Map<String, DateTime> lastCooked = const {}}) {
  final q = f.query.trim().toLowerCase();
  final out = dishes.where((d) {
    if (q.isNotEmpty) {
      final hay = '${d.name} ${d.nameAr ?? ''} ${d.tradition ?? ''} ${d.proteinType ?? ''} ${d.tagsJson}'.toLowerCase();
      if (!hay.contains(q)) return false;
    }
    if (f.mealType != null && d.mealType != f.mealType) return false;
    if (f.protein != null && d.proteinType != f.protein) return false;
    if (f.tradition != null && d.tradition != f.tradition) return false;
    if (f.heat != null && d.heat != f.heat) return false;
    if (f.difficulty != null && d.difficulty != f.difficulty) return false;
    if (f.status != null) {
      if (d.status != f.status) return false;
    } else if (q.isEmpty && d.status == 'drop') {
      return false;
    }
    if (f.maxActiveMin != null && (d.activeMin ?? 0) > f.maxActiveMin!) return false;
    return true;
  }).toList();
  switch (f.sort) {
    case DishSort.name:
      out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    case DishSort.rating:
      out.sort((a, b) {
        final c = (ratings[b.id] ?? -1).compareTo(ratings[a.id] ?? -1);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    case DishSort.recent:
      out.sort((a, b) {
        final da = lastCooked[a.id] ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dbb = lastCooked[b.id] ?? DateTime.fromMillisecondsSinceEpoch(0);
        final c = dbb.compareTo(da);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
  }
  return out;
}

String prettyJson(Object? o) => const JsonEncoder.withIndent('  ').convert(o);
