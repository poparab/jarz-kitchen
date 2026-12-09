import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';

import 'fixtures.dart';

MiseComponent comp(
  String id, {
  int keeps = 7,
  bool freezable = false,
  int? freezerDays,
  double? yieldQty = 200,
  ComponentPrep prep = const ComponentPrep(activeMin: 10),
  String role = 'sauce',
  List<IngredientLine> lines = const [],
}) =>
    MiseComponent(
      id: id,
      name: id,
      role: role,
      keepsDays: keeps,
      freezable: freezable,
      freezerDays: freezerDays,
      yieldQty: yieldQty,
      yieldUnit: 'g',
      prep: prep,
      lines: lines,
    );

MiseNeed need(String c, int day, double qty, {String dish = 'D'}) =>
    MiseNeed(componentId: c, day: dayAt(day), qty: qty, unit: 'g', dishId: dish, dishName: dish);

PrepList plan(List<MiseNeed> needs, List<MiseComponent> comps, {List<StockBatch> stock = const [], int mid = 4}) =>
    buildPrepList(weekStart: fri, needs: needs, components: {for (final c in comps) c.id: c}, stock: stock, midweekIndex: mid);

void main() {
  group('weekday helpers', () {
    test('midweek index from weekday', () {
      expect(midweekIndexFromWeekday(DateTime.tuesday), 4);
      expect(midweekIndexFromWeekday(DateTime.wednesday), 5);
      expect(midweekIndexFromWeekday(DateTime.sunday), 2);
      expect(midweekIndexFromWeekday(DateTime.friday), 4); // not a valid mid-week day
      expect(midweekIndexFromWeekday(null), 4);
    });
    test('day index counts from Friday', () {
      expect(dayIndex(fri, dayAt(0)), 0);
      expect(dayIndex(fri, dayAt(6)), 6);
    });
  });

  group('session assignment', () {
    test('long keeper made once on Friday covers the whole week, with the 1.15 buffer', () {
      final l = plan([need('toum', 0, 100), need('toum', 3, 60)], [comp('toum', keeps: 14)]);
      expect(l.batches.length, 1);
      final b = l.batches.single;
      expect(b.session, 'friday');
      expect(b.frozen, isFalse);
      expect(b.needQty, closeTo(160, 1e-9));
      expect(b.qty, closeTo(184, 1e-9));
      expect(b.lastNeedDay, 3);
      expect(b.useBy, dayAt(14));
      expect(l.flags, isEmpty);
    });

    test('3-day sauce: Friday, then Saturday, then mid-week', () {
      final l = plan(
        [need('herb', 0, 50), need('herb', 4, 50), need('herb', 6, 50)],
        [comp('herb', keeps: 3)],
      );
      expect(l.batches.map((b) => b.session).toList(), ['friday', 'saturday', 'midweek']);
      // day 4 is 3 days after Saturday -> Saturday; day 6 needs mid-week (Tuesday)
      expect(l.forSession('friday').single.lastNeedDay, 0);
      expect(l.forSession('saturday').single.firstNeedDay, 4);
      expect(l.forSession('midweek').single.firstNeedDay, 6);
    });

    test('a need after Saturday-reach goes to mid-week', () {
      final l = plan([need('herb', 5, 50)], [comp('herb', keeps: 3)]);
      expect(l.batches.single.session, 'midweek');
    });

    test('mid-week day setting moves the session', () {
      final l = plan([need('herb', 6, 50)], [comp('herb', keeps: 3)], mid: 5); // Wednesday
      expect(l.batches.single.session, 'midweek');
      expect(l.batches.single.useBy, dayAt(8));
    });

    test('needs on the session day itself are covered', () {
      final l = plan([need('herb', 0, 50)], [comp('herb', keeps: 0)]);
      expect(l.batches.single.session, 'friday');
    });
  });

  group('freezer fallback and flags', () {
    test('freezable component nobody can reach is made Friday and frozen', () {
      final l = plan([need('base', 3, 100)], [comp('base', keeps: 1, freezable: true, freezerDays: 90)]);
      final b = l.batches.single;
      expect(b.session, 'friday');
      expect(b.frozen, isTrue);
      expect(b.location, 'freezer');
      expect(b.key, 'base@friday~frozen');
      expect(b.useBy, dayAt(90));
      expect(l.flags, isEmpty);
    });

    test('not freezable: flagged, no batch', () {
      final l = plan([need('fresh', 3, 100, dish: 'Steak night')], [comp('fresh', keeps: 1)]);
      expect(l.batches, isEmpty);
      expect(l.flags.single.componentId, 'fresh');
      expect(l.flags.single.dishName, 'Steak night');
      expect(dayIndex(fri, l.flags.single.day), 3);
    });

    test('fridge batch and frozen batch of the same component stay separate', () {
      final l = plan([need('c', 0, 50), need('c', 3, 50)], [comp('c', keeps: 1, freezable: true)]);
      expect(l.batches.map((b) => b.key).toSet(), {'c@friday', 'c@friday~frozen'});
    });
  });

  group('stock coverage', () {
    StockBatch st(double left, int useByDay, {String id = 's1'}) =>
        StockBatch(id: id, componentId: 'c', qtyLeft: left, useBy: dayAt(useByDay));

    test('a need fully covered by stock makes no batch', () {
      final l = plan([need('c', 2, 60)], [comp('c')], stock: [st(100, 5)]);
      expect(l.batches, isEmpty);
    });

    test('partly covered need only makes the rest (with buffer)', () {
      final l = plan([need('c', 2, 150)], [comp('c')], stock: [st(100, 5)]);
      expect(l.batches.single.needQty, closeTo(50, 1e-9));
      expect(l.batches.single.qty, closeTo(57.5, 1e-9));
    });

    test('stock that expires before the dinner does not count', () {
      final l = plan([need('c', 4, 60)], [comp('c')], stock: [st(100, 3)]);
      expect(l.batches.single.needQty, closeTo(60, 1e-9));
    });

    test('stock is used up across needs, oldest first', () {
      final l = plan(
        [need('c', 1, 60), need('c', 2, 60)],
        [comp('c')],
        stock: [st(70, 6, id: 'new'), st(30, 3, id: 'old')],
      );
      // 100 in stock, 120 needed -> 20 short
      expect(l.batches.single.needQty, closeTo(20, 1e-9));
    });
  });

  group('scaling', () {
    test('scale = qty / yield; lines scaled; active minutes sub-linear', () {
      final c = comp('s', yieldQty: 200, prep: const ComponentPrep(activeMin: 10), lines: const [
        IngredientLine(name: 'garlic', qty: 20, unit: 'g'),
        IngredientLine(name: 'salt', unit: 'to_taste'),
      ]);
      final l = plan([need('s', 0, 400)], [c]);
      final b = l.batches.single;
      expect(b.qty, closeTo(460, 1e-9));
      expect(b.scale, closeTo(2.3, 1e-9));
      expect(b.lines.first.qty, closeTo(46, 1e-6));
      expect(b.lines.last.qty, isNull);
      expect(b.activeMin, 14); // ceil(10 * (1 + 0.3 * 1.3))
    });

    test('scaledActiveMin never goes below 1', () {
      expect(scaledActiveMin(10, 1), 10);
      expect(scaledActiveMin(1, 0.1), 1);
      expect(scaledActiveMin(10, 3), 16);
    });

    test('unknown yield keeps one recipe and the summed amount', () {
      final l = plan([need('s', 0, 80)], [comp('s', yieldQty: null)]);
      expect(l.batches.single.scale, 1);
      expect(l.batches.single.qty, closeTo(92, 1e-9));
    });

    test('batch JSON round trip', () {
      final l = plan([need('s', 0, 100)], [comp('s')]);
      final snap = MiseSnapshot(l.batches, [PrepFlag(componentId: 'x', name: 'X', dishName: 'D', day: dayAt(2))]);
      final back = MiseSnapshot.decode(snap.encode());
      expect(back.batches.single.key, 's@friday');
      expect(back.batches.single.useBy, l.batches.single.useBy);
      expect(back.flags.single.name, 'X');
      expect(MiseSnapshot.decode('not json').batches, isEmpty);
    });
  });

  group('session tasks', () {
    test('resources map to task kinds; she never gets oven or burner work; labels come last', () {
      final l = plan([
        need('broth', 0, 100),
        need('chili', 0, 100),
        need('pickle', 0, 100),
        need('rub', 0, 100),
      ], [
        comp('broth', role: 'base', prep: const ComponentPrep(activeMin: 10, passiveMin: 60, resource: 'burner', who: 'her')),
        comp('chili', prep: const ComponentPrep(activeMin: 10, resource: 'oven', who: 'her')),
        comp('pickle', role: 'pickle', prep: const ComponentPrep(activeMin: 8, passiveMin: 30, resource: 'hands', who: 'her')),
        comp('rub', role: 'rub', prep: const ComponentPrep(activeMin: 5, resource: 'hands', who: 'either')),
      ]);
      final tasks = miseSessionTasks(l, 'friday');
      PrepTask t(String key) => tasks.firstWhere((x) => x.task.id == 'cmp-$key@friday').task;
      expect(t('broth').kind, 'burner');
      expect(t('broth').who, 'him');
      expect(t('broth').minutes, greaterThan(60));
      expect(t('chili').kind, 'oven');
      expect(t('chili').who, 'him');
      expect(t('pickle').kind, 'hands');
      expect(tasks.any((x) => x.task.id == 'cmp-pickle@friday~rest' && x.task.kind == 'passive'), isTrue);
      expect(tasks.last.task.id, 'cmp-labels');
      expect(tasks.last.rank, 5);
      expect(tasks.last.task.dependsOn.length, 4);
      // long job first rank
      expect(tasks.firstWhere((x) => x.task.id == 'cmp-broth@friday').rank, 0);

      final r = scheduleSession(tasks);
      expect(r.unscheduled, isEmpty);
      for (final s in r.tasks) {
        if (s.kind == 'oven' || s.kind == 'burner') expect(s.who, 'him');
      }
      final labels = r.tasks.firstWhere((s) => s.key == 'component:cmp-labels');
      expect(r.tasks.every((s) => s.endMin <= labels.endMin), isTrue);
    });

    test('no batches -> no tasks, not even a labelling task', () {
      expect(miseSessionTasks(const PrepList([], []), 'friday'), isEmpty);
    });

    test('batchKeyOfTask', () {
      expect(batchKeyOfTask('component:cmp-toum@friday'), 'toum@friday');
      expect(batchKeyOfTask('component:cmp-toum@friday~frozen'), 'toum@friday~frozen');
      expect(batchKeyOfTask('component:cmp-toum@friday~rest'), isNull);
      expect(batchKeyOfTask('component:cmp-labels'), isNull);
      expect(batchKeyOfTask('dish-a1:pack-20261211'), isNull);
    });

    test('mid-week cap is two hours', () {
      expect(midweekOverCap(120), isFalse);
      expect(midweekOverCap(121), isTrue);
    });

    test('kitchen order: ready tasks start by rank (long, sauce, pickle, veg)', () {
      PrepTask p(String id, int min) => PrepTask(id: id, title: id, who: 'either', kind: 'hands', minutes: min);
      final r = scheduleSession([
        SessionTask('component', p('veg', 20), rank: 4),
        SessionTask('component', p('pickle', 20), rank: 3),
        SessionTask('component', p('sauce', 5), rank: 1),
        SessionTask('component', p('long', 5), rank: 0),
      ], config: const SchedulerConfig(shopWalkMin: 0));
      final byKey = {for (final t in r.tasks) t.key: t};
      // she and he both free at 0: the two highest ranks start first
      expect(byKey['component:long']!.startMin, 0);
      expect(byKey['component:sauce']!.startMin, 0);
      expect(byKey['component:veg']!.startMin, greaterThan(0));
    });
  });
}
