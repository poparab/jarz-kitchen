// Round 2 fixes, end to end on the real seed and an in-memory database (one test per finding id).
// Run: bash tool/check.sh test test/scenarios/r2_fix_test.dart
@Timeout(Duration(minutes: 10))
library;

import 'package:jarz_kitchen/features/today/mise_cards.dart' show showMidweekPrepCard;
import 'package:jarz_kitchen/features/prep/prep_summary.dart' show PrepSummary;
import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/today/today_repository.dart';
import 'harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i, [DateTime? from]) {
  final f = from ?? fri;
  return DateTime(f.year, f.month, f.day + i);
}

final fmt = DateFormat('EEE d MMM');

Future<void> tickAll(PrepRepository repo, BuiltSession s) async {
  for (final t in s.result.tasks) {
    await repo.setDone(s.row, t.key, true);
  }
}

Future<PlanEntry> dinnerOn(DateTime d) async =>
    (await (w.db.select(w.db.planEntries)..where((t) => t.day.equals(dateOnly(d)) & t.slot.equals('dinner') & t.deleted.equals(false))).get()).single;

/// Active non-buffer bags that no planned dinner of the same dish and cook day backs.
Future<List<String>> orphanBags() async {
  final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get();
  final live = {for (final e in entries) if (e.status == 'planned' && e.dishId != null) '${e.dishId}|${dateOnly(e.day)}'};
  return [
    for (final b in await FreezerRepository(w.db).all())
      if (bagIsActive(b) && !b.emergencyBuffer && b.cookDay != null && !live.contains('${b.dishId}|${dateOnly(b.cookDay!)}'))
        '${w.dishes[b.dishId]?.name} cook ${fmt.format(b.cookDay!)} (${b.status})'
  ];
}

