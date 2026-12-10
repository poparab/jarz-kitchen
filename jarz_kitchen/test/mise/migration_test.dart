import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';

const _v1Components = '''
CREATE TABLE components (
  id TEXT NOT NULL PRIMARY KEY,
  updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  deleted INTEGER NOT NULL DEFAULT 0,
  name TEXT NOT NULL,
  name_ar TEXT NULL,
  role TEXT NOT NULL,
  ingredients_json TEXT NOT NULL DEFAULT '[]',
  steps_json TEXT NOT NULL DEFAULT '[]',
  keeps_days INTEGER NULL,
  freezable INTEGER NOT NULL DEFAULT 0,
  heat INTEGER NOT NULL DEFAULT 0,
  notes TEXT NULL
)''';

const _v1Dishes = '''
CREATE TABLE dishes (
  id TEXT NOT NULL PRIMARY KEY,
  updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  deleted INTEGER NOT NULL DEFAULT 0,
  name TEXT NOT NULL,
  name_ar TEXT NULL,
  meal_type TEXT NOT NULL,
  protein_type TEXT NULL,
  tradition TEXT NULL,
  heat INTEGER NOT NULL DEFAULT 1,
  difficulty TEXT NOT NULL DEFAULT 'easy',
  active_min INTEGER NULL,
  total_min INTEGER NULL,
  status TEXT NOT NULL DEFAULT 'active',
  source TEXT NOT NULL DEFAULT 'manual',
  source_url TEXT NULL,
  equipment TEXT NULL,
  summary TEXT NULL,
  components_json TEXT NOT NULL DEFAULT '[]',
  ingredients_json TEXT NOT NULL DEFAULT '[]',
  steps_json TEXT NOT NULL DEFAULT '[]',
  prep_tasks_json TEXT NOT NULL DEFAULT '[]',
  freezer_json TEXT NOT NULL DEFAULT '{}',
  safety_json TEXT NOT NULL DEFAULT '{}',
  split_note TEXT NULL,
  carb_side TEXT NULL,
  kcal_per_portion REAL NULL,
  protein_per_portion REAL NULL,
  carbs_per_portion REAL NULL,
  fiber_per_portion REAL NULL,
  cost_note TEXT NULL,
  photo_url TEXT NULL,
  tags_json TEXT NOT NULL DEFAULT '[]',
  tweak_notes TEXT NULL
)''';

