// W2 (prep engine and freezer), audit round 1: each test below fails on the code before the fix.
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/prep/at_thaw_repo.dart';
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_reminders.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';

import '../mise/fixtures.dart';

MiseComponent marinade(String id,
        {bool freezable = false, int keeps = 3, List<IngredientLine> lines = const [], List<IngredientLine> finish = const [], int active = 10}) =>
    MiseComponent(
      id: id,
      name: 'Marinade $id',
      nameAr: 'تتبيلة $id',
      role: 'marinade',
      keepsDays: keeps,
      freezable: freezable,
      freezerDays: 60,
      yieldQty: 200,
      yieldUnit: 'g',
      lines: lines,
      finish: finish,
      prep: ComponentPrep(activeMin: active),
    );

MiseNeed need(String c, int day, double qty, {String dish = 'D', bool windowPassed = false}) =>
    MiseNeed(componentId: c, day: dayAt(day), qty: qty, unit: 'g', dishId: dish, dishName: dish, windowPassed: windowPassed);

PlannedDish dish(String id, int day, List<PrepTask> tasks,
        {String slot = 'dinner', String? protein, List<String> componentIds = const [], List<String> tags = const [], FreezerInfo freezer = const FreezerInfo()}) =>
    PlannedDish(dishId: id, name: 'Dish $id', slot: slot, day: dayAt(day), proteinType: protein, tasks: tasks, componentIds: componentIds, tags: tags, freezer: freezer);

ScheduledTask st(String key, String kind, int start, int end, {String who = 'him', String dishId = 'd'}) =>
    ScheduledTask(key: key, dishId: dishId, title: key, who: who, kind: kind, startMin: start, endMin: end);

PrepBatch pbatch(String id, String comp, DateTime useBy, {double left = 100, double qty = 300, String status = 'active', String location = 'fridge'}) => PrepBatch(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      componentId: comp,
      name: comp,
      madeOn: DateTime(2026, 12, 4),
      useBy: useBy,
      qty: qty,
      qtyLeft: left,
      unit: 'g',
      location: location,
      status: status,
    );

FreezerBag bag(String id,
        {String? dishId = 'dishA',
        String status = 'frozen',
        String location = 'freezer',
        DateTime? cook,
        DateTime? useBy,
        bool buffer = false,
        String? protein = 'Chicken',
        DateTime? updated}) =>
    FreezerBag(
      id: id,
      updatedAt: updated ?? DateTime(2026, 12, 1),
      deleted: false,
      dishId: dishId,
      label: 'Chicken joojeh',
      protein: protein,
      treatment: 'Joojeh',
      split: null,
      cookDay: cook,
      packedOn: dayAt(0),
      useBy: useBy,
      location: location,
      status: status,
      atThaw: null,
      emergencyBuffer: buffer,
    );

