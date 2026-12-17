import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';

Map<String, String> _files() => {
      'people.json': jsonEncode([
        {'id': 'him', 'name': 'Him', 'heightCm': 182, 'kcalMin': 2000, 'portionFactor': 2.0, 'exclusions': ['x'], 'ttcSafety': false},
        {'id': 'her', 'name': 'Her', 'ttcSafety': true, 'updatedAt': '2026-09-15T10:00:00.000'},
      ]),
      'ingredients.json': jsonEncode([
        {'id': 'ing-a', 'nameEn': 'Chicken', 'nameAr': 'فراخ', 'category': 'poultry', 'kcal100': 165, 'flags': ['f1']},
      ]),
      'dishes.json': jsonEncode([
        {
          'id': 'dish-1',
          'name': 'Shish tawook',
          'mealType': 'dinner',
          'heat': 3,
          'ingredients': [
            {'ingredientId': 'ing-a', 'name': 'Chicken', 'qty': 750, 'unit': 'g'}
          ],
          'steps': [
            {'text': 'Grill', 'minutes': 8}
          ],
          'freezer': {'freezable': true},
          'tags': ['grill'],
        },
        {'name': 'no id is skipped', 'mealType': 'dinner'},
      ]),
      'exercises.json': '',
      'programs.json': jsonEncode([
        {'id': 'prog-1', 'name': 'Home A', 'mode': 'home', 'days': []}
      ]),
    };