/// Friday prep ticked for a seeded week: the bags exist.
Future<Map<int, String>> preppedWeek(int seed) async {
  await w.reset();
  final d = await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
  await tickAll(PrepRepository(w.db, clock: () => fri), (await w.buildAll(fri))['friday']!);
  return d;
}

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  group('R2-M3 bags follow the plan', () {
    // The plan's clock is pinned to the prep Friday so the week's days are not "past" whatever the real date is.
    setUp(() => planClock = () => fri);
    tearDown(() => planClock = () => fri); // not the real date: the groups below would start failing once it passes the test week

    test('swapping Tuesday and Thursday re-links both bags to the new nights; the reminders follow', () async {
      final d = await preppedWeek(3);
      final fr = FreezerRepository(w.db);
      final tueBag = (await fr.all()).firstWhere((b) => b.dishId == d[4] && b.cookDay == day(4));
      final thuBag = (await fr.all()).firstWhere((b) => b.dishId == d[6] && b.cookDay == day(6));
      await PlanRepository(w.db).swapDays(day(4), day(6), 'dinner');
      final after = {for (final b in await fr.all()) b.id: b};
      expect(after[tueBag.id]!.cookDay, day(6));
      expect(after[thuBag.id]!.cookDay, day(4));
      expect(after[tueBag.id]!.label, contains('cook ${fmt.format(day(6))}'));
      expect(after[tueBag.id]!.label, isNot(contains('cook ${fmt.format(day(4))}')));
      expect(await orphanBags(), isEmpty);
      expect(bufferCount(after.values), 0, reason: 'a moved dinner is not a spare');
      final rem = planThawReminders(after.values, DateTime(2026, 12, 18, 20));
      final tueDish = w.dishes[d[4]]!.name;
      final r = rem.firstWhere((x) => x.bagId == tueBag.id);
      expect(r.at, DateTime(2026, 12, 23, 21), reason: '$tueDish now cooks Thursday 24 Dec: reminder Wednesday 21:00');
    });

    test('a swapped-out dinner frees its bag as a spare that counts toward the emergency buffer', () async {
      final d = await preppedWeek(3);
      final old = d[4]!;
      final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.proteinType == w.dishes[old]!.proteinType && x.id != old && x.status == 'active' && !d.values.contains(x.id));
      final fr = FreezerRepository(w.db);
      final bag = (await fr.all()).firstWhere((b) => b.dishId == old && b.cookDay == day(4));
      await PlanRepository(w.db).setSlot(day(4), 'dinner', other.id);
      final now = (await fr.byId(bag.id))!;
      expect(now.emergencyBuffer, isTrue);
      expect(now.cookDay, isNull);
      expect(now.label, isNot(contains('cook ')));
      expect(bufferCount(await fr.all()), 1);
      expect(planThawReminders(await fr.all(), DateTime(2026, 12, 18, 20)).where((r) => r.bagId == bag.id), isEmpty, reason: 'no reminder for a dinner that is gone');
      expect(await orphanBags(), isEmpty);
    });

    test('a skipped dinner frees its bag and the 21:00 reminder is gone', () async {
      final d = await preppedWeek(3);
      final fr = FreezerRepository(w.db);
      final bag = (await fr.all()).firstWhere((b) => b.dishId == d[3] && b.cookDay == day(3));
      expect(planThawReminders(await fr.all(), DateTime(2026, 12, 18, 20)).any((r) => r.bagId == bag.id), isTrue);
      await PlanRepository(w.db).setStatus((await dinnerOn(day(3))).id, 'skipped');
      expect(bufferCount(await fr.all()), 1);
      expect(planThawReminders(await fr.all(), DateTime(2026, 12, 18, 20)).any((r) => r.bagId == bag.id), isFalse);
    });

    test('scheduleThawReminders reads the current plan (a plan edited on another phone, then resume)', () async {
      final d = await preppedWeek(3);
      // edit the plan underneath, the way a sync does (no PlanRepository call)
      final e = await dinnerOn(day(5));
      await (w.db.update(w.db.planEntries)..where((t) => t.id.equals(e.id))).write(const PlanEntriesCompanion(status: Value('eaten_out')));
      await scheduleThawReminders(w.db, now: DateTime(2026, 12, 18, 20));
      final bag = (await FreezerRepository(w.db).all()).firstWhere((b) => b.dishId == d[5]);
      expect(bag.emergencyBuffer, isTrue);
    });

    test('a hand-made bag for a day nobody planned is left alone', () async {
      await preppedWeek(3);
      final dd = w.dishes['dish-b2']!;
      final id = await FreezerRepository(w.db).insertNew(buildBag(
          dishId: dd.id, dishName: dd.name, proteinType: dd.proteinType, splitNote: dd.splitNote, freezer: FreezerInfo.parse(dd.freezerJson), cookDay: day(12), packedOn: day(0)));
      await FreezerRepository(w.db).reconcileWithPlan();
      final b = (await FreezerRepository(w.db).byId(id))!;
      expect((b.emergencyBuffer, b.cookDay), (false, day(12)));
    });
  });


  group('R2-S2 / seed contract on the real seed', () {
    test('carne asada: the citrus is a cook-day item with its hours, never the night before; no prep session holds it', () async {
      final d = w.dishes['dish-scout-carne-asada']!;
      final items = await atThawItemsForDish(w.db, d, day(4));
      final citrus = items.where((i) => i.textEn.contains('2-4 h before cooking'));
      expect(citrus, hasLength(1));
      expect(citrus.single.onCookDay, isTrue);
      expect(items.every((i) => i.onCookDay), isTrue);
      await w.reset();
      await w.entry(day(4), 'dinner', d.id);
      for (final s in (await w.buildAll(fri)).values) {
        expect(s.result.tasks.any((t) => t.title.contains('before cooking')), isFalse);
      }
    });

    test('every dish shows each acid once (tavuk sis, anticuchos, pollo asado, katmis, gai yang)', () async {
      for (final n in ['tavuk', 'anticucho', 'pollo-asado', 'katmis', 'gai-yang']) {
        final d = w.dishes.values.firstWhere((x) => x.id.contains(n));
        final items = await atThawItemsForDish(w.db, d, day(4));
        final texts = items.map((i) => i.textEn.toLowerCase()).toList();
        for (final acid in ['vinegar', 'lime', 'lemon', 'orange']) {
          expect(texts.where((t) => t.contains('add') && t.contains(acid)).length, lessThanOrEqualTo(1), reason: '${d.id}: $acid twice in $texts');
        }
        for (final i in items) {
          expect(RegExp(r'[A-Za-z]{3,}').hasMatch(i.textAr), isFalse, reason: '${d.id}: ${i.textAr}');
        }
      }
    });
  });

  group('R2-M4 buffer dinner', () {
    test('cooking it uses the bag up and the buffer count drops', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final fr = FreezerRepository(w.db);
      for (final id in ['dish-b2', 'dish-b5']) {
        final dd = w.dishes[id]!;
        final bid = await fr.insertNew(
            buildBag(dishId: dd.id, dishName: dd.name, proteinType: dd.proteinType, splitNote: dd.splitNote, freezer: FreezerInfo.parse(dd.freezerJson), cookDay: fri, packedOn: day(-20)),
            emergency: true);
        await (w.db.update(w.db.freezerBags)..where((t) => t.id.equals(bid))).write(const FreezerBagsCompanion(cookDay: Value(null)));
      }
      expect(bufferCount(await fr.all()), 2);
      await PlanRepository(w.db).setSlot(day(6), 'dinner', 'dish-b2');
      final bag = (await fr.all()).firstWhere((x) => x.dishId == 'dish-b2');
      await fr.moveToFridge(bag.id, now: day(5));
      await DishStatusService(w.db).setStatus((await dinnerOn(day(6))).id, 'cooked');
      final after = await fr.all();
      expect(after.firstWhere((x) => x.dishId == 'dish-b2').status, 'used');
      expect(bufferCount(after), 1);
      // undoing gives it back
      await DishStatusService(w.db).setStatus((await dinnerOn(day(6))).id, 'planned');
      expect(bufferCount(await fr.all()), 2);
    });
  });

  group('R2-M5 first use late in the week', () {
    test('Wednesday: the late mid-week session carries every batch; the past sessions are not built live', () async {
      final wed = DateTime(2026, 12, 16);
      final thisFri = prepWeekStart(wed);
      for (final seed in [2, 5, 9]) {
        await w.reset();
        final draft = await draftWeek(w.db, thisFri, seed: seed, today: wed);
        for (final c in draft) {
          await w.db.into(w.db.planEntries).insert(c.copyWith(id: Value(newId())));
        }
        final repo = PrepRepository(w.db);
        final mi = await repo.midweekIndex();
        expect(nextSessionKind(thisFri, mi, wed), isNull);
        expect(effectiveNextKind(thisFri, mi, wed), 'midweek');
        // every session is past and Wednesday is still inside the week: the late window where the catch-up runs. The
        // window alone is not a reason for a Today card (R3-B1: it was shown on every Wednesday and Thursday); the
        // card needs undone work and a dinner still ahead.
        expect(isCatchUpSession(thisFri, 'midweek', mi, wed), isTrue);
        final undone = PrepSummary(taskCount: 4, doneCount: 0, built: false);
        expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: undone, dinnersAhead: true), isTrue, reason: 'first use on a Wednesday has work to catch up');
        expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: PrepSummary(taskCount: 4, doneCount: 4, built: true), dinnersAhead: true), isFalse, reason: 'a normal week: all done');
        expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: undone, dinnersAhead: false), isFalse, reason: 'no dinner is left to prepare for');
        expect(isLiveSession(thisFri, 'friday', mi, wed), isFalse);
        expect(isLiveSession(thisFri, 'midweek', mi, wed), isTrue);
        final list = await repo.computePrepList(thisFri);
        final live = await repo.liveSession(thisFri, 'midweek', now: wed);
        final offered = {for (final t in live.result.tasks) t.key};
        for (final b in list.batches.where((b) => !b.atThaw && !b.frozen)) {
          expect(offered, contains(b.taskKey), reason: 'seed $seed: ${b.name} (${b.session}) is offered in today\'s catch-up');
        }
        expect(live.caughtUp.map((p) => p.kind), containsAll(['friday', 'saturday']));
        // Friday does not carry anything
        expect((await repo.liveSession(thisFri, 'friday', now: wed)).caughtUp, isEmpty);
        final built = await repo.buildAndSave(weekStart: thisFri, kind: 'midweek', reminders: false, now: wed);
        expect(built.row.startAt, DateTime(2026, 12, 16, 19, 30), reason: 'starts this evening, not on the past session day');
        // tick the first batch: a jar is made, once
        final first = built.result.tasks.firstWhere((t) => t.key.startsWith('component:cmp-') && !t.key.endsWith('~rest'));
        await repo.setDone(built.row, first.key, true);
        await repo.setDone(built.row, first.key, true);
        final jars = await (w.db.select(w.db.prepBatches)..where((t) => t.deleted.equals(false))).get();
        expect(jars.length, 1);
      }
    });

    test('a normal week is unchanged: Friday morning the next session is Friday', () async {
      expect(effectiveNextKind(fri, 4, day(-1)), 'friday');
      expect(effectiveNextKind(fri, 4, day(2)), 'midweek');
      expect(effectiveNextKind(fri, 4, day(7)), isNull, reason: 'next week: no catch-up for a week that is over');
      expect(isCatchUpSession(fri, 'midweek', 4, day(2)), isFalse);
    });
  });

  group('R2-C5 confirm on a Saturday', () {
    test('Friday is not built as a live session; Saturday and mid-week are', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final sat = day(1);
      planClock = () => sat;
      try {
        final r = await SwipeRepository(w.db).confirmCurrent(fri, reminders: false);
        final repo = PrepRepository(w.db);
        expect(await repo.sessionFor(fri, 'friday'), isNull, reason: 'Friday is past: its work is the Saturday catch-up');
        expect(await repo.sessionFor(sat, 'saturday'), isNotNull);
        expect(r.builtSessions, containsAll(['saturday', 'midweek']));
        expect(r.builtSessions, isNot(contains('friday')));
      } finally {
        planClock = () => DateTime(2026, 12, 12);
      }
    });
  });

  group('R2-M2 ticking never makes a duplicate batch', () {
    test('Friday fully ticked, then everything Saturday and mid-week offers is ticked: one jar per batch key', () async {
      final repo = PrepRepository(w.db);
      final dup = <String>[];
      for (var seed = 0; seed < 8; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final built = await w.buildAll(fri);
        await tickAll(repo, built['friday']!);
        final sat = await repo.buildAndSave(weekStart: fri, kind: 'saturday', reminders: false, now: day(1));
        await tickAll(repo, sat);
        final mid = await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: day(1));
        await tickAll(repo, mid);
        final seen = <String, String>{};
        for (final b in await (w.db.select(w.db.prepBatches)..where((t) => t.deleted.equals(false))).get()) {
          final key = b.id.replaceFirst(RegExp(r'^pb-[^-]+-[^-]+-[^-]+-[^-]+-[^-]+-'), '');
          final k = '${b.componentId}|${b.location}|${key.split('@').last.replaceAll('~frozen', '')}';
          if (seen.containsKey(k) && seen[k] != b.id) dup.add('seed $seed: ${b.name} (${b.location}) made twice: ${seen[k]} and ${b.id}');
          seen[k] = b.id;
        }
      }
      expect(dup, isEmpty, reason: dup.take(5).join('\n'));
    });
  });

  group('R2-M6 a ticked component whose need grew gets a top-up', () {
    test('the difference is offered in the next session; ticking it adds one jar and ends the offer', () async {
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-c-seabass-herb-butter');
      final repo = PrepRepository(w.db);
      final built = await w.buildAll(fri);
      for (final k in sessionKinds) {
        await tickAll(repo, built[k]!);
      }
      final before = (await w.db.select(w.db.prepBatches).get()).where((b) => b.componentId == 'cmp-baladi-dressing' && !b.deleted).fold<double>(0, (a, b) => a + b.qty);
      await w.entry(day(3), 'dinner', 'dish-a4');
      // R5-B3: one added dinner, so the top-up fits Tuesday next to the coat / bag tasks the fitter now never drops
      // (with two added dinners it is named in "too much for Tuesday" instead, see the next test)
      final need = (await repo.computePrepList(fri)).batches.where((b) => b.componentId == 'cmp-baladi-dressing' && !b.isTopUp).fold<double>(0, (a, b) => a + b.needQty);
      expect(need, greaterThan(before + 5));
      final live = await repo.liveSession(fri, 'midweek', now: day(2));
      final top = live.result.tasks.where((t) => t.key.contains('cmp-baladi-dressing') && t.key.contains(topUpSuffix)).toList();
      expect(top, hasLength(1), reason: 'one top-up task for the shortfall');
      expect(top.single.title, startsWith('Top up'));
      final batch = live.list.batches.firstWhere((b) => b.isTopUp && b.componentId == 'cmp-baladi-dressing');
      expect(batch.qty, closeTo(need - before, 1));
      // build the mid-week session, tick the top-up: the jar total now covers the need
      final mid = await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: day(2));
      await repo.setDone(mid.row, top.single.key, true);
      final jars = (await w.db.select(w.db.prepBatches).get()).where((b) => b.componentId == 'cmp-baladi-dressing' && !b.deleted).toList();
      expect(jars.fold<double>(0, (a, b) => a + b.qty), greaterThanOrEqualTo(need - 0.5));
      final again = await repo.liveSession(fri, 'midweek', now: day(2));
      expect(again.list.batches.where((b) => b.isTopUp && b.componentId == 'cmp-baladi-dressing'), isEmpty, reason: 'nothing more to top up');
      final topJar = jars.firstWhere((b) => b.id.endsWith(topUpSuffix));
      expect(topJar.useBy.isAfter(topJar.madeOn), isTrue, reason: 'the top-up jar keeps a shelf life');
    });

    test('a dinner cooked from the jar is not a shortfall', () async {
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-c-seabass-herb-butter');
      await w.entry(day(3), 'dinner', 'dish-a4');
      final repo = PrepRepository(w.db);
      final built = await w.buildAll(fri);
      for (final k in sessionKinds) {
        await tickAll(repo, built[k]!);
      }
      await DishStatusService(w.db).setStatus((await dinnerOn(day(1))).id, 'cooked');
      final live = await repo.liveSession(fri, 'midweek', now: day(2));
      expect(live.list.batches.where((b) => b.isTopUp), isEmpty);
    });
  });

  group('R2-C1 Moved from Today is the one move-to-fridge', () {
    test('use-by is the thaw date (raw chicken +2, raw fish +1) and the thaw day is stored', () async {
      await w.reset();
      final fr = FreezerRepository(w.db);
      final chicken = w.dishes.values.firstWhere((d) => d.proteinType == 'chicken' && d.mealType == 'dinner');
      final fish = w.dishes.values.firstWhere((d) => d.proteinType == 'fish' && d.mealType == 'dinner');
      final ids = <String>[];
      for (final d in [chicken, fish]) {
        ids.add(await fr.insertNew(buildBag(
            dishId: d.id, dishName: d.name, proteinType: d.proteinType, splitNote: d.splitNote, freezer: FreezerInfo.parse(d.freezerJson), cookDay: day(5), packedOn: day(0))));
      }
      final today = day(4);
      for (final id in ids) {
        await markBagMoved(w.db, id, now: today);
      }
      final c = (await fr.byId(ids[0]))!;
      final f = (await fr.byId(ids[1]))!;
      expect((c.status, c.location), ('thawing', 'fridge'));
      expect(dateOnly(c.useBy!), day(6));
      expect(dateOnly(f.useBy!), day(5));
      expect(await getSetting(w.db, thawedKey(c.id)), isNotNull, reason: 'the card says "Thawed today"');
    });
  });

  group('R2-C3 the at-thaw card follows any plan change of the day', () {
    test('swapping two days with the same row count changes the items', () async {
      await w.reset();
      DateTime tue = day(4), wed = day(5);
      Dish? withItems, without;
      for (final d in w.dishes.values.where((d) => d.mealType == 'dinner' && d.status == 'active')) {
        final n = (await atThawItemsForDish(w.db, d, tue)).length;
        if (n > 0) withItems ??= d;
        if (n == 0) without ??= d;
      }
      expect(withItems, isNotNull);
      expect(without, isNotNull);
      await w.entry(tue, 'dinner', withItems!.id);
      await w.entry(wed, 'dinner', without!.id);
      final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
      addTearDown(c.dispose);
      c.listen(atThawItemsProvider(tue), (_, __) {});
      c.listen(atThawItemsProvider(wed), (_, __) {});
      Future<List<AtThawItem>> settle(DateTime d, bool Function(List<AtThawItem>) ok) async {
        for (var i = 0; i < 100; i++) {
          final v = c.read(atThawItemsProvider(d)).value;
          if (v != null && ok(v)) return v;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        return c.read(atThawItemsProvider(d)).value ?? const [];
      }

      expect((await settle(tue, (v) => v.isNotEmpty)).isNotEmpty, isTrue);
      await PlanRepository(w.db).swapDays(tue, wed, 'dinner');
      expect(await settle(tue, (v) => v.isEmpty), isEmpty, reason: 'Tuesday no longer holds the dish with the marinade');
      expect((await settle(wed, (v) => v.isNotEmpty)).isNotEmpty, isTrue);
    });
  });

  group('R2-C6 undoing a cooked dinner', () {
    test('a dinner cooked from no bag does not give back another day\'s used bag', () async {
      await w.reset();
      final dd = w.dishes['dish-b2']!;
      final fr = FreezerRepository(w.db);
      // Tuesday's bag was used by Tuesday's dinner
      final tue = await fr.insertNew(buildBag(
          dishId: dd.id, dishName: dd.name, proteinType: dd.proteinType, splitNote: dd.splitNote, freezer: FreezerInfo.parse(dd.freezerJson), cookDay: day(4), packedOn: day(0)));
      await fr.markUsed(tue);
      // Wednesday the same dish is cooked fresh: no bag, nothing used
      await w.entry(day(5), 'dinner', dd.id);
      final e = await dinnerOn(day(5));
      await DishStatusService(w.db).setStatus(e.id, 'cooked');
      expect(await getSetting(w.db, consumedKey(e.id)), isNotNull, reason: 'an empty record is still written');
      await DishStatusService(w.db).setStatus(e.id, 'planned');
      expect((await fr.byId(tue))!.status, 'used', reason: 'Tuesday\'s bag stays used');
    });

    test('a dinner that used its own bag gets exactly that bag back', () async {
      await w.reset();
      final dd = w.dishes['dish-b2']!;
      final fr = FreezerRepository(w.db);
      final id = await fr.insertNew(buildBag(
          dishId: dd.id, dishName: dd.name, proteinType: dd.proteinType, splitNote: dd.splitNote, freezer: FreezerInfo.parse(dd.freezerJson), cookDay: day(5), packedOn: day(0)));
      await w.entry(day(5), 'dinner', dd.id);
      final e = await dinnerOn(day(5));
      await DishStatusService(w.db).setStatus(e.id, 'cooked');
      expect((await fr.byId(id))!.status, 'used');
      await DishStatusService(w.db).setStatus(e.id, 'planned');
      expect((await fr.byId(id))!.status, isNot('used'));
    });
  });
}
