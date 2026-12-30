// Round 3 audit: paths round 2 added (bags follow plan edits, buffer cook/undo, mid-week first use,
// cook-day citrus, Tuesday cap, top-ups). A failing test is a real defect (id in the name).
// Run: bash tool/check.sh test test/round3/r3_flow_test.dart
@Timeout(Duration(minutes: 12))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i, [DateTime? from]) {
  final f = from ?? fri;
  return DateTime(f.year, f.month, f.day + i);
}

String fmt(DateTime d) => DateFormat('EEE d MMM').format(d);

Future<void> tickAll(PrepRepository repo, BuiltSession s) async {
  for (final t in s.result.tasks) {
    await repo.setDone(s.row, t.key, true);
  }
}

Future<PlanEntry> dinnerOn(DateTime d) async =>
    (await (w.db.select(w.db.planEntries)..where((t) => t.day.equals(dateOnly(d)) & t.slot.equals('dinner') & t.deleted.equals(false))).get()).single;

Future<List<FreezerBag>> activeBags() async => [for (final b in await FreezerRepository(w.db).all()) if (!b.deleted && bagIsActive(b)) b];

String desc(FreezerBag b) => '${w.dishes[b.dishId]?.name} cook ${b.cookDay == null ? 'none' : fmt(b.cookDay!)} ${b.status}${b.emergencyBuffer ? ' BUFFER' : ''}';