void main() {
  test('schema version is 2', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    expect(db.schemaVersion, 2);
    await db.close();
  });

  test('v1 database upgrades in place: rows kept, new columns default, prep_batches usable', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      raw.execute(_v1Components);
      raw.execute(_v1Dishes);
      raw.execute("INSERT INTO components (id, name, role, keeps_days, freezable) VALUES ('cmp-old', 'Old sauce', 'sauce', 5, 1)");
      raw.execute("INSERT INTO dishes (id, name, meal_type, status, tags_json) VALUES ('dish-old', 'Old dish', 'dinner', 'keep', '[\"grill\"]')");
      raw.execute('PRAGMA user_version = 1');
    }));
    final c = await (db.select(db.components)..where((t) => t.id.equals('cmp-old'))).getSingle();
    expect(c.name, 'Old sauce');
    expect(c.keepsDays, 5);
    expect(c.freezable, isTrue);
    expect(c.freezerDays, isNull);
    expect(c.yieldQty, isNull);
    expect(c.finishJson, '[]');
    expect(c.prepJson, '{}');
    final d = await (db.select(db.dishes)..where((t) => t.id.equals('dish-old'))).getSingle();
    expect(d.status, 'keep'); // user data untouched
    expect(d.serviceJson, '{}');
    expect(ServiceCard.parse(d.serviceJson).isEmpty, isTrue);

    await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
        id: 'b1', componentId: 'cmp-old', name: 'Old sauce', madeOn: DateTime(2026, 12, 4), useBy: DateTime(2026, 12, 9), qty: 200, qtyLeft: 200));
    final b = await db.select(db.prepBatches).getSingle();
    expect(b.status, 'active');
    expect(b.location, 'fridge');
    expect(b.unit, 'g');
    expect(b.deleted, isFalse);
    // new component columns can be written after the upgrade
    await (db.update(db.components)..where((t) => t.id.equals('cmp-old'))).write(const ComponentsCompanion(yieldQty: Value(300), yieldUnit: Value('ml')));
    expect((await db.select(db.components).getSingle()).yieldQty, 300);
    await db.close();
  });

  // Seen live on the web build (10 Dec 2026): a database that reached v2 without the v2 columns
  // rejected every new seed row. Opening it must add whatever is missing, for both a stored
  // version of 2 (beforeOpen path) and a lost version of 0 (onCreate over existing tables).
  for (final storedVersion in [2, 0]) {
    test('v1 tables with stored user_version $storedVersion heal on open', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
        raw.execute(_v1Components);
        raw.execute(_v1Dishes);
        raw.execute("INSERT INTO components (id, name, role) VALUES ('cmp-old', 'Old sauce', 'sauce')");
        raw.execute('PRAGMA user_version = $storedVersion');
      }));
      await db.into(db.components).insertOnConflictUpdate(ComponentsCompanion.insert(
          id: 'cmp-new', name: 'New dressing', role: 'dressing', freezerDays: const Value(30), yieldQty: const Value(400)));
      final rows = await db.select(db.components).get();
      expect(rows.map((r) => r.id), containsAll(['cmp-old', 'cmp-new']));
      expect(rows.firstWhere((r) => r.id == 'cmp-new').yieldQty, 400);
      expect((await db.customSelect('PRAGMA table_info("dishes")').get()).map((r) => r.read<String>('name')), contains('service_json'));
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'b1', componentId: 'cmp-new', name: 'New dressing', madeOn: DateTime(2026, 12, 4), useBy: DateTime(2026, 12, 11), qty: 400, qtyLeft: 400));
      expect(await db.select(db.prepBatches).get(), hasLength(1));
      await db.close();
    });
  }

  test('healSchema adds columns dropped after open and is a no-op on a complete schema', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.healSchema(); // complete schema: nothing to do, no error
    await db.customStatement('ALTER TABLE components DROP COLUMN freezer_days');
    await db.customStatement('DROP TABLE prep_batches');
    await db.healSchema();
    await db.into(db.components).insert(ComponentsCompanion.insert(id: 'c', name: 'C', role: 'sauce', freezerDays: const Value(10)));
    expect((await db.select(db.components).getSingle()).freezerDays, 10);
    expect(await db.select(db.prepBatches).get(), isEmpty);
    await db.close();
  });

  test('prep_batches is a synced table', () {
    expect(AppDatabase.syncedTables, contains('prep_batches'));
  });

  test('seed refresh reaches breakfast_v2 dishes first seeded with source manual', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    String files(int kcal) => jsonEncode([
          {'id': 'dish-bf-x', 'name': 'Burrito', 'mealType': 'breakfast', 'source': 'manual', 'kcalPerPortion': kcal}
        ]);
    Future<String?> v1(String n) async => n == 'dishes.json' ? files(600) : (n == 'people.json' ? jsonEncode([{'id': 'him', 'name': 'Him'}]) : null);
    Future<String?> v2(String n) async => n == 'dishes.json' ? files(560) : (n == 'people.json' ? jsonEncode([{'id': 'him', 'name': 'Him'}]) : null);
    await seedIfEmpty(db, loader: v1);
    await (db.update(db.dishes)..where((t) => t.id.equals('dish-bf-x'))).write(const DishesCompanion(status: Value('keep')));
    await reseedMissing(db, loader: v2);
    final d = await db.select(db.dishes).getSingle();
    expect(d.kcalPerPortion, 560);
    expect(d.status, 'keep'); // the user's verdict stays
    await db.close();
  });

  group('seed refresh', () {
    Map<String, String> files({String sauceName = 'Sauce', Map<String, dynamic>? extra}) => {
          'people.json': jsonEncode([
            {'id': 'him', 'name': 'Him'}
          ]),
          'components.json': jsonEncode([
            {'id': 'cmp-1', 'name': sauceName, 'role': 'sauce', ...?extra}
          ]),
          'dishes.json': jsonEncode([
            {'id': 'dish-s', 'name': 'Sprint dish', 'mealType': 'dinner', 'source': 'sprint01', if (extra != null) 'service': {'activeMin': 12}},
            {'id': 'dish-m', 'name': 'Mine', 'mealType': 'dinner', 'source': 'manual', if (extra != null) 'service': {'activeMin': 12}},
          ]),
        };
    SeedLoader loader(Map<String, String> f) => (n) async => f[n];

    test('changed seed files update seeded components and sprint dishes, never user dishes or status', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await seedIfEmpty(db, loader: loader(files()));
      await (db.update(db.dishes)..where((t) => t.id.equals('dish-s'))).write(const DishesCompanion(status: Value('keep')));
      // same files again: nothing changes
      await reseedMissing(db, loader: loader(files()));
      expect((await (db.select(db.components)).getSingle()).yieldQty, isNull);

      final f = files(sauceName: 'Sauce v2', extra: {
        'yieldQty': 250,
        'yieldUnit': 'pc',
        'freezerDays': 90,
        'finish': [
          {'name': 'Parsley', 'qty': 15, 'unit': 'g'}
        ],
        'prep': {'activeMin': 9, 'resource': 'burner'},
        'steps': [
          {'text': 'Stir', 'textAr': 'قلّب'},
          'Legacy string step'
        ],
      });
      await reseedMissing(db, loader: loader(f));
      final c = await db.select(db.components).getSingle();
      expect(c.name, 'Sauce v2');
      expect(c.yieldQty, 250);
      expect(c.yieldUnit, 'pc');
      expect(c.freezerDays, 90);
      expect(decodeList(c.finishJson, IngredientLine.fromJson).single.qty, 15);
      expect(ComponentPrep.parse(c.prepJson).resource, 'burner');
      expect(decodeBiTexts(c.stepsJson).map((s) => s.text), ['Stir', 'Legacy string step']);
      final sprint = await (db.select(db.dishes)..where((t) => t.id.equals('dish-s'))).getSingle();
      expect(ServiceCard.parse(sprint.serviceJson).activeMin, 12);
      expect(sprint.status, 'keep'); // user's rating-driven status kept
      final mine = await (db.select(db.dishes)..where((t) => t.id.equals('dish-m'))).getSingle();
      expect(ServiceCard.parse(mine.serviceJson).isEmpty, isTrue);
      await db.close();
    });
  });
}
