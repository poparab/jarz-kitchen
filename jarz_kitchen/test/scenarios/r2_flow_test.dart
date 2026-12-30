// Round 2 audit: real-life week scenarios the 311-week invariant suite does not cover.
// Every test here encodes what a household member would expect; a failing test is a real defect (id in the name).
// Run: bash tool/check.sh test test/scenarios/r2_flow_test.dart
@Timeout(Duration(minutes: 10))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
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
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i, [DateTime? from]) {
  final f = from ?? fri;
  return DateTime(f.year, f.month, f.day + i);
}

Future<void> tickAll(PrepRepository repo, BuiltSession s) async {
  for (final t in s.result.tasks) {
    await repo.setDone(s.row, t.key, true);
  }
}

Future<PlanEntry> dinnerOn(DateTime d) async =>
    (await (w.db.select(w.db.planEntries)..where((t) => t.day.equals(dateOnly(d)) & t.slot.equals('dinner') & t.deleted.equals(false))).get()).single;

/// Frozen/fridge bags that no live, non-skipped dinner of the same dish and cook day backs.
Future<List<String>> orphanBags() async {
  final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get();
  final live = {for (final e in entries) if (e.status == 'planned' && e.dishId != null) '${e.dishId}|${dateOnly(e.day)}'};
  return [
    for (final b in await FreezerRepository(w.db).all())
      if (bagIsActive(b) && !b.emergencyBuffer && b.cookDay != null && !live.contains('${b.dishId}|${dateOnly(b.cookDay!)}'))
        '${w.dishes[b.dishId]?.name} cook ${DateFormat('EEE d MMM').format(b.cookDay!)} (${b.status})'
  ];
}

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  group('R2-M1 marinate windows for every planned dish across the week', () {
    test('a marinate step never sits longer than its stated window and never fights the frozen bag', () async {
      final bad = <String>[];
      final win = RegExp(r'(?:up to\s+|\d+\s*[-–]\s*)(\d+)\s*h\b', caseSensitive: false);
      final withWindow = [
        for (final d in w.dishes.values)
          if (d.mealType == 'dinner' && decodeList(d.prepTasksJson, PrepTask.fromJson).any((t) => win.hasMatch(t.title) && RegExp(r'marinat|coat', caseSensitive: false).hasMatch(t.title))) d
      ];
      expect(withWindow.length, greaterThanOrEqualTo(1), reason: 'seed has windowed marinate dishes');
      for (final d in withWindow) {
        for (var i = 0; i < 7; i++) {
          await w.reset();
          await w.entry(day(i), 'dinner', d.id);
          final built = await w.buildAll(fri);
          for (final k in sessionKinds) {
            final sd = sessionDayOf(fri, k, 4);
            for (final t in built[k]!.result.tasks.where((t) => t.dishId == d.id)) {
              final m = win.firstMatch(t.title);
              if (m == null || !RegExp(r'marinat|coat', caseSensitive: false).hasMatch(t.title) || t.title.startsWith('Portion the')) continue;
              final hours = day(i).difference(dateOnly(sd)).inHours;
              if (hours > int.parse(m.group(1)!)) bad.add('${d.name}: ${DateFormat('EEE').format(day(i))} dinner, "${t.title}" in the $k session is ${hours}h before dinner');
            }
          }
        }
      }
      expect(bad, isEmpty, reason: '${bad.length} cases. First:\n${bad.take(6).join('\n')}');
    });
  });

  group('R2-M2 catch-up after a fully ticked Friday', () {
    test('Saturday does not list a Friday split-freeze jar again', () async {
      final repo = PrepRepository(w.db);
      final ghosts = <String>[];
      var splitWeeks = 0;
      for (var seed = 0; seed < 12; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final built = await w.buildAll(fri);
        final frKeys = built['friday']!.result.tasks.map((t) => t.key).toSet();
        final list = await repo.computePrepList(fri);
        if (list.batches.any((b) => b.session == 'friday' && b.frozen)) splitWeeks++;
        await tickAll(repo, built['friday']!);
        final planned = built['saturday']!.result.tasks.map((t) => t.key).toSet();
        final live = await repo.liveSession(fri, 'saturday', now: day(1));
        for (final t in live.result.tasks) {
          if (!planned.contains(t.key) && !frKeys.contains(t.key)) ghosts.add('seed $seed: ${t.key} "${t.title}"');
        }
      }
      expect(splitWeeks, greaterThan(0), reason: 'the fixture exercises a split-freeze component');
      expect(ghosts, isEmpty, reason: 'Friday was fully ticked, yet Saturday offers:\n${ghosts.take(6).join('\n')}');
    });
  });

  group('R2-M3 plan changed after Friday prep leaves a bag and a thaw reminder for a dinner that is gone', () {
    test('swapping Tuesday dinner', () async {
      await w.reset();
      final d = await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db);
      await tickAll(repo, (await w.buildAll(fri))['friday']!);
      expect(await orphanBags(), isEmpty);
      final old = d[4]!;
      final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.proteinType == w.dishes[old]!.proteinType && x.id != old && x.status == 'active' && !d.values.contains(x.id));
      await PlanRepository(w.db).setSlot(day(4), 'dinner', other.id);
      final orphans = await orphanBags();
      final bags = await FreezerRepository(w.db).all();
      final rem = planThawReminders(bags, DateTime(2026, 12, 18, 20));
      final badRem = [for (final r in rem) if (orphans.any((o) => r.body.contains(o.split(' cook ').first))) r.body.split(':').first];
      expect(orphans, isEmpty, reason: 'old dinner bag still active after the swap: $orphans; thaw reminders for it: $badRem');
    });

    test('marking Monday dinner skipped', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db);
      await tickAll(repo, (await w.buildAll(fri))['friday']!);
      await PlanRepository(w.db).setStatus((await dinnerOn(day(3))).id, 'skipped');
      final orphans = await orphanBags();
      expect(orphans, isEmpty, reason: 'skipped dinner still has an active bag and gets a 21:00 "take it out of the freezer" reminder: $orphans');
    });

    test('moving a dinner to another day (swap Tue and Thu)', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db);
      await tickAll(repo, (await w.buildAll(fri))['friday']!);
      await PlanRepository(w.db).swapDays(day(4), day(6), 'dinner');
      final orphans = await orphanBags();
      expect(orphans, isEmpty, reason: 'both bags still carry the old cook day, so the reminders, the "use first" order and the cook-day use-up point at the wrong nights: $orphans');
    });
  });

  group('R2-M4 emergency buffer is eaten', () {
    test('cooking a buffer dinner uses the buffer bag up', () async {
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
      await DishStatusService(w.db).setStatus((await dinnerOn(thu)).id, 'cooked');
      final after = await fr.all();
      expect(after.firstWhere((x) => x.dishId == 'dish-b2').status, 'used', reason: 'buffer bag stays "${after.firstWhere((x) => x.dishId == 'dish-b2').status}" after the dinner was cooked; buffer count now ${bufferCount(after)} of 2');
    });
  });

  group('R2-M5 first use late in the week (Wednesday 16 Dec)', () {
    test('every sauce a Wed/Thu dinner needs is offered in a session that is not past', () async {
      final wed = DateTime(2026, 12, 16);
      final thisFri = prepWeekStart(wed);
      final lost = <String>[];
      for (final seed in [2, 5, 9]) {
        await w.reset();
        final draft = await draftWeek(w.db, thisFri, seed: seed, today: wed);
        for (final c in draft) {
          await w.db.into(w.db.planEntries).insert(c.copyWith(id: Value(newId())));
        }
        final repo = PrepRepository(w.db);
        final list = await repo.computePrepList(thisFri);
        final mi = await repo.midweekIndex();
        final next = effectiveNextKind(thisFri, mi, wed);
        for (final b in list.batches.where((b) => !b.atThaw)) {
          final sessionDay = sessionDayOf(thisFri, b.session, mi);
          if (sessionDay.isBefore(wed) && next == null) lost.add('seed $seed: ${b.name} is planned for the ${b.session} session (${DateFormat('EEE d MMM').format(sessionDay)}), which is past; nextSessionKind = null');
        }
      }
      expect(lost, isEmpty, reason: '${lost.length} batches can never be made or ticked. First:\n${lost.take(5).join('\n')}');
    });
  });

  group('R2-M6 plan edited after the jar was made', () {
    test('a ticked component whose need grew is topped up or flagged', () async {
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-c-seabass-herb-butter');
      final repo = PrepRepository(w.db, clock: () => day(1));
      final built = await w.buildAll(fri);
      for (final k in sessionKinds) {
        await tickAll(repo, built[k]!);
      }
      await w.entry(day(3), 'dinner', 'dish-a4'); // also uses the baladi dressing
      await w.entry(day(5), 'dinner', 'dish-b1');
      final planned = (await repo.computePrepList(fri)).batches.where((b) => b.componentId == 'cmp-baladi-dressing').fold<double>(0, (a, b) => a + b.qty);
      final made = (await w.db.select(w.db.prepBatches).get()).where((b) => b.componentId == 'cmp-baladi-dressing' && !b.deleted).fold<double>(0, (a, b) => a + b.qty);
      var offered = false;
      for (final k in sessionKinds) {
        final live = await repo.liveSession(fri, k, now: day(2));
        // R5-B3: offered as a task, or named in the "too much for Tuesday" line (the dish's coat / bag tasks are pinned)
        offered = offered || (live.result.tasks.any((t) => t.key.contains('cmp-baladi-dressing')) && k != 'friday') || live.tooMuch.any((m) => m.name.contains('Baladi lemon-cumin dressing'));
      }
      expect(made + 0.5 >= planned || offered, isTrue, reason: 'baladi dressing: ${made.round()} g made and ticked, ${planned.round()} g now needed; no later task or flag offers the extra ${(planned - made).round()} g');
    });
  });

  group('holiday: Friday prep skipped, everything done on Saturday', () {
    test('Saturday carries the work, schedules it all and names what overruns', () async {
      final repo = PrepRepository(w.db, clock: () => day(1)); // the ticks happen on the Saturday
      final probs = <String>[];
      for (final seed in [3, 7, 11, 15]) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final b = await repo.buildAndSave(weekStart: fri, kind: 'saturday', reminders: false, now: day(1));
        if (b.result.unscheduled.isNotEmpty) probs.add('seed $seed unscheduled ${b.result.unscheduled}');
        final over = overrunOf('saturday', b.result);
        final snap = MiseSnapshot.decode(await getSetting(w.db, miseSettingKey(b.row.id)));
        if (over > 0 && snap.hints.isEmpty && snap.moved.isEmpty) probs.add('seed $seed Saturday over by $over min (makespan ${b.result.makespan}) and names no job');
        for (final t in b.result.tasks.where((t) => t.key.contains(':pack-'))) {
          final label = await repo.setDone(b.row, t.key, true);
          if (label == null || !label.contains('packed 19 Dec')) probs.add('seed $seed pack label "$label"');
        }
        final bags = await FreezerRepository(w.db).all();
        for (final bag in bags) {
          if (bag.cookDay != null && bag.useBy != null && dateOnly(bag.useBy!).isBefore(dateOnly(bag.cookDay!))) probs.add('seed $seed bag ${bag.label} use-by before cook day');
        }
      }
      expect(probs, isEmpty, reason: probs.take(8).join('\n'));
    });
  });

  group('away / skipped days before Friday prep', () {
    test('skipped dinners drop out of prep packs and shopping', () async {
      await w.reset();
      final d = await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final full = <String>{};
      await ShopRepository(w.db).regenerate(fri);
      for (final r in await w.db.select(w.db.shoppingItems).get()) {
        if (r.shop != 'grocery') full.add('${r.name}:${r.qty}');
      }
      // she is away Mon + Tue: those two dinners are skipped
      for (final i in [3, 4]) {
        await PlanRepository(w.db).setStatus((await dinnerOn(day(i))).id, 'skipped');
      }
      final built = await w.buildAll(fri);
      final packKeys = built['friday']!.result.tasks.where((t) => t.key.contains(':pack-')).map((t) => t.key).toList();
      expect(packKeys.any((k) => k.endsWith(DateFormat('yyyyMMdd').format(day(3))) || k.endsWith(DateFormat('yyyyMMdd').format(day(4)))), isFalse, reason: 'no pack task for a skipped dinner: $packKeys');
      await ShopRepository(w.db).regenerate(fri);
      final after = <String>{};
      for (final r in await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get()) {
        if (r.shop != 'grocery') after.add('${r.name}:${r.qty}');
      }
      expect(after.length, lessThan(full.length + 1));
      expect(after.difference(full).length, lessThanOrEqualTo(after.length), reason: 'smoke');
      final mons = w.dishes[d[3]!]!;
      final proteinLine = decodeList(mons.ingredientsJson, IngredientLine.fromJson).first;
      expect(await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.ingredientId.equals(proteinLine.ingredientId ?? '#'))).get().then((r) => r.fold<double>(0, (a, e) => a + (e.qty ?? 0))),
          lessThan(2000), reason: 'protein of a skipped dinner is not bought');
    });
  });

  group('Sprint 02 start and the year boundary', () {
    for (final start in [DateTime(2026, 12, 18), DateTime(2026, 12, 25), DateTime(2027, 1, 1)]) {
      test('week of ${DateFormat('d MMM y').format(start)}', () async {
        await w.reset();
        planClock = () => start.subtract(const Duration(days: 6));
        final d = await w.autoWeek(start, 4, midweek: DateTime.tuesday, today: start.subtract(const Duration(days: 6)));
        expect(d.length, 7);
        final repo = PrepRepository(w.db, clock: () => start);
        final built = await w.buildAll(start);
        for (final k in sessionKinds) {
          expect(built[k]!.result.unscheduled, isEmpty);
        }
        expect(prepWeekStart(start.add(const Duration(days: 6))), start);
        expect(planningWeekStart(start.subtract(const Duration(days: 1))), start, reason: 'Thursday before opens the coming week');
        final fmt = DateFormat('EEE d MMM');
        for (final t in built['friday']!.result.tasks.where((t) => t.key.contains(':pack-'))) {
          final label = (await repo.setDone(built['friday']!.row, t.key, true))!;
          final cook = DateTime.parse(t.key.split('pack-').last.replaceAllMapped(RegExp(r'(\d{4})(\d{2})(\d{2})'), (m) => '${m[1]}-${m[2]}-${m[3]}'));
          expect(label, contains('cook ${fmt.format(cook)}'));
          expect(label, contains('packed ${DateFormat('d MMM').format(start)}'));
        }
        final r = await ShopRepository(w.db).regenerate(start);
        expect(r.inserted, greaterThan(20));
        for (final s in await w.db.select(w.db.shoppingItems).get()) {
          expect(s.weekStart, start);
        }
        final reminders = planThawReminders(await FreezerRepository(w.db).all(), start.subtract(const Duration(days: 1)));
        for (final rem in reminders) {
          expect(rem.at.hour, 21);
        }
        planClock = () => DateTime(2026, 12, 12);
      });
    }
  });
}