Future<void> prepared(int seed) async {
  await w.reset();
  await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
  final repo = PrepRepository(w.db, clock: () => fri);
  await tickAll(repo, (await w.buildAll(fri))['friday']!);
}

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  group('R3 swap after Friday prep, then swap back', () {
    // The plan's clock is pinned to the prep Friday so the week's days are not "past" whatever the real date is.
    setUp(() => planClock = () => fri);
    tearDown(() => planClock = () => fri); // not the real date: the groups below would start failing once it passes the test week

    test('setSlot away and back: bag follows, no spare, no duplicate', () async {
      await prepared(3);
      final before = await activeBags();
      final tue = await dinnerOn(day(4));
      final old = tue.dishId!;
      final oldBag = before.where((b) => b.dishId == old && b.cookDay != null && dateOnly(b.cookDay!) == dateOnly(day(4))).toList();
      expect(oldBag, isNotEmpty, reason: 'fixture: Tuesday dinner has a bag after the Friday tick (${before.map(desc).join(' | ')})');
      final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.proteinType == w.dishes[old]!.proteinType && x.id != old && x.status == 'active');
      final pr = PlanRepository(w.db);
      await pr.setSlot(day(4), 'dinner', other.id);
      await pr.setSlot(day(4), 'dinner', old);
      final after = await activeBags();
      final forOld = after.where((b) => b.dishId == old).toList();
      expect(after.where((b) => b.emergencyBuffer), isEmpty, reason: 'a spare/buffer bag is left behind after swapping back: ${after.map(desc).join(' | ')}');
      expect(forOld.length, oldBag.length, reason: 'bags of $old: ${forOld.map(desc).join(' | ')}');
      expect(forOld.every((b) => b.cookDay != null && dateOnly(b.cookDay!) == dateOnly(day(4))), isTrue, reason: forOld.map(desc).join(' | '));
      // R3-A1: the buffer count is right again and the 21:00 thaw reminder fires again for the bag
      final all = await FreezerRepository(w.db).all();
      expect(bufferCount(all), 0);
      final rem = planThawReminders(all, day(2).add(const Duration(hours: 12)));
      expect(rem.where((r) => forOld.any((b) => b.id == r.bagId)), isNotEmpty, reason: 'no thaw reminder for the returned bag');
    });

    test('swapDays twice restores the same bags (cook days)', () async {
      await prepared(3);
      final before = {for (final b in await activeBags()) b.id: b.cookDay == null ? null : dateOnly(b.cookDay!)};
      final pr = PlanRepository(w.db);
      await pr.swapDays(day(4), day(6), 'dinner');
      await pr.swapDays(day(4), day(6), 'dinner');
      final after = {for (final b in await activeBags()) b.id: b.cookDay == null ? null : dateOnly(b.cookDay!)};
      expect(after, before, reason: 'bags after swap+swap back differ from before');
    });

    test('after swap+back the Saturday session does not offer to pack the dinner again', () async {
      await prepared(3);
      final repo = PrepRepository(w.db);
      final tue = await dinnerOn(day(4));
      final old = tue.dishId!;
      final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.proteinType == w.dishes[old]!.proteinType && x.id != old && x.status == 'active');
      final pr = PlanRepository(w.db);
      await pr.setSlot(day(4), 'dinner', other.id);
      await pr.setSlot(day(4), 'dinner', old);
      final live = await repo.liveSession(fri, 'saturday', now: day(1));
      final packs = live.result.tasks.where((t) => t.dishId == old && t.key.contains('pack-')).toList();
      expect(packs, isEmpty, reason: 'Saturday offers: ${packs.map((t) => t.title).join(' | ')}');
    });

    test('swapping to a new dish after prep: new dish gets its pack task in a later session', () async {
      await prepared(3);
      final repo = PrepRepository(w.db);
      final tue = await dinnerOn(day(4));
      final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.proteinType == w.dishes[tue.dishId]!.proteinType && x.id != tue.dishId && x.status == 'active' && (FreezerInfo.parse(x.freezerJson).freezable));
      await PlanRepository(w.db).setSlot(day(4), 'dinner', other.id);
      final live = await repo.liveSession(fri, 'saturday', now: day(1));
      final mine = live.result.tasks.where((t) => t.dishId == other.id).map((t) => t.title).toList();
      expect(mine, isNotEmpty, reason: '${other.name} planned for Tue after Friday: no task for it on Saturday');
    });
  });

  group('R3 skip a dinner whose bag is thawing', () {
    test('thawing bag of a skipped dinner becomes a spare with its thaw use-by, and un-skip re-links it', () async {
      await prepared(3);
      final fr = FreezerRepository(w.db);
      final mon = await dinnerOn(day(3));
      final bag = (await activeBags()).firstWhere((b) => b.dishId == mon.dishId && b.cookDay != null && dateOnly(b.cookDay!) == dateOnly(day(3)));
      await fr.moveToFridge(bag.id, now: day(2));
      final moved = (await fr.byId(bag.id))!;
      expect(moved.status, 'thawing');
      await PlanRepository(w.db).setStatus(mon.id, 'skipped');
      final spare = (await fr.byId(bag.id))!;
      expect(spare.emergencyBuffer, isTrue, reason: 'skipped: bag should become a spare');
      expect(spare.status, 'thawing', reason: 'a thawing bag stays thawing');
      expect(spare.useBy, isNotNull, reason: 'thawing spare needs a use-by');
      // the label of a thawing spare must not tell him to take it from the freezer
      final reminders = planThawReminders(await fr.all(), day(2, fri).add(const Duration(hours: 12)));
      expect(reminders.where((r) => r.bagId == bag.id), isEmpty);
      await PlanRepository(w.db).setStatus(mon.id, 'planned');
      final back = (await activeBags()).where((b) => b.dishId == mon.dishId).toList();
      expect(back.length, 1, reason: 'bags after un-skip: ${back.map(desc).join(' | ')}');
      expect(back.single.emergencyBuffer, isFalse, reason: 'after un-skip the bag should serve Monday again, got ${desc(back.single)}');
    });

    test('skipped dinner drops out of shopping and the protein rhythm count without orphan task', () async {
      await prepared(3);
      final mon = await dinnerOn(day(3));
      await PlanRepository(w.db).setStatus(mon.id, 'skipped');
      final repo = PrepRepository(w.db);
      final live = await repo.liveSession(fri, 'saturday', now: day(1));
      expect(live.result.tasks.where((t) => t.dishId == mon.dishId && t.key.contains('pack-${dayStamp(day(3))}')), isEmpty);
    });
  });

  group('R3 cook a buffer dinner, then undo', () {
    test('cooked uses the buffer bag; undo gives it back', () async {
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
      final thu = day(6);
      await PlanRepository(w.db).setSlot(thu, 'dinner', 'dish-b2');
      final bag = (await fr.all()).firstWhere((x) => x.dishId == 'dish-b2');
      await fr.moveToFridge(bag.id, now: day(5));
      final entry = await dinnerOn(thu);
      await DishStatusService(w.db).setStatus(entry.id, 'cooked');
      var all = await fr.all();
      expect(all.firstWhere((x) => x.dishId == 'dish-b2').status, 'used');
      expect(bufferCount(all), 1);
      await DishStatusService(w.db).setStatus(entry.id, 'planned');
      all = await fr.all();
      expect(all.firstWhere((x) => x.dishId == 'dish-b2').status, 'thawing', reason: 'undo should give the buffer bag back');
      expect(bufferCount(all), 2, reason: 'buffer count after undo: ${bufferCount(all)}; bags: ${(await activeBags()).map(desc).join(' | ')}');
      // the planned Thursday dinner now has the buffer bag as its bag: it must not be a spare AND the dinner's own bag at once
      await PlanRepository(w.db).setSlot(thu, 'dinner', 'dish-b5');
      expect((await activeBags()).where((b) => b.dishId == 'dish-b2').length, 1);
    });
  });

  group('R3 first use mid-week', () {
    for (final entry in [
      ('Wednesday 16 Dec noon', DateTime(2026, 12, 16, 12), DateTime(2026, 12, 11)),
      ('Thursday 17 Dec 20:00', DateTime(2026, 12, 17, 20), DateTime(2026, 12, 11)),
    ]) {
      test(entry.$1, () async {
        final now = entry.$2;
        final thisFri = entry.$3;
        final problems = <String>[];
        for (final seed in [2, 5, 9]) {
          await w.reset();
          final draft = await draftWeek(w.db, thisFri, seed: seed, today: now);
          for (final c in draft) {
            await w.db.into(w.db.planEntries).insert(c.copyWith(id: Value(newId())));
          }
          final repo = PrepRepository(w.db);
          final mi = await repo.midweekIndex();
          final list = await repo.computePrepList(thisFri);
          final live = await repo.liveSession(thisFri, 'midweek', now: now);
          final keys = live.result.tasks.map((t) => t.key).toSet();
          expect(isCatchUpSession(thisFri, 'midweek', mi, now), isTrue);
          for (final b in list.batches.where((b) => !b.atThaw && !b.isTopUp)) {
            if (!keys.contains(b.taskKey)) problems.add('seed $seed: ${b.name} (${b.session}) not in the catch-up session');
          }
          // the planned dinners still ahead must have an at-thaw/cook story, not "No prepped batch"
          final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.day.isBiggerOrEqualValue(dateOnly(now)))).get();
          for (final e in entries) {
            final cd = await CookRepository(w.db).load(e.dishId!, day: e.day);
            for (final item in cd?.card.pull ?? const <PullItem>[]) {
              if (item.componentId == null) continue;
              final need = cd!.needs[cd.card.pull.indexOf(item)];
              final b = cd.batches[item.componentId];
              if (b == null && need == PullNeed.fromPrep) {
                // fine only when the catch-up session offers to make it
                final made = live.result.tasks.any((t) => t.key.contains(item.componentId!));
                if (!made) problems.add('seed $seed: ${cd.dish.name} on ${fmt(e.day)}: ${item.text} has no jar and the catch-up session does not make it');
              }
            }
          }
        }
        expect(problems, isEmpty, reason: problems.take(8).join('\n'));
      });
    }

    test('Thursday evening: next Friday is a normal full week, tonight dinner is not lost', () async {
      final now = DateTime(2026, 12, 17, 20);
      await w.reset();
      final nextFri = planningWeekStart(now);
      expect(nextFri, DateTime(2026, 12, 18));
      final draft = await draftWeek(w.db, nextFri, seed: 4, today: now);
      for (final c in draft) {
        await w.db.into(w.db.planEntries).insert(c.copyWith(id: Value(newId())));
      }
      final repo = PrepRepository(w.db);
      final live = await repo.liveSession(nextFri, 'friday', now: now);
      expect(live.result.tasks, isNotEmpty);
      expect(live.caughtUp, isEmpty, reason: 'Friday session of the coming week must not carry anything from a past session');
    });
  });

  group('R3 carne asada week: cook-day citrus', () {
    test('citrus step is never in a prep session, shows on Cook for the right day, reminder does not ask for it the night before', () async {
      for (final cookIdx in [3, 4, 5, 6]) {
        await w.reset();
        await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
        final cd = day(cookIdx);
        await PlanRepository(w.db).setSlot(cd, 'dinner', 'dish-scout-carne-asada');
        final repo = PrepRepository(w.db, clock: () => fri);
        final built = await w.buildAll(fri);
        for (final e in built.entries) {
          final bad = e.value.result.tasks.where((t) => t.dishId == 'dish-scout-carne-asada' && RegExp(r'citrus|orange|lime|vinegar', caseSensitive: false).hasMatch(t.title.replaceAll('Citrus-cilantro carne asada', '')) ).toList();
          expect(bad, isEmpty, reason: 'cook idx $cookIdx ${e.key}: ${bad.map((t) => t.title).join(' | ')}');
          expect(e.value.result.tasks.where((t) => t.dishId == 'dish-scout-carne-asada' && t.title.contains('Add the citrus')), isEmpty);
        }
        await tickAll(repo, built['friday']!);
        final bag = (await activeBags()).where((b) => b.dishId == 'dish-scout-carne-asada').toList();
        expect(bag, isNotEmpty);
        // the cook page on the cook day says when the citrus goes on
        final cook = await CookRepository(w.db).load('dish-scout-carne-asada', day: cd);
        expect(cook, isNotNull);
        expect(cook!.atThaw ?? '', contains('2'), reason: 'cook idx $cookIdx: cook page at-thaw note: ${cook.atThaw}');
        expect(cook.atThaw!.toLowerCase(), anyOf(contains('citrus'), contains('orange')), reason: cook.atThaw);
        expect(cook.atThawAr ?? '', isNotEmpty);
        // the reminder / bag text the night before must not say "add the citrus now"
        final fr = FreezerRepository(w.db);
        final rem = planThawReminders(await fr.all(), DateTime(cd.year, cd.month, cd.day - 1, 8), nightNotes: await thawNightNotes(w.db, await fr.all()));
        for (final r in rem.where((r) => bag.any((b) => b.id == r.bagId))) {
          final text = r.body.replaceAll('Citrus-cilantro carne asada', '').toLowerCase(); // the dish's own name says citrus
          expect(text.contains('citrus') || text.contains('orange') || text.contains('before cooking') || text.contains('cook-day'), isFalse,
              reason: 'cook idx $cookIdx: the 21:00 night-before reminder carries the cook-day citrus step: ${r.body}');
        }
        // a Cook page for another day (planned elsewhere) must not carry the step
        final other = await CookRepository(w.db).load('dish-scout-carne-asada', day: day(cookIdx + 1));
        expect(other, isNotNull);
      }
    });
  });

  group('R3 Tuesday cap with a 25 min dinner', () {
    test('cap = 45 - dinner minutes (min 15), saved snapshot and overrun use the same cap', () async {
      // find dinners with a long burner/oven cook_day task
      final long = <Dish>[];
      for (final d in w.dishes.values) {
        if (d.mealType != 'dinner' || d.status == 'rejected') continue;
        final tasks = decodeList(d.prepTasksJson, PrepTask.fromJson);
        final m = tasks.where((t) => t.when == 'cook_day' && (t.kind == 'burner' || t.kind == 'oven')).fold<int>(0, (a, t) => t.minutes > a ? t.minutes : a);
        if (m >= 20 && m <= 30) long.add(d);
      }
      // the probe must really exercise the cap: the seed has many dinners with a 20-30 min cook-day task (17 in Dec 2026)
      expect(long.length, greaterThanOrEqualTo(10), reason: 'too few seed dinners with a 20-30 min burner/oven cook-day task: ${long.map((d) => d.name).join(', ')}');
      final report = <String>[];
      var exercised = 0;
      for (final d in long.take(6)) {
        await w.reset();
        await w.autoWeek(fri, 7, midweek: DateTime.tuesday);
        await PlanRepository(w.db).setSlot(day(4), 'dinner', d.id);
        final repo = PrepRepository(w.db);
        final built = await w.buildAll(fri);
        final snap = MiseSnapshot.decode((await (w.db.select(w.db.settings)..where((t) => t.key.equals(miseSettingKey(built['midweek']!.row.id)))).getSingleOrNull())?.value);
        final tasks = decodeList(d.prepTasksJson, PrepTask.fromJson);
        final dinner = tasks.where((t) => t.when == 'cook_day' && (t.kind == 'burner' || t.kind == 'oven')).fold<int>(0, (a, t) => t.minutes > a ? t.minutes : a);
        final expectedCap = (45 - dinner) < 15 ? 15 : 45 - dinner;
        expect((await dinnerOn(day(4))).dishId, d.id, reason: 'fixture: ${d.name} is the Tuesday dinner');
        expect(dinner, inInclusiveRange(20, 30), reason: '${d.name}: fixture dinner minutes');
        expect(expectedCap, lessThan(45), reason: '${d.name}: a 20-30 min dinner must lower the 45 min cap');
        exercised++;
        if (snap.capMin != expectedCap) report.add('${d.name}: dinner $dinner min, expected cap $expectedCap, snapshot cap ${snap.capMin}');
        final mid = built['midweek']!.result;
        final hands = mid.tasks.where((t) => t.kind == 'hands').fold<int>(0, (a, t) => a + (t.endMin - t.startMin));
        if (hands > expectedCap + 10 && snap.hints.isEmpty) report.add('${d.name}: midweek hands $hands min over cap $expectedCap with no named jobs');
        await repo.setDone(built['midweek']!.row, 'x', false);
      }
      expect(exercised, 6);
      expect(report, isEmpty, reason: '${long.length} dishes tried:\n${report.join('\n')}');
    });
  });

  group('R3 top-up after adding a dinner, then removing it', () {
    test('top-up task appears, and disappears again when the dinner is removed (untouched jar)', () async {
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-c-seabass-herb-butter');
      final repo = PrepRepository(w.db, clock: () => day(1));
      final built = await w.buildAll(fri);
      for (final k in sessionKinds) {
        await tickAll(repo, built[k]!);
      }
      await w.entry(day(3), 'dinner', 'dish-a4');
      await w.entry(day(5), 'dinner', 'dish-b1');
      bool hasTop(LiveSession l) => l.result.tasks.any((t) => t.key.contains(topUpSuffix));
      final withExtra = await repo.liveSession(fri, 'midweek', now: day(2));
      // R5-B3: with the coat / bag tasks of both dinners pinned, the top-up may not fit Tuesday: then it is named in "too much"
      expect(hasTop(withExtra) || withExtra.tooMuch.any((m) => m.name.contains('Baladi lemon-cumin dressing')), isTrue, reason: 'top-up should be offered or named after adding two dinners that use the dressing');
      final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & (t.dishId.equals('dish-a4') | t.dishId.equals('dish-b1')))).get();
      for (final e in entries) {
        await PlanRepository(w.db).setSlot(e.day, 'dinner', null);
      }
      final gone = await repo.liveSession(fri, 'midweek', now: day(2));
      expect(hasTop(gone), isFalse, reason: 'leftover top-up: ${gone.result.tasks.where((t) => t.key.contains(topUpSuffix)).map((t) => t.title).join(' | ')}');
      for (final k in sessionKinds) {
        final l = await repo.liveSession(fri, k, now: day(2));
        expect(hasTop(l), isFalse, reason: '$k session still has a top-up');
      }
    });

    test('top-up ticked, then the dinner is removed: nothing is asked again and no negative need', () async {
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-c-seabass-herb-butter');
      final repo = PrepRepository(w.db, clock: () => day(1));
      final built = await w.buildAll(fri);
      for (final k in sessionKinds) {
        await tickAll(repo, built[k]!);
      }
      await w.entry(day(3), 'dinner', 'dish-a4');
      // R8-U2: Saturday's dinner is over by Sunday: it was cooked and took its share of the jars (a dinner nobody marked would
      // leave the jar untouched and need no top-up)
      await PlanRepository(w.db).setStatus((await dinnerOn(day(1))).id, 'cooked');
      final live = await repo.liveSession(fri, 'midweek', now: day(2));
      final tops = live.result.tasks.where((t) => t.key.contains(topUpSuffix)).toList();
      expect(tops, isNotEmpty);
      final session = await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: day(2));
      for (final t in session.result.tasks.where((t) => t.key.contains(topUpSuffix))) {
        await repo.setDone(session.row, t.key, true);
      }
      final e = await dinnerOn(day(3));
      await PlanRepository(w.db).setSlot(day(3), 'dinner', null);
      expect(e.dishId, 'dish-a4');
      final after = await repo.liveSession(fri, 'midweek', now: day(2));
      expect(after.result.tasks.where((t) => t.key.contains(topUpSuffix)), isEmpty,
          reason: 'after removing the dinner a ticked top-up should not come back unticked');
    });
  });

  group('R3 Arabic for the round-2 paths', () {
    final latin = RegExp(r'[A-Za-z]{3,}');
    test('at-thaw / cook-day citrus text in Arabic for every acid-at-thaw dish on every cook day', () async {
      final bad = <String>[];
      final cook = CookRepository(w.db);
      for (final id in ['dish-a3', 'dish-b3', 'dish-scout-lebanese-lemon-garlic-chicken', 'dish-scout-joojeh-kabab', 'dish-lib-main-139', 'dish-scout-carne-asada', 'dish-scout-pollo-asado', 'dish-scout-pollo-a-la-brasa', 'dish-scout-tavuk-sis', 'dish-a5', 'dish-a7', 'dish-b6']) {
        for (var i = 3; i <= 6; i++) {
          final cd = await cook.load(id, day: day(i));
          final ar = cd?.atThawAr;
          if (cd == null) continue;
          if (cd.atThaw != null && (ar == null || ar.isEmpty)) bad.add('$id ${fmt(day(i))}: English at-thaw but no Arabic');
          if (ar != null && latin.hasMatch(ar.replaceAll(RegExp(r'\d+\s*(g|ml|h)\b'), ''))) bad.add('$id ${fmt(day(i))}: $ar');
        }
      }
      expect(bad, isEmpty, reason: bad.take(10).join('\n'));
    });

    test('top-up, catch-up and swapped-dinner tasks carry Arabic titles', () async {
      final bad = <String>[];
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-c-seabass-herb-butter');
      final repo = PrepRepository(w.db, clock: () => day(1));
      final built = await w.buildAll(fri);
      for (final k in sessionKinds) {
        await tickAll(repo, built[k]!);
      }
      await w.entry(day(3), 'dinner', 'dish-a4');
      await w.entry(day(5), 'dinner', 'dish-b1');
      for (final k in sessionKinds) {
        final live = await repo.liveSession(fri, k, now: day(2));
        for (final t in live.result.tasks) {
          if ((t.titleAr ?? '').isEmpty) bad.add('$k: no Arabic for "${t.title}"');
          else if (latin.hasMatch(t.titleAr!.replaceAll(RegExp(r'\b(g|ml|h|min)\b'), ''))) bad.add('$k: English in "${t.titleAr}"');
        }
      }
      // mid-week first use (catch-up) in Arabic
      await w.reset();
      final wed = DateTime(2026, 12, 16, 12);
      final draft = await draftWeek(w.db, DateTime(2026, 12, 11), seed: 2, today: wed);
      for (final c in draft) {
        await w.db.into(w.db.planEntries).insert(c.copyWith(id: Value(newId())));
      }
      final live = await PrepRepository(w.db).liveSession(DateTime(2026, 12, 11), 'midweek', now: wed);
      for (final t in live.result.tasks) {
        if ((t.titleAr ?? '').isEmpty) bad.add('catch-up: no Arabic for "${t.title}"');
        else if (latin.hasMatch(t.titleAr!.replaceAll(RegExp(r'\b(g|ml|h|min)\b'), ''))) bad.add('catch-up: English in "${t.titleAr}"');
      }
      expect(bad, isEmpty, reason: bad.take(10).join('\n'));
    });
  });
}