void main() {
  group('W2-01 one at-thaw definition: a batch the fitter moved stays a real task', () {
    final m = marinade('cmp-joojeh', keeps: 3);

    test('Sunday dinner: the Friday batch moved to Saturday is a prep task, not at thaw', () {
      final l = buildPrepList(weekStart: fri, needs: [need('cmp-joojeh', 2, 231)], components: {m.id: m}, avoid: {'cmp-joojeh@friday'});
      final b = l.batches.single;
      expect(b.session, isNot('friday'));
      expect(b.atThaw, isFalse); // old code: any marinade batch outside Friday was flagged at thaw (no task, no note)
      expect(l.forSession(b.session), contains(b));
    });

    test('a need Friday cannot reach (Wednesday, 3-day jar) is mixed on the cook day', () {
      final l = buildPrepList(weekStart: fri, needs: [need('cmp-joojeh', 5, 231)], components: {m.id: m});
      final b = l.batches.single;
      expect(b.atThaw, isTrue);
      expect(l.forSession(b.session), isEmpty);
      expect(l.flags, isEmpty);
    });

    test('the dish marinate window running out also makes it at thaw (same rule as the cook-day note)', () {
      final l = buildPrepList(weekStart: fri, needs: [need('cmp-joojeh', 3, 231, windowPassed: true)], components: {m.id: m});
      expect(l.batches.single.atThaw, isTrue);
    });

    test('isAtThaw, atThawMarinades and the prep list agree', () {
      expect(isAtThaw(m, cookDay: dayAt(5), sessionDay: fri), isTrue);
      expect(isAtThaw(m, cookDay: dayAt(2), sessionDay: fri), isFalse);
      expect(isAtThaw(m, cookDay: dayAt(3), sessionDay: fri, windowPassed: true), isTrue);
      expect(isAtThaw(m, cookDay: fri, sessionDay: fri), isFalse);
      final refs = [const DishComponentRef(role: 'marinade', componentId: 'cmp-joojeh')];
      expect(atThawMarinades(tasks: const [], refs: refs, components: {m.id: m}, cookDay: dayAt(5), sessionDay: fri).single.id, 'cmp-joojeh');
      expect(atThawMarinades(tasks: const [], refs: refs, components: {m.id: m}, cookDay: dayAt(2), sessionDay: fri), isEmpty);
    });

    test('a window like "fridge 12-40 h" is parsed (the longest the marinade may sit)', () {
      expect(marinateWindowHours('Coat the chicken (fridge 12-40 h)'), 40);
      expect(marinateWindowHours('Cube the chicken and marinate (fridge, up to 48 h)'), 48);
      expect(marinateWindowHours('Roast the lamb 4 h'), isNull);
    });

    test('the Friday marinate step names the day a later-made marinade is made', () {
      final later = buildPrepList(
              weekStart: fri, needs: [need('cmp-joojeh', 2, 231, dish: 'Dish sun')], components: {m.id: m}, avoid: {'cmp-joojeh@friday'})
          .batches;
      final tasks = buildSessionTasks(
        kind: 'friday',
        sessionDay: fri,
        planned: [dish('sun', 2, const [PrepTask(id: 'marinate', title: 'Cube the chicken and marinate (fridge, up to 48 h)', who: 'him')], protein: 'chicken')],
        laterMarinades: later,
      );
      expect(tasks.map((t) => t.task.title).join('|'), contains('is made Saturday'));
    });
  });

  group('W2-02 acid never reaches a frozen batch or bag', () {
    final lime = marinade('cmp-asada', freezable: true, lines: const [
      IngredientLine(name: 'Olive oil', qty: 40, unit: 'ml'),
      IngredientLine(name: 'Lime juice', qty: 30, unit: 'ml'),
      IngredientLine(name: 'Lemongrass, minced', qty: 10, unit: 'g'),
      IngredientLine(name: 'Cumin', qty: 5, unit: 'g'),
    ]);

    test('the batch lists no acid and holds it for thaw (lemongrass is not an acid)', () {
      final l = buildPrepList(weekStart: fri, needs: [need('cmp-asada', 4, 200)], components: {lime.id: lime});
      final b = l.batches.single;
      expect(b.lines.map((e) => e.name), isNot(contains('Lime juice')));
      expect(b.lines.map((e) => e.name), contains('Lemongrass, minced'));
      expect(b.atThawLines.map((e) => e.name), ['Lime juice']);
      expect(b.atThawLines.single.qty, closeTo(30 * b.scale, 0.01));
    });

    test('the dinner gets an at-thaw item with the quantity, EN and AR', () {
      const refs = [DishComponentRef(role: 'marinade', componentId: 'cmp-asada', qty: 200)];
      final items = atThawItemsFor(
        dishId: 'asada',
        proteinType: 'chicken',
        refs: refs,
        tasks: const [],
        freezer: const FreezerInfo(freezable: true),
        components: {lime.id: lime},
        cookDay: dayAt(4),
        sessionDay: fri,
      );
      expect(items.single.componentId, 'cmp-asada');
      expect(items.single.textEn, contains('30 ml Lime juice'));
      expect(items.single.textAr, contains('مل'));
      expect(atThawComponentIds(dish: dishFx('asada', comps: refs), components: {lime.id: lime}, cookDay: dayAt(4), sessionDay: fri), {'cmp-asada'});
    });

    test('the seed putting the acid in `finish` is held for thaw too', () {
      final c = marinade('cmp-x', freezable: true, finish: const [IngredientLine(name: 'Cider vinegar', qty: 15, unit: 'g')]);
      final l = buildPrepList(weekStart: fri, needs: [need('cmp-x', 3, 200)], components: {c.id: c});
      expect(l.batches.single.atThawLines.single.name, 'Cider vinegar');
    });
  });

  group('W2-03 every at-thaw item produces a cook-day note', () {
    test('a7: acidAtThaw + "Move the bag to the fridge and add 30 g lime juice" gives "Add 30 g lime juice"', () {
      final items = atThawItemsFor(
        dishId: 'dish-a7',
        proteinType: 'chicken',
        refs: const [],
        tasks: const [PrepTask(id: 'pull', title: 'Move the bag to the fridge and add 30 g lime juice', when: 'at_thaw')],
        freezer: const FreezerInfo(freezable: true, acidAtThaw: true, labelNote: 'Marinade freezes; add the lime when it thaws'),
        components: const {},
        cookDay: dayAt(4),
      );
      expect(items.single.textEn, 'Add 30 g lime juice');
      expect(atThawItemsNote(items), 'Add 30 g lime juice');
    });

    test('tavuk-sis: a freezable red-pepper marinade with cider vinegar gives a vinegar item', () {
      final c = marinade('cmp-red-pepper',
          freezable: true, lines: const [IngredientLine(name: 'Apple cider vinegar', qty: 20, unit: 'g'), IngredientLine(name: 'Paprika', qty: 8, unit: 'g')]);
      final items = atThawItemsFor(
          dishId: 'tavuk',
          proteinType: 'chicken',
          refs: const [DishComponentRef(role: 'marinade', componentId: 'cmp-red-pepper', qty: 200)],
          tasks: const [],
          freezer: const FreezerInfo(freezable: true),
          components: {c.id: c},
          cookDay: dayAt(3));
      expect(items.single.textEn, contains('Apple cider vinegar'));
    });

    test('a bare "move the steak" step is not an acid note: the label note is used', () {
      final items = atThawItemsFor(
        dishId: 'x',
        proteinType: 'beef',
        refs: const [],
        tasks: const [PrepTask(id: 'pull', title: 'Move the steak from freezer to fridge the night before', when: 'at_thaw')],
        freezer: const FreezerInfo(acidAtThaw: true, labelNote: 'Marinade at thaw'),
        components: const {},
        cookDay: dayAt(3),
      );
      expect(items.single.textEn, 'Marinade at thaw');
    });

    test('atThawNoteFor reads the db: a note for an acid dish, null for a plain one', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.into(db.dishes).insert(DishesCompanion.insert(
          id: 'a7',
          name: 'Pollo',
          mealType: 'dinner',
          proteinType: const Value('chicken'),
          freezerJson: Value(jsonEncode({'freezable': true, 'acidAtThaw': true})),
          prepTasksJson: Value(jsonEncode([const PrepTask(id: 'pull', title: 'Move the bag to the fridge and add 30 g lime juice', when: 'at_thaw').toJson()]))));
      await db.into(db.dishes).insert(DishesCompanion.insert(id: 'plain', name: 'Plain', mealType: 'dinner'));
      final a7 = await (db.select(db.dishes)..where((d) => d.id.equals('a7'))).getSingle();
      final plain = await (db.select(db.dishes)..where((d) => d.id.equals('plain'))).getSingle();
      expect(await atThawNoteFor(db, a7, dayAt(4)), 'Add 30 g lime juice');
      expect(await atThawNoteFor(db, plain, dayAt(4)), isNull);
    });
  });

  group('W2-04 next-day dinners are not frozen then thawed', () {
    const tasks = [
      PrepTask(id: 'thaw', title: 'Move the steak bag from freezer to fridge', when: 'day_before', minutes: 2),
      PrepTask(id: 'marinate', title: 'Coat the steak in the marinade, bag, freeze flat', who: 'him', minutes: 15),
    ];
    List<String> titles(int cookDay) =>
        buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [dish('steak', cookDay, tasks, protein: 'beef')]).map((t) => t.task.title).toList();

    test('Saturday: no thaw task, no freeze wording', () {
      final t = titles(1);
      expect(t.join('|'), isNot(contains('freezer')));
      expect(t.join('|').toLowerCase(), isNot(contains('freeze')));
      expect(t.join('|'), contains('bag it'));
    });

    test('Wednesday: frozen, the freeze wording stays', () {
      expect(titles(5).join('|').toLowerCase(), contains('freeze flat'));
    });

    test('fridgeWording turns the usual seed fragments into fridge wording', () {
      expect(fridgeWording('Coat the leg quarters in the brasa marinade, bag, freeze flat'), 'Coat the leg quarters in the brasa marinade, bag it');
      expect(fridgeWording('Knead the kebab mix, shape on skewers, freeze flat'), 'Knead the kebab mix, shape on skewers');
      expect(fridgeWording('Firm the tenderloin 30 min in the freezer, slice thin'), 'Firm the tenderloin 30 min in the freezer, slice thin');
      expect(fridgeWording('Rub the chicken, bag and freeze (glaze separate)'), 'Rub the chicken, bag it (glaze separate)');
    });
  });

  group('W2-10 overruns are named, mid-week is a 45 min hands-on cap', () {
    test('constants', () {
      expect(midweekHandsCapMin, 45);
      expect(sessionWindowMin('midweek'), 45);
      expect(fridayEndText, '20:30');
      expect(fridayStartText, '17:00');
      expect(fridayWindowHoursText, '3.5');
      expect(midweekOverCap(46), isTrue);
    });

    test('mid-week over-cap is judged by hands-on minutes, not the clock', () {
      final r = scheduleSession([
        for (var i = 0; i < 3; i++) SessionTask('component', PrepTask(id: 'c$i', title: 'Make c$i', who: i == 2 ? 'her' : 'him', kind: 'hands', minutes: 20)),
      ], config: const SchedulerConfig(shopWalkMin: 0));
      expect(r.makespan, lessThanOrEqualTo(40)); // two people in parallel
      expect(overrunOf('midweek', r), 15); // 60 min of hands against the 45 cap
      expect(overrunOf('saturday', r), 0);
    });

    test('the over-cap jobs are named when nothing can move earlier (Wednesday jars, Friday cannot reach)', () {
      final comps = {
        for (final id in ['a', 'b', 'c']) id: MiseComponent(id: id, name: 'Sauce $id', keepsDays: 3, yieldQty: 200, yieldUnit: 'g', prep: const ComponentPrep(activeMin: 20))
      };
      final fit = fitPrepList(
        weekStart: fri,
        needs: [for (final id in ['a', 'b', 'c']) need(id, 5, 200)],
        components: comps,
        planned: const [],
        midweekIndex: 4,
      );
      expect(overrunOf('midweek', fit.results['midweek']!), greaterThan(0));
      expect(fit.list.hints['midweek'], isNotEmpty);
    });

    test('dish tasks are named too (the old hints only looked at component batches)', () {
      final planned = [dish('big', 0, const [PrepTask(id: 'braise', title: 'Braise the lamb', who: 'him', kind: 'burner', minutes: 300)], protein: 'lamb')];
      final r = scheduleWeekSession(kind: 'friday', sessionDay: fri, planned: planned, list: const PrepList([], []));
      expect(overrunOf('friday', r), greaterThan(0));
      final hints = overrunHints('friday', r, const PrepList([], []), planned);
      expect(hints.first.name, contains('Braise the lamb'));
      expect(hints.first.name, contains('Dish big'));
    });
  });

  group('W2-11 one summary for minutes', () {
    test('hands vs makespan: two people in parallel and an oven wait', () {
      final s = summarizeSession([
        st('session:shop-him', 'hands', 0, 30),
        st('session:shop-her', 'hands', 0, 30, who: 'her'),
        st('a:chop', 'hands', 30, 60),
        st('a:chop2', 'hands', 30, 60, who: 'her'),
        st('b:roast', 'oven', 30, 120, dishId: 'b'),
      ], start: DateTime(2026, 12, 11, 17));
      expect(s.taskCount, 5); // R5-B1: the shop walk is real work, counted like any job (Next up lists it too)
      expect(s.handsMin, 30 + 30 + 5); // the oven task needs him only for its attention window
      expect(s.makespanMin, 120);
      expect(s.doneBy, DateTime(2026, 12, 11, 19));
      expect(s.longerThanHands, isTrue);
      expect(overrunMinOf('friday', s), 0);
    });
  });

  group('W2-12 real Saturday session', () {
    final sat = fri.add(const Duration(days: 1));
    test('chickpea snack, labneh and Sundays office box are real tasks', () {
      final planned = [
        dish('snack', 3, const [], slot: 'snack', componentIds: const ['cmp-roasted-spiced-chickpeas']),
        dish('labn', 4, const [], slot: 'snack', componentIds: const ['cmp-labneh']),
        dish('bf', 2, const [], slot: 'breakfast', tags: const ['office']),
      ];
      final tasks = buildSessionTasks(kind: 'saturday', sessionDay: sat, planned: planned);
      expect(tasks.map((t) => t.task.id), containsAll(['sat-chickpeas', 'sat-labneh', 'sat-office-box']));
      expect(scheduleSession(tasks, config: const SchedulerConfig(shopWalkMin: 0)).makespan, lessThanOrEqualTo(saturdayWindowMin));
    });

    test('a week without those items has an empty Saturday that reports zero tasks', () {
      final planned = [dish('steak', 3, const [], protein: 'beef'), dish('bf', 4, const [], slot: 'breakfast', tags: const ['office']) /* Monday: not Sunday */];
      final tasks = buildSessionTasks(kind: 'saturday', sessionDay: sat, planned: planned);
      expect(tasks, isEmpty);
      expect(summarizeSession(scheduleSession(tasks, config: const SchedulerConfig(shopWalkMin: 0)).tasks).taskCount, 0);
    });
  });

  group('W2-13 stock honours quantity and expiry', () {
    final day = dayAt(10);
    test('needQty prefers a batch that holds the amount; else the fullest, so the line can say "only N left"', () {
      final all = [pbatch('old', 'c', dayAt(11), left: 3), pbatch('big', 'c', dayAt(13), left: 250)];
      expect(stockForPull(all, 'c', day)!.id, 'old'); // old behaviour
      expect(stockForPull(all, 'c', day, needQty: 100)!.id, 'big');
      expect(stockForPull([pbatch('few', 'c', dayAt(12), left: 40), pbatch('fewer', 'c', dayAt(11), left: 10)], 'c', day, needQty: 100)!.id, 'few');
      expect(stockForPull(all, 'c', day, needQty: 1)!.id, 'old'); // 3 g left is enough for 1 g
    });

    test('expired jars are never "use first" and are listed once as expired', () {
      final all = [pbatch('gone', 'c', dayAt(8)), pbatch('soon', 'c', dayAt(11)), pbatch('later', 'c', dayAt(20))];
      expect(useFirstBatches(all, day).map((b) => b.id), ['soon']);
      expect(expiredBatches(all, day).map((b) => b.id), ['gone']);
    });
  });

  group('W2-14 one transactional dish-status service', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await addComponent(db, 'cmp-sauce', yieldQty: 100);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-sauce', 'qty': 100}
      ]);
      await addEntry(db, 'e1', dayAt(2), 'asm');
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'pb1', updatedAt: Value(DateTime(2026)), componentId: 'cmp-sauce', name: 's', madeOn: dayAt(0), useBy: dayAt(6), qty: 300, qtyLeft: 300));
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: 'bag1', label: 'asm bag', packedOn: dayAt(0), dishId: const Value('asm'), cookDay: Value(dayAt(2)), location: const Value('fridge'), status: const Value('thawing')));
    });
    tearDown(() => db.close());

    Future<double> left() async => (await (db.select(db.prepBatches)..where((t) => t.id.equals('pb1'))).getSingle()).qtyLeft;
    Future<String> bagStatus() async => (await (db.select(db.freezerBags)..where((t) => t.id.equals('bag1'))).getSingle()).status;

    test('cooking twice at once consumes once; undoing gives the grams and the bag back', () async {
      final svc = DishStatusService(db);
      await Future.wait([svc.setStatus('e1', 'cooked'), svc.setStatus('e1', 'cooked')]);
      expect(await left(), 200);
      expect(await bagStatus(), 'used');
      await svc.setStatus('e1', 'planned');
      expect(await left(), 300);
      expect(await bagStatus(), 'thawing');
      await svc.setStatus('e1', 'cooked');
      expect(await left(), 200); // cook, undo, cook consumes once each
    });

    test('cooked then skipped restores too (the old code restored only on "planned")', () async {
      final svc = DishStatusService(db);
      await svc.setStatus('e1', 'cooked');
      await svc.setStatus('e1', 'skipped');
      expect(await left(), 300);
      expect(await bagStatus(), 'thawing');
    });

    test('quick consumeForDish calls never lose an update', () async {
      final repo = PrepStockRepository(db);
      await Future.wait([for (var i = 0; i < 3; i++) repo.consumeForDish('asm', now: dayAt(2))]);
      expect(await left(), 0);
    });
  });

  group('W2-15 / W2-08 freezer', () {
    test('exact cook day wins; a bag of the next day stays untouched', () {
      final bags = [
        bag('d-1', cook: dayAt(2), status: 'thawing', location: 'fridge'),
        bag('d', cook: dayAt(3), status: 'thawing', location: 'fridge'),
        bag('d+1', cook: dayAt(4), status: 'thawing', location: 'fridge'),
      ];
      expect(bagsUsedByCooking(bags, 'dishA', dayAt(3)), ['d']);
      final used = [bag('u1', cook: dayAt(2), status: 'used', updated: DateTime(2026, 12, 9)), bag('u2', cook: dayAt(3), status: 'used', updated: DateTime(2026, 12, 2))];
      expect(bagToRestoreOnUncook(used, 'dishA', dayAt(3)), 'u2'); // the exact day, although the other changed later
    });

    test('thawedUseBy: raw fish +1, raw chicken +2, cooked +3, never later than the freezer date', () {
      final today = dayAt(3);
      expect(thawedUseBy(bag('f', protein: 'Fish', useBy: dayAt(90)), today), dayAt(4));
      expect(thawedUseBy(bag('c', protein: 'Chicken', useBy: dayAt(90)), today), dayAt(5));
      expect(thawedUseBy(bag('k', protein: 'Chicken', useBy: dayAt(90)), today, cooked: true), dayAt(6));
      expect(thawedUseBy(bag('e', protein: 'Chicken', useBy: dayAt(3)), today), dayAt(3));
    });

    test('moving a bag to the fridge resets its use-by to the thaw window and remembers the day', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FreezerRepository(db);
      final id = await repo.insertNew(NewBag(label: 'Chicken joojeh', protein: 'Chicken', cookDay: dayAt(5), packedOn: dayAt(0), useBy: dayAt(90), location: 'freezer', status: 'frozen'));
      await repo.moveToFridge(id, now: dayAt(4));
      final b = (await repo.byId(id))!;
      expect(dateOnly(b.useBy!), dayAt(6)); // the old code kept the 90-day freezer date
      expect(b.location, 'fridge');
      expect(await getSetting(db, thawedKey(id)), isNotNull);
    });

    test('expiry thresholds come from the constants', () {
      expect(expiryOf(dayAt(1), dayAt(0), location: 'fridge'), Expiry.soon);
      expect(expiryOf(dayAt(1 + fridgeSoonDays), dayAt(0), location: 'fridge'), Expiry.ok);
      expect(expiryOf(dayAt(freezerSoonDays), dayAt(0)), Expiry.soon);
      expect(expiryOf(dayAt(freezerSoonDays + 1), dayAt(0)), Expiry.ok);
      expect(planStorage(proteinType: 'chicken', packedOn: dayAt(0), cookDay: dayAt(4)).useBy, dayAt(freezerShelfDays));
    });
  });

  group('W2-16 shelf life is stored as days', () {
    test('moving the session day does not collapse the use-by', () {
      final c = MiseComponent(id: 'x', name: 'X', keepsDays: 5, yieldQty: 100, yieldUnit: 'g');
      final b = buildPrepList(weekStart: fri, needs: [need('x', 6, 100)], components: {c.id: c}).batches.single;
      // an earlier "session day" than the planned one used to give a negative / zero shelf life
      expect(b.useByWhenMadeOn(dayAt(3), dayAt(-3)), dayAt(3 + 5));
      final back = PlannedBatch.fromJson(b.toJson());
      expect(back.useByWhenMadeOn(dayAt(3), dayAt(9)), dayAt(8));
    });
  });

  group('W2-22 split-freeze is one row', () {
    test('a fridge part and a freezer part of one cook is one task with both quantities', () {
      final c = MiseComponent(
          id: 'fill', name: 'Filling', keepsDays: 3, freezable: true, freezerDays: 90, yieldQty: 500, yieldUnit: 'g', prep: const ComponentPrep(activeMin: 30));
      final l = buildPrepList(weekStart: fri, needs: [need('fill', 1, 400), need('fill', 5, 400)], components: {c.id: c});
      expect(l.batches.length, 2);
      final tasks = miseSessionTasks(l, 'friday').where((t) => t.task.id != 'cmp-labels').toList();
      expect(tasks.length, 1);
      expect(tasks.single.task.title, contains('(part to freeze)'));
      expect(tasks.single.task.title, contains('${((400 + 400) * batchBuffer).round()} g'));
    });
  });

  group('W2-23 / 24 / 25 session builder', () {
    test('a shared job ("Boil 12 eggs for the week") appears once and names every dish; the other dish waits for that one', () {
      const eggs = PrepTask(id: 'eggs', title: 'Boil 12 eggs for the week', minutes: 12);
      final tasks = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [
        dish('l2', 3, const [eggs, PrepTask(id: 'slice', title: 'Slice the plate', dependsOn: ['eggs'])]),
        dish('l4', 4, const [eggs, PrepTask(id: 'slice', title: 'Slice the other plate', dependsOn: ['eggs'])]),
      ]);
      final boil = tasks.where((t) => t.task.title.startsWith('Boil 12 eggs')).toList();
      expect(boil.length, 1);
      expect(boil.single.task.title, contains('Dish l2'));
      expect(boil.single.task.title, contains('Dish l4'));
      final r = scheduleSession(tasks);
      expect(r.unscheduled, isEmpty);
      final eggsEnd = r.tasks.firstWhere((t) => t.key == 'l2:eggs').endMin;
      // l4's slice rides on its pack tick; it waits for the shared eggs of l2
      expect(r.tasks.firstWhere((t) => t.key == 'l4:pack-${dayStamp(dayAt(4))}').startMin, greaterThanOrEqualTo(eggsEnd));
    });

    test('a dependency on a task of another session is dropped loudly and the hook hears it', () {
      final dropped = <String>[];
      onDroppedSessionDependency = (k, d) => dropped.add('$k->$d');
      addTearDown(() => onDroppedSessionDependency = null);
      final tasks = buildSessionTasks(kind: 'saturday', sessionDay: fri.add(const Duration(days: 1)), planned: [
        dish('x', 3, const [PrepTask(id: 'air', title: 'Air-fry and assemble', when: 'saturday', dependsOn: ['sauce']), PrepTask(id: 'sauce', title: 'Sauce on Friday')]),
      ]);
      expect(dropped, ['x:air->sauce']);
      expect(tasks.single.task.dependsOn, isEmpty);
      final seen = <String>[];
      onDroppedDependency = (k, d) => seen.add('$k->$d');
      addTearDown(() => onDroppedDependency = null);
      scheduleSession([const SessionTask('y', PrepTask(id: 'a', title: 'A', dependsOn: ['zzz']))]);
      expect(seen, ['y:a->zzz']);
    });

    test('Pack & label rides on the oven step a dish ends with', () {
      final tasks = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [
        dish('lamb', 3, const [
          PrepTask(id: 'rub', title: 'Score and rub lamb', who: 'her', minutes: 15),
          PrepTask(id: 'roast', title: 'Roast lamb 4 hours', who: 'him', kind: 'oven', minutes: 250, dependsOn: ['rub']),
        ], protein: 'lamb'),
      ]);
      expect(tasks.any((t) => t.task.title.startsWith('Pack & label')), isFalse);
      final pack = tasks.firstWhere((t) => t.key == 'lamb:pack-${dayStamp(dayAt(3))}').task;
      expect(pack.title, 'Roast lamb 4 hours + pack & label');
      expect(pack.kind, 'oven');
      expect(pack.who, 'him');
    });
  });

  group('W2-28 reminders do not overlap', () {
    test('a call during a pass re-runs once after it (coalesced)', () async {
      var runs = 0;
      Future<void> job() async {
        runs++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      await Future.wait([guardedReminderRun(job), guardedReminderRun(job), guardedReminderRun(job)]);
      expect(runs, 2);
      await guardedReminderRun(job);
      expect(runs, 3);
    });
  });

  group('W2-17 planning after the prep day', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await addComponent(db, 'cmp-sauce', keeps: 7, yieldQty: 100);
      await addAssemblyDish(db, 'asm', comps: [
        {'role': 'sauce', 'componentId': 'cmp-sauce', 'qty': 100}
      ]);
      await addEntry(db, 'e1', dayAt(4), 'asm');
    });
    tearDown(() => db.close());

    test('on Saturday the unprepped Friday work moves into the Saturday session', () async {
      final repo = PrepRepository(db);
      final live = await repo.liveSession(fri, 'saturday', now: dayAt(1));
      expect(live.caughtUp.map((p) => p.kind), ['friday']);
      expect(live.result.tasks.map((t) => t.key), contains('component:cmp-cmp-sauce@friday'));
      // before Friday nothing is past, so nothing catches up
      final early = await repo.liveSession(fri, 'saturday', now: fri.subtract(const Duration(days: 1)));
      expect(early.caughtUp, isEmpty);
      expect(early.result.tasks.map((t) => t.key), isNot(contains('component:cmp-cmp-sauce@friday')));
    });

    test('the next session that is not past', () {
      expect(nextSessionKind(fri, 4, dayAt(1)), 'saturday');
      expect(nextSessionKind(fri, 4, dayAt(5)), isNull);
      expect(nextSessionKind(fri, 4, dayAt(2)), 'midweek');
      expect(nextSessionKind(fri, 4, dayAt(-1)), 'friday');
    });

    test('ticked work is not repeated in the catch-up', () async {
      final repo = PrepRepository(db);
      final built = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: fri.subtract(const Duration(days: 1)));
      await repo.setDone(built.row, 'component:cmp-cmp-sauce@friday', true);
      final live = await repo.liveSession(fri, 'saturday', now: dayAt(1));
      expect(live.result.tasks.map((t) => t.key), isNot(contains('component:cmp-cmp-sauce@friday')));
    });
  });
}
