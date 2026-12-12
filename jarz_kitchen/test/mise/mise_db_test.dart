import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';

import 'fixtures.dart';

AppDatabase memDb() => AppDatabase.forTesting(NativeDatabase.memory());

void main() {
  late AppDatabase db;
  setUp(() => db = memDb());
  tearDown(() => db.close());

  group('prep list from the plan', () {
    test('assembly dinners bring component needs; plain dishes and cooked entries do not', () async {
      await addComponent(db, 'cmp-a', keeps: 14, yieldQty: 200);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 100, 'unit': 'g'}
      ]);
      await addAssemblyDish(db, 'plain', tags: [], comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 100}
      ]);
      await addEntry(db, 'e1', dayAt(0), 'asm');
      await addEntry(db, 'e2', dayAt(1), 'plain');
      await addEntry(db, 'e3', dayAt(2), 'asm', status: 'cooked');
      final l = await PrepRepository(db).computePrepList(fri);
      expect(l.batches.length, 1);
      expect(l.batches.single.needQty, closeTo(100, 1e-9));
    });

    test('cook once, eat twice adds a third on the cook day and shopping scales by 4/3', () async {
      await addComponent(db, 'cmp-a', keeps: 14, yieldQty: 200);
      await addAssemblyDish(db, 'soup', tags: ['assembly', 'reheat_ok'], comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 90}
      ]);
      await addEntry(db, 'e1', dayAt(1), 'soup');
      final entry = await (db.select(db.planEntries)..where((t) => t.id.equals('e1'))).getSingle();
      expect(await PlanRepository(db).cookOnceEatTwice(entry), isTrue);
      expect(await PlanRepository(db).cookOnceEatTwice(entry), isTrue); // idempotent
      final lunches = await (db.select(db.planEntries)..where((t) => t.slot.equals('lunch') & t.deleted.equals(false))).get();
      expect(lunches.length, 1);
      expect(lunches.single.note, reheatNote);
      expect(dayIndex(fri, lunches.single.day), 2);
      final l = await PrepRepository(db).computePrepList(fri);
      expect(l.batches.single.needQty, closeTo(120, 1e-9)); // 90 * 4/3
      await PlanRepository(db).removeReheat(entry);
      expect((await PrepRepository(db).computePrepList(fri)).batches.single.needQty, closeTo(90, 1e-9));
    });

    test('lunch slot taken by another dish is not overwritten', () async {
      await addAssemblyDish(db, 'soup', tags: ['assembly', 'reheat_ok']);
      await addAssemblyDish(db, 'other');
      await addEntry(db, 'e1', dayAt(1), 'soup');
      await addEntry(db, 'e2', dayAt(2), 'other', slot: 'lunch');
      final entry = await (db.select(db.planEntries)..where((t) => t.id.equals('e1'))).getSingle();
      expect(await PlanRepository(db).cookOnceEatTwice(entry), isFalse);
    });

    test('active stock covers needs; batches of this week sessions are ignored when rebuilding', () async {
      await addComponent(db, 'cmp-a', keeps: 14, yieldQty: 200);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 100}
      ]);
      await addEntry(db, 'e1', dayAt(2), 'asm');
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'old', componentId: 'cmp-a', name: 'a', madeOn: dayAt(-3), useBy: dayAt(9), qty: 200, qtyLeft: 150));
      final l = await PrepRepository(db).computePrepList(fri);
      expect(l.batches, isEmpty);
    });
  });

  group('session + ticking creates stock', () {
    test('friday session holds component tasks; ticking creates the batch once, un-ticking removes it', () async {
      await addComponent(db, 'cmp-a', keeps: 5, yieldQty: 200, prep: {'activeMin': 10, 'resource': 'hands', 'who': 'her', 'container': 'jar'});
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 100}
      ]);
      await addEntry(db, 'e1', dayAt(2), 'asm');
      final repo = PrepRepository(db);
      final built = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false);
      final key = 'component:cmp-cmp-a@friday';
      expect(built.result.tasks.any((t) => t.key == key), isTrue);
      expect(built.result.tasks.any((t) => t.key == 'component:cmp-labels'), isTrue);

      await repo.setDone(built.row, key, true);
      await repo.setDone(built.row, key, true);
      var rows = await db.select(db.prepBatches).get();
      expect(rows.length, 1);
      final b = rows.single;
      expect(b.status, 'active');
      expect(b.location, 'fridge');
      expect(b.qty, closeTo(115, 1e-9));
      expect(b.useBy.difference(b.madeOn).inDays, 5);
      expect(b.sessionId, built.row.id);

      // rebuilding does not count this week's own batches as stock
      final again = await repo.computePrepList(fri);
      expect(again.batches.length, 1);
      // but shopping does
      final shop = await repo.computePrepList(fri, ignoreOwnWeekBatches: false);
      expect(shop.batches, isEmpty);

      await repo.setDone(built.row, key, false);
      rows = await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false))).get();
      expect(rows, isEmpty);
    });

    test('the mid-week session only holds component batches and is built on the settings day', () async {
      await setSetting(db, midweekDaySettingKey, '${DateTime.wednesday}');
      await addComponent(db, 'cmp-h', keeps: 3, yieldQty: 100);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-h', 'qty': 50}
      ]);
      await addEntry(db, 'e1', dayAt(6), 'asm');
      final built = await PrepRepository(db).buildAndSave(weekStart: fri, kind: 'midweek', reminders: false);
      expect(dayIndex(fri, built.row.day), 5);
      expect(built.row.kind, 'midweek');
      expect(built.result.tasks.where((t) => t.dishId != 'component').toList(), isEmpty); // no shop walk
      expect(built.result.tasks.any((t) => t.key.startsWith('component:cmp-cmp-h@midweek')), isTrue);
    });
  });

  group('FIFO stock', () {
    PrepBatch pb(String id, double left, int useBy, {String status = 'active'}) => PrepBatch(
        id: id,
        updatedAt: DateTime(2026),
        deleted: false,
        componentId: 'c',
        name: 'c',
        madeOn: dayAt(0),
        useBy: dayAt(useBy),
        qty: 100,
        qtyLeft: left,
        unit: 'g',
        location: 'fridge',
        status: status);

    test('fifoConsume takes the oldest use-by first and skips expired / used', () {
      final r = fifoConsume([pb('new', 100, 8), pb('old', 30, 3), pb('dead', 50, 0), pb('used', 50, 5, status: 'used')], 50, dayAt(2));
      expect(r['old'], 0);
      expect(r['new'], closeTo(80, 1e-9));
      expect(r.containsKey('dead'), isFalse);
      expect(r.containsKey('used'), isFalse);
    });

    test('use-first picks batches due within two days', () {
      final l = useFirstBatches([pb('a', 10, 3), pb('b', 10, 5), pb('c', 0, 3)], dayAt(2));
      expect(l.map((b) => b.id), ['a']);
    });

    test('cooking an assembly dinner decrements the batches (setStatus hook and 4/3 for reheat)', () async {
      await addComponent(db, 'cmp-a', keeps: 14, yieldQty: 200);
      await addAssemblyDish(db, 'asm', tags: ['assembly', 'reheat_ok'], comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 90}
      ]);
      final future = dateOnly(DateTime.now()).add(const Duration(days: 30));
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'b1', componentId: 'cmp-a', name: 'a', madeOn: dateOnly(DateTime.now()), useBy: future, qty: 300, qtyLeft: 300));
      final today0 = dateOnly(DateTime.now());
      await addEntry(db, 'e1', today0, 'asm');
      await addEntry(db, 'e2', DateTime(today0.year, today0.month, today0.day + 1), 'asm', slot: 'lunch', note: reheatNote);
      await PlanRepository(db).setStatus('e1', 'cooked');
      var b = await (db.select(db.prepBatches)..where((t) => t.id.equals('b1'))).getSingle();
      expect(b.qtyLeft, closeTo(300 - 120, 1e-6));
      // marking cooked again does not decrement twice
      await PlanRepository(db).setStatus('e1', 'cooked');
      b = await (db.select(db.prepBatches)..where((t) => t.id.equals('b1'))).getSingle();
      expect(b.qtyLeft, closeTo(180, 1e-6));
    });
  });

  group('shopping through the repository', () {
    test('assembly dish: own lines + component batch lines, not the component lines twice', () async {
      await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-chk', nameEn: 'Chicken', category: 'poultry', defaultShop: const Value('chicken_shop')));
      await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-garlic', nameEn: 'Garlic', category: 'produce'));
      await addComponent(db, 'cmp-a', keeps: 14, yieldQty: 200, ingredients: [
        {'ingredientId': 'ing-garlic', 'name': 'Garlic', 'qty': 40, 'unit': 'g'}
      ]);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 200}
      ], ingredients: [
        {'ingredientId': 'ing-chk', 'name': 'Chicken', 'qty': 750, 'unit': 'g'}
      ]);
      await addEntry(db, 'e1', dayAt(0), 'asm');
      await ShopRepository(db).regenerate(fri);
      final items = await db.select(db.shoppingItems).get();
      final chk = items.singleWhere((i) => i.ingredientId == 'ing-chk');
      final garlic = items.singleWhere((i) => i.ingredientId == 'ing-garlic');
      expect(chk.qty, 750);
      // 200 g needed x 1.15 = 230 g batch of a 200 g recipe -> 1.15 x 40 g = 46 g -> rounded up
      expect(garlic.qty, greaterThanOrEqualTo(46));
      expect(garlic.qty, lessThanOrEqualTo(50));
    });

    test('a component already in stock is not bought again', () async {
      await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-garlic', nameEn: 'Garlic', category: 'produce'));
      await addComponent(db, 'cmp-a', keeps: 14, yieldQty: 200, ingredients: [
        {'ingredientId': 'ing-garlic', 'name': 'Garlic', 'qty': 40, 'unit': 'g'}
      ]);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-a', 'qty': 100}
      ]);
      await addEntry(db, 'e1', dayAt(1), 'asm');
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'b', componentId: 'cmp-a', name: 'a', madeOn: dayAt(-1), useBy: dayAt(10), qty: 200, qtyLeft: 200));
      await ShopRepository(db).regenerate(fri);
      expect(await db.select(db.shoppingItems).get(), isEmpty);
    });
  });

  group('house sauces in the drafter', () {
    test('draftWeek stores a house set and keeps an existing one', () async {
      await db.into(db.people).insert(PeopleCompanion.insert(id: 'him', name: 'Him'));
      await addComponent(db, 'cmp-s1', role: 'sauce');
      await addComponent(db, 'cmp-s2', role: 'dressing');
      await addComponent(db, 'cmp-p1', role: 'pickle');
      for (var i = 0; i < 4; i++) {
        await addAssemblyDish(db, 'a$i', comps: [
          {'role': 'sauce', 'componentId': 'cmp-s1'},
          {'role': 'pickle', 'componentId': 'cmp-p1'},
        ], protein: 'chicken');
      }
      await draftWeek(db, fri);
      final raw = await getSetting(db, 'plan.house.2026-12-04');
      expect(raw, isNotNull);
      expect(decodeStrings(raw), containsAll(['cmp-s1', 'cmp-p1']));
      await setSetting(db, 'plan.house.2026-12-04', jsonEncode(['cmp-s2']));
      await draftWeek(db, fri);
      expect(decodeStrings(await getSetting(db, 'plan.house.2026-12-04')), ['cmp-s2']);
    });
  });

  group('real seed', () {
    test('a sample week of seed dinners and breakfasts gives a sane prep list', () async {
      final dir = Directory('assets/seed');
      if (!dir.existsSync()) return; // not available in this checkout
      await seedIfEmpty(db, loader: (n) async {
        final f = File('assets/seed/$n');
        return f.existsSync() ? f.readAsStringSync() : null;
      });
      final dishes = await db.select(db.dishes).get();
      bool asm(Dish d) => decodeStrings(d.tagsJson).contains('assembly');
      final dinners = dishes.where((d) => d.mealType == 'dinner' && asm(d)).toList()..sort((a, b) => a.id.compareTo(b.id));
      final bfs = dishes.where((d) => d.mealType == 'breakfast' && asm(d) && decodeStrings(d.tagsJson).contains('breakfast_v2')).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      expect(dinners.length, greaterThan(7));
      expect(bfs.length, greaterThanOrEqualTo(2));
      // every component ref of the seed resolves, and yields are known
      final comps = {for (final c in await db.select(db.components).get()) c.id: c};
      for (final d in [...dinners, ...bfs]) {
        for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson)) {
          expect(comps.containsKey(r.componentId), isTrue, reason: '${d.id} -> ${r.componentId}');
        }
        ServiceCard.parse(d.serviceJson); // must parse
      }
      for (var i = 0; i < 7; i++) {
        await addEntry(db, 'd$i', dayAt(i), dinners[i * 3 % dinners.length].id);
        await addEntry(db, 'b$i', dayAt(i), bfs[i % 2].id, slot: 'breakfast');
      }
      final repo = PrepRepository(db);
      final list = await repo.computePrepList(fri);
      expect(list.batches, isNotEmpty);
      for (final b in list.batches) {
        expect(b.qty, greaterThan(0), reason: b.key);
        expect(b.scale, greaterThan(0), reason: b.key);
        expect(b.totalMin, greaterThan(0), reason: b.key);
      }
      for (final kind in sessionKinds) {
        final tasks = miseSessionTasks(list, kind);
        for (final t in tasks) {
          expect(t.task.minutes, greaterThanOrEqualTo(1), reason: t.key);
          if (t.task.kind == 'oven' || t.task.kind == 'burner') expect(t.task.who, 'him');
        }
        final r = scheduleSession(tasks, config: SchedulerConfig(shopWalkMin: kind == 'midweek' ? 0 : 30));
        expect(r.unscheduled, isEmpty, reason: kind);
        if (kind == 'midweek') expect(overrunOf(kind, r), greaterThanOrEqualTo(0));
      }
    });
  });
}
