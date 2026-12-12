// Marinades with a time window and acid marinades go on at thaw (bug 4, follow-ups A and B).
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/prep/at_thaw_repo.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';

import '../mise/fixtures.dart';

const marinate = PrepTask(
    id: 'marinate', title: 'Cube the chicken and marinate (fridge, up to 48 h)', who: 'him', minutes: 10);

MiseComponent marinade({bool freezable = false, int keeps = 3}) => MiseComponent(
    id: 'cmp-m', name: 'Shish tawook marinade', nameAr: 'تتبيلة شيش طاووق', role: 'marinade', keepsDays: keeps, freezable: freezable, yieldQty: 190, yieldUnit: 'g');

void main() {
  final friday = DateTime(2026, 12, 11);
  DateTime at(int i) => DateTime(2026, 12, 11 + i);

  test('window parsing and the 48 h rule (Sunday is 48 h, Monday is not)', () {
    expect(marinateWindowHours(marinate.title), 48);
    expect(marinateWindowHours('Coat the chops in the marinade, fridge (up to 24 h)'), 24);
    expect(marinateWindowHours('Slice the beef'), isNull);
    expect(pastWindow(marinate, at(2), friday), isFalse);
    expect(pastWindow(marinate, at(3), friday), isTrue);
    expect(pastWindow(marinate, at(4), friday), isTrue);
    expect(pastWindow(const PrepTask(id: 'x', title: 'Salt (up to 48 h)', when: 'day_before'), at(4), friday), isFalse);
  });

  group('Friday session', () {
    PlannedDish dish(DateTime day) => PlannedDish(dishId: 'a3', name: 'Shish tawook', slot: 'dinner', day: day, proteinType: 'chicken', tasks: const [marinate]);

    test('a Tuesday dinner keeps the portion-and-freeze work on Friday, no marinating', () {
      final t = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(4))]);
      final titles = t.map((e) => e.task.title).join('|');
      expect(titles, isNot(contains('marinate (fridge')));
      expect(titles.toLowerCase(), contains('bag it flat and freeze'));
      expect(titles, contains('marinade goes on at thaw'));
      // the pack still merges into that last hands task and keeps the bag key
      expect(t.map((e) => e.key), contains('a3:pack-20261215'));
    });

    test('a Sunday dinner is inside the 48 h window and keeps the marinate step', () {
      final t = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(2))]);
      expect(t.map((e) => e.task.title).join('|'), contains('marinate (fridge, up to 48 h)'));
    });
  });

  group('at-thaw marinades', () {
    final refs = [const DishComponentRef(role: 'marinade', componentId: 'cmp-m')];
    List<MiseComponent> run(MiseComponent c, DateTime cook, {List<PrepTask> tasks = const [marinate]}) =>
        atThawMarinades(tasks: tasks, refs: refs, components: {c.id: c}, cookDay: cook, sessionDay: friday);

    test('past the window or past the jar life: at thaw', () {
      expect(run(marinade(), at(4)).single.id, 'cmp-m');
      expect(run(marinade(), at(3)).single.id, 'cmp-m'); // Monday: past 48 h, jar made Friday
      expect(run(marinade(), at(4), tasks: const []).single.id, 'cmp-m'); // 4 days > 3-day jar
    });

    test('inside the window, frozen-in marinades and Friday dinners: nothing', () {
      expect(run(marinade(), at(2)), isEmpty);
      expect(run(marinade(freezable: true), at(4)), isEmpty);
      expect(run(marinade(), friday), isEmpty);
    });

    test('text names the marinade and the protein', () {
      final m = run(marinade(), at(4));
      expect(atThawText(m, 'chicken'), 'Mix the Shish tawook marinade and add it to the chicken as it thaws');
      expect(atThawText(m, 'chicken', arabic: true), contains('تتبيلة شيش طاووق'));
      expect(atThawText(const [], 'chicken'), isNull);
    });
  });

  group('reaches the cook day', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> seed() async {
      await addComponent(db, 'cmp-m', role: 'marinade', keeps: 3, freezable: false, yieldQty: 190);
      await db.into(db.dishes).insert(DishesCompanion.insert(
            id: 'a3',
            name: 'Shish tawook',
            mealType: 'dinner',
            proteinType: const Value('chicken'),
            source: const Value('sprint01'),
            componentsJson: Value(jsonEncode([
              {'role': 'marinade', 'componentId': 'cmp-m', 'qty': 190}
            ])),
            prepTasksJson: Value(jsonEncode([marinate.toJson()])),
            freezerJson: const Value('{"freezable":false,"labelNote":"Tawook cubes in marinade, fridge 48 h"}'),
            tagsJson: const Value('["assembly"]'),
          ));
    }

    test('Cook/Today note for the dish on its cook day', () async {
      await seed();
      final d = await (db.select(db.dishes)..where((t) => t.id.equals('a3'))).getSingle();
      expect(await atThawNoteFor(db, d, DateTime(2026, 12, 15)), contains('Mix the cmp-m and add it to the chicken as it thaws'));
      expect(await atThawNoteFor(db, d, DateTime(2026, 12, 13)), isNull); // Sunday: marinated on Friday
    });

    test('the freezer bag of a Tuesday dinner carries the at-thaw note, not "in marinade"', () async {
      await seed();
      final repo = PrepRepository(db);
      final id = await repo.createBagForPack('a3', DateTime(2026, 12, 15), packedOn: friday);
      final bag = await (db.select(db.freezerBags)..where((b) => b.id.equals(id!))).getSingle();
      expect(bag.atThaw, contains('as it thaws'));
      expect(bag.atThaw, isNot(contains('in marinade')));
    });

    test('the mid-week list keeps the at-thaw marinade (not a task, still visible and shopped)', () async {
      await seed();
      await addEntry(db, 'e1', DateTime(2026, 12, 15), 'a3');
      final l = await PrepRepository(db).computePrepList(friday);
      expect(l.forSession('midweek'), isEmpty);
      expect(l.atThawFor('midweek').single.componentId, 'cmp-m');
      expect(l.batches.where((b) => b.componentId == 'cmp-m'), isNotEmpty);
    });
  });
}
