import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/library/library_repository.dart';
import 'package:jarz_kitchen/core/db/database.dart';

import '../planner/helpers.dart';

void main() {
  late AppDatabase db;
  late List<Dish> dishes;
  setUp(() async {
    db = memDb();
    await addDish(db, 'a', name: 'Lamb kofta', protein: 'lamb', difficulty: 'medium', active: 30);
    await addDish(db, 'b', name: 'Chicken shawarma', protein: 'chicken', active: 15, status: 'keep');
    await addDish(db, 'c', name: 'Shrimp bisque', protein: 'shrimp', active: 20, status: 'want_to_try');
    await addDish(db, 'd_drop', name: 'Dropped stew', protein: 'beef', active: 45, status: 'drop');
    dishes = await db.select(db.dishes).get();
  });
  tearDown(() => db.close());

  test('dropped dishes are hidden by default, shown on status=drop or search', () {
    expect(applyDishFilter(dishes, const DishFilter()).map((d) => d.id).toSet(), {'a', 'b', 'c'});
    expect(applyDishFilter(dishes, const DishFilter(status: 'drop')).map((d) => d.id), ['d_drop']);
    expect(applyDishFilter(dishes, const DishFilter(query: 'dropped')).map((d) => d.id), ['d_drop']);
  });

  test('search, protein, status, max active', () {
    expect(applyDishFilter(dishes, const DishFilter(query: 'kofta')).map((d) => d.id), ['a']);
    expect(applyDishFilter(dishes, const DishFilter(protein: 'chicken')).map((d) => d.id), ['b']);
    expect(applyDishFilter(dishes, const DishFilter(status: 'want_to_try')).map((d) => d.id), ['c']);
    expect(applyDishFilter(dishes, const DishFilter(maxActiveMin: 20)).map((d) => d.id).toSet(), {'b', 'c'});
    expect(applyDishFilter(dishes, const DishFilter(difficulty: 'medium')).map((d) => d.id), ['a']);
  });
  test('sort by rating and name; copyWith can clear', () {
    final r = applyDishFilter(dishes, const DishFilter(sort: DishSort.rating), ratings: {'c': 4.5, 'b': 3.0});
    expect(r.map((d) => d.id), ['c', 'b', 'a']);
    expect(applyDishFilter(dishes, const DishFilter()).map((d) => d.id), ['b', 'a', 'c']);
    final f = const DishFilter(protein: 'lamb').copyWith(protein: null);
    expect(f.protein, isNull);
  });
  test('repository: saveDish bumps updatedAt, duplicate, setStatus, delete', () async {
    final repo = LibraryRepository(db);
    final before = (await (db.select(db.dishes)..where((t) => t.id.equals('a'))).getSingle()).updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await repo.setStatus('a', 'keep');
    final a = await (db.select(db.dishes)..where((t) => t.id.equals('a'))).getSingle();
    expect(a.status, 'keep');
    expect(a.updatedAt.isAfter(before), isTrue);
    final id = await repo.duplicate(a);
    final copy = await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingle();
    expect(copy.name, 'Lamb kofta (copy)');
    await repo.deleteDish(id);
    expect((await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingle()).deleted, isTrue);
  });
}