SeedLoader _loader(Map<String, String> f) => (name) async => f[name];

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('seeds all present files and maps keys', () async {
    await seedIfEmpty(db, loader: _loader(_files()));
    final people = await db.select(db.people).get();
    expect(people.length, 2);
    final him = people.firstWhere((p) => p.id == 'him');
    expect(him.heightCm, 182.0);
    expect(him.portionFactor, 2.0);
    expect(decodeStrings(him.exclusionsJson), ['x']);
    expect(people.firstWhere((p) => p.id == 'her').ttcSafety, isTrue);

    final ing = await db.select(db.ingredients).getSingle();
    expect(ing.nameAr, 'فراخ');
    expect(ing.kcal100, 165.0);
    expect(ing.unit, 'g'); // default
    expect(decodeStrings(ing.flagsJson), ['f1']);

    final dish = await db.select(db.dishes).getSingle();
    expect(dish.heat, 3);
    expect(dish.status, 'active'); // default
    expect(decodeList(dish.ingredientsJson, IngredientLine.fromJson).single.qty, 750);
    expect(decodeList(dish.stepsJson, CookStep.fromJson).single.minutes, 8);
    expect(dish.freezerJson, contains('freezable'));
    expect(decodeStrings(dish.tagsJson), ['grill']);

    expect((await db.select(db.programs).getSingle()).daysJson, '[]');
    expect(await db.select(db.exercises).get(), isEmpty);
  });

  test('seedIfEmpty does nothing when people exist', () async {
    await seedIfEmpty(db, loader: _loader(_files()));
    await (db.delete(db.dishes)).go();
    await seedIfEmpty(db, loader: _loader(_files()));
    expect(await db.select(db.dishes).get(), isEmpty);
  });

  test('missing files are skipped', () async {
    await seedIfEmpty(db, loader: (_) async => null);
    expect(await db.select(db.people).get(), isEmpty);
  });

  test('reseedMissing adds only new ids and keeps user edits', () async {
    await seedIfEmpty(db, loader: _loader(_files()));
    await (db.update(db.dishes)).write(DishesCompanion(name: Value('Edited')));
    final f = _files();
    f['dishes.json'] = jsonEncode([
      {'id': 'dish-1', 'name': 'Overwrite?', 'mealType': 'dinner'},
      {'id': 'dish-2', 'name': 'New one', 'mealType': 'dinner'},
    ]);
    await reseedMissing(db, loader: _loader(f));
    final dishes = await db.select(db.dishes).get();
    expect(dishes.map((d) => d.id).toSet(), {'dish-1', 'dish-2'});
    expect(dishes.firstWhere((d) => d.id == 'dish-1').name, 'Edited');
  });

  test('3-tier catalog upgrade drops unedited removed dishes and promotes unedited library_v5 dishes while keeping user keep/edits', () async {
    final oldFiles = {
      'people.json': _files()['people.json']!,
      'dishes.json': jsonEncode([
        {'id': 'd-drop-me', 'name': 'Complex kebab', 'mealType': 'dinner', 'status': 'want_to_try', 'source': 'library_v5'},
        {'id': 'd-keep-override', 'name': 'User kept dish', 'mealType': 'dinner', 'status': 'keep', 'source': 'library_v5'},
        {'id': 'd-promote', 'name': 'Tagliata', 'mealType': 'dinner', 'status': 'want_to_try', 'source': 'library_v5'},
        {'id': 'd-edited-drop', 'name': 'Edited dish', 'mealType': 'dinner', 'status': 'active', 'source': 'sprint01', 'service': {'userEdited': true}},
      ]),
    };
    await seedIfEmpty(db, loader: _loader(oldFiles));
    // Simulate a device upgrading from before seed.catalog.3tier.v1 existed
    await (db.delete(db.settings)..where((s) => s.key.equals('seed.catalog.3tier.v1'))).go();

    final newFiles = {
      'people.json': _files()['people.json']!,
      'dishes.json': jsonEncode([
        {'id': 'd-drop-me', 'name': 'Complex kebab', 'mealType': 'dinner', 'status': 'drop', 'source': 'library_v5'},
        {'id': 'd-keep-override', 'name': 'User kept dish', 'mealType': 'dinner', 'status': 'drop', 'source': 'library_v5'},
        {'id': 'd-promote', 'name': 'Tagliata', 'mealType': 'dinner', 'status': 'active', 'source': 'sprint01', 'nameAr': 'تاجلياتا'},
        {'id': 'd-edited-drop', 'name': 'Edited dish', 'mealType': 'dinner', 'status': 'drop', 'source': 'sprint01'},
        {'id': 'd-new', 'name': 'Short ribs', 'mealType': 'dinner', 'status': 'active', 'source': 'sprint01', 'nameAr': 'ضلوع'},
      ]),
    };
    await reseedMissing(db, loader: _loader(newFiles));
    final byId = {for (final d in await db.select(db.dishes).get()) d.id: d};
    expect(byId['d-drop-me']!.status, 'drop');
    expect(byId['d-keep-override']!.status, 'keep');
    expect(byId['d-promote']!.status, 'active');
    expect(byId['d-promote']!.source, 'sprint01');
    expect(byId['d-promote']!.nameAr, 'تاجلياتا');
    expect(byId['d-edited-drop']!.status, 'active');
    expect(byId['d-new']!.status, 'active');
  });

  Map<String, String> dishFiles(List<Map<String, dynamic>> dishes) =>
      {'people.json': _files()['people.json']!, 'dishes.json': jsonEncode(dishes)};

  test('v1 drop sets updatedAt and never drops dishes in a plan, freezer or ratings', () async {
    Map<String, dynamic> d(String id, String status) => {'id': id, 'name': id, 'mealType': 'dinner', 'status': status, 'source': 'library_v5'};
    final old = dishFiles([d('p', 'want_to_try'), d('plan', 'want_to_try'), d('bag', 'want_to_try'), d('rated', 'want_to_try')]);
    final nu = dishFiles([d('p', 'drop'), d('plan', 'drop'), d('bag', 'drop'), d('rated', 'drop')]);
    await seedIfEmpty(db, loader: _loader(old));
    await (db.delete(db.settings)..where((s) => s.key.equals('seed.catalog.3tier.v1'))).go();
    final before = DateTime.now().subtract(const Duration(seconds: 1));
    final future = DateTime.now().add(const Duration(days: 2));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'pe1', day: DateTime(future.year, future.month, future.day), slot: 'dinner', dishId: const Value('plan')));
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'fb1', label: 'bag', packedOn: DateTime.now(), dishId: const Value('bag')));
    await db.into(db.ratings).insert(RatingsCompanion.insert(id: 'r1', dishId: 'rated', person: 'him', day: DateTime.now(), verdict: 'keep'));
    await reseedMissing(db, loader: _loader(nu));
    final byId = {for (final x in await db.select(db.dishes).get()) x.id: x};
    expect(byId['p']!.status, 'drop');
    expect(byId['p']!.updatedAt.isAfter(before), isTrue);
    expect(byId['plan']!.status, 'want_to_try');
    expect(byId['bag']!.status, 'want_to_try');
    expect(byId['rated']!.status, 'want_to_try');
  });

  test('v2 pass rescues seed-dropped dishes to want_to_try, keeps keep/edited/own drops', () async {
    Map<String, dynamic> d(String id, String status, {Map<String, dynamic>? service, String name = 'x'}) =>
        {'id': id, 'name': name, 'mealType': 'dinner', 'status': status, 'source': 'library_v5', if (service != null) 'service': service};
    final old = dishFiles([
      d('dish-lib-main-063', 'want_to_try'),
      d('dish-lib-main-051', 'want_to_try'),
      d('dish-lib-main-025', 'want_to_try'),
      d('dish-lib-main-043', 'want_to_try', service: {'userEdited': true}),
      d('dish-lib-main-088', 'want_to_try'),
      d('other', 'want_to_try'),
      {...d('dish-chicken-burrito-bowl', 'want_to_try', name: 'Mine'), 'source': 'manual'},
    ]);
    final nu = dishFiles([
      d('dish-lib-main-063', 'want_to_try', name: 'Rescued v2'),
      d('dish-lib-main-051', 'want_to_try'),
      d('dish-lib-main-025', 'want_to_try'),
      d('dish-lib-main-043', 'want_to_try'),
      d('dish-lib-main-088', 'want_to_try'),
      d('other', 'want_to_try'),
      {...d('dish-chicken-burrito-bowl', 'want_to_try', name: 'Seed overwrite'), 'source': 'manual'},
    ]);
    await seedIfEmpty(db, loader: _loader(old));
    await (db.delete(db.settings)..where((s) => s.key.equals('seed.catalog.3tier.v2'))).go();
    Future<void> setStatus(String id, String st) =>
        (db.update(db.dishes)..where((t) => t.id.equals(id))).write(DishesCompanion(status: Value(st)));
    await setStatus('dish-lib-main-063', 'drop'); // seed drop (recorded)
    await setStatus('dish-lib-main-051', 'keep'); // user keep
    await setStatus('dish-lib-main-025', 'drop'); // user's own drop (not recorded)
    await setStatus('dish-lib-main-043', 'drop'); // edited
    await setStatus('other', 'drop'); // not in v2 list
    await setStatus('dish-chicken-burrito-bowl', 'drop');
    await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: 'seed.catalog.autodropped', value: jsonEncode(['dish-lib-main-063', 'dish-lib-main-088', 'dish-chicken-burrito-bowl'])));
    await reseedMissing(db, loader: _loader(nu));
    final byId = {for (final x in await db.select(db.dishes).get()) x.id: x};
    expect(byId['dish-lib-main-063']!.status, 'want_to_try');
    expect(byId['dish-lib-main-063']!.name, 'Rescued v2');
    expect(byId['dish-lib-main-051']!.status, 'keep');
    expect(byId['dish-lib-main-025']!.status, 'drop');
    expect(byId['dish-lib-main-043']!.status, 'drop');
    expect(byId['other']!.status, 'drop');
    expect(byId['dish-chicken-burrito-bowl']!.status, 'want_to_try');
    expect(byId['dish-chicken-burrito-bowl']!.name, 'Mine');
    final key = await (db.select(db.settings)..where((s) => s.key.equals('seed.catalog.3tier.v2'))).getSingle();
    expect(key.value, '1');
  });

  test('v4 pass drops koobideh and Aleppo kebab unless in use, refreshes shakshuka cup', () async {
    Map<String, dynamic> d(String id, String status, {String name = 'x'}) =>
        {'id': id, 'name': name, 'mealType': 'dinner', 'status': status, 'source': 'sprint01'};
    final old = dishFiles([
      d('dish-scout-kabab-koobideh', 'want_to_try'),
      d('dish-lib-main-004', 'want_to_try'),
      d('dish-bf-shakshuka-cup', 'want_to_try', name: 'Old cup'),
      d('other', 'want_to_try'),
    ]);
    final nu = dishFiles([
      d('dish-scout-kabab-koobideh', 'drop'),
      d('dish-lib-main-004', 'drop'),
      d('dish-bf-shakshuka-cup', 'want_to_try', name: 'Cheese cup'),
      d('other', 'want_to_try'),
      d('dish-c-beef-burger', 'active', name: 'Burger'),
    ]);
    await seedIfEmpty(db, loader: _loader(old));
    await (db.delete(db.settings)..where((s) => s.key.equals('seed.catalog.3tier.v4'))).go();
    final future = DateTime.now().add(const Duration(days: 2));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'pe9', day: DateTime(future.year, future.month, future.day), slot: 'dinner', dishId: const Value('dish-lib-main-004')));
    await reseedMissing(db, loader: _loader(nu));
    final byId = {for (final x in await db.select(db.dishes).get()) x.id: x};
    expect(byId['dish-scout-kabab-koobideh']!.status, 'drop');
    expect(byId['dish-lib-main-004']!.status, 'want_to_try'); // in a future plan
    expect(byId['dish-bf-shakshuka-cup']!.name, 'Cheese cup');
    final key = await (db.select(db.settings)..where((s) => s.key.equals('seed.catalog.3tier.v4'))).getSingle();
    expect(key.value, '1');
  });
}
