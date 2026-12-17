// Server-first catalog: dish/component changes come from the backend (push_catalog.py); the bundled seed must never
// overwrite a row that is newer than the seed's catalog stamp, and a pulled server row must reach the UI providers.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/sync/row_mapping.dart';
import 'package:jarz_kitchen/core/sync/sync_service.dart';
import 'package:jarz_kitchen/features/library/library_repository.dart';

import '../sync/sync_test.dart' show FakeRemote;

final _stamp = DateTime.utc(2026, 12, 17, 20, 0, 0);

Map<String, String> _files({String name = 'Seed burger', String compName = 'Seed sauce', DateTime? stamp}) => {
      'people.json': jsonEncode([
        {'id': 'him', 'name': 'Him'},
        {'id': 'her', 'name': 'Her'},
      ]),
      'components.json': jsonEncode([
        {'id': 'cmp-1', 'name': compName, 'role': 'sauce'},
      ]),
      'dishes.json': jsonEncode([
        {'id': 'dish-1', 'name': name, 'mealType': 'dinner', 'status': 'active', 'source': 'sprint01'},
        {'id': 'dish-2', 'name': 'Second', 'mealType': 'dinner', 'status': 'active', 'source': 'sprint01'},
      ]),
      if (stamp != null) 'catalog_meta.json': jsonEncode({'stamp': stamp.toIso8601String()}),
    };

SeedLoader _loader(Map<String, String> f) => (n) async => f[n];

Map<String, dynamic> _remoteDish(String id, String name, DateTime at) => {
      'id': id,
      'household_id': 'hh',
      'updated_at': at.toIso8601String(),
      'deleted': false,
      'name': name,
      'meal_type': 'dinner',
      'heat': 1,
      'difficulty': 'easy',
      'status': 'active',
      'source': 'sprint01',
      'components_json': '[]',
      'ingredients_json': '[]',
      'steps_json': '[]',
      'prep_tasks_json': '[]',
      'freezer_json': '{}',
      'safety_json': '{}',
      'tags_json': '[]',
      'service_json': '{}',
    };

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('fresh install seeds every dish and component and stamps them with the catalog stamp', () async {
    await seedIfEmpty(db, loader: _loader(_files(stamp: _stamp)));
    final dishes = await db.select(db.dishes).get();
    expect(dishes.map((d) => d.id).toSet(), {'dish-1', 'dish-2'});
    expect((await db.select(db.components).getSingle()).name, 'Seed sauce');
    for (final d in dishes) {
      expect(d.updatedAt.toUtc(), _stamp);
    }
  });

  test('without a stamp the seeder behaves as before (rows get the current time)', () async {
    await seedIfEmpty(db, loader: _loader(_files()));
    final d = await (db.select(db.dishes)..where((t) => t.id.equals('dish-1'))).getSingle();
    expect(d.updatedAt.isAfter(DateTime.now().subtract(const Duration(minutes: 1))), isTrue);
  });

  test('a seed refresh keeps a dish and a component that are newer than the stamp (server edit)', () async {
    await seedIfEmpty(db, loader: _loader(_files(stamp: _stamp)));
    final later = _stamp.add(const Duration(hours: 3));
    await applyRemoteRows(db, 'dishes', [_remoteDish('dish-1', 'Server burger', later)]);
    await (db.update(db.components)..where((t) => t.id.equals('cmp-1'))).write(ComponentsCompanion(
        name: const Value('Server sauce'), updatedAt: Value(later)));
    // an app release ships an older seed with different content
    await reseedMissing(db, loader: _loader(_files(name: 'Bundled burger v2', compName: 'Bundled sauce v2', stamp: _stamp)));
    expect((await (db.select(db.dishes)..where((t) => t.id.equals('dish-1'))).getSingle()).name, 'Server burger');
    expect((await db.select(db.components).getSingle()).name, 'Server sauce');
  });

  test('a newer bundled seed still updates rows not changed since, and leaves rows changed after it', () async {
    await seedIfEmpty(db, loader: _loader(_files(stamp: _stamp)));
    final stamp2 = _stamp.add(const Duration(days: 2));
    // dish-2 was changed on the server after the new bundle was made; dish-1 untouched since the first push
    await applyRemoteRows(db, 'dishes', [_remoteDish('dish-2', 'Server second', stamp2.add(const Duration(hours: 1)))]);
    final f = _files(name: 'Seed burger v2', compName: 'Seed sauce v2', stamp: stamp2);
    await reseedMissing(db, loader: _loader(f));
    final byId = {for (final d in await db.select(db.dishes).get()) d.id: d};
    expect(byId['dish-1']!.name, 'Seed burger v2');
    expect(byId['dish-1']!.updatedAt.toUtc(), stamp2);
    expect(byId['dish-2']!.name, 'Server second');
    expect((await db.select(db.components).getSingle()).name, 'Seed sauce v2');
  });

  test('a row the user changed in the app after the stamp is not overwritten by the bundle either', () async {
    await seedIfEmpty(db, loader: _loader(_files(stamp: _stamp)));
    await (db.update(db.dishes)..where((t) => t.id.equals('dish-1'))).write(DishesCompanion(
        name: const Value('My own name'), updatedAt: Value(_stamp.add(const Duration(minutes: 5)))));
    await reseedMissing(db, loader: _loader(_files(name: 'Bundled again', stamp: _stamp)));
    expect((await (db.select(db.dishes)..where((t) => t.id.equals('dish-1'))).getSingle()).name, 'My own name');
  });

  test('SyncService pulls a newer server dish and the library provider shows it (no release needed)', () async {
    await seedIfEmpty(db, loader: _loader(_files(stamp: _stamp)));
    final remote = FakeRemote();
    (remote.data['dishes'] ??= {})['dish-1'] = _remoteDish('dish-1', 'Pushed from the server', _stamp.add(const Duration(hours: 1)));
    (remote.data['dishes'] ??= {})['dish-zz-sync-check'] =
        _remoteDish('dish-zz-sync-check', 'Sync check - new', _stamp.add(const Duration(hours: 1)))..['status'] = 'want_to_try';

    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    final sub = container.listen(dishesProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(dishesProvider.future);

    final report = await SyncService(db: db, remote: remote, householdId: 'hh').syncAll();
    expect(report.ok, isTrue, reason: report.errors.toString());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final names = {for (final d in container.read(dishesProvider).value ?? const <Dish>[]) d.id: d.name};
    expect(names['dish-1'], 'Pushed from the server');
    expect(names['dish-zz-sync-check'], 'Sync check - new');
    expect(names['dish-2'], 'Second');
    // the server's version is not overwritten by the push half of the sync
    expect(remote.data['dishes']!['dish-1']!['name'], 'Pushed from the server');
  });
}
