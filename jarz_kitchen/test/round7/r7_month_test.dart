// Round 7: Thu 14 Jan -> Thu 11 Feb 2027, a different mess each week.
// auto-plan, confirm, shop, tick Friday / Saturday / Tuesday, cook + rate every dinner, one plan edit and one skip
// per week. Violations are collected (not thrown at the first) and asserted at the end of each test.
// Run: flutter test --no-pub test/round5/r5_month_test.dart
@Timeout(Duration(minutes: 20))
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/household_rules.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

import '../scenarios/harness.dart';

final w = World();
late DateTime simNow;
void setNow(DateTime t) {
  simNow = t;
  planClock = () => t;
}

PrepRepository prepRepo() => PrepRepository(w.db, clock: () => simNow);
DateTime dayAt(DateTime d, int h, [int m = 0]) => DateTime(d.year, d.month, d.day + 0, h, m);
DateTime plus(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final log = StringBuffer();
final bad = <String>[];
void flag(String rule, String msg) {
  bad.add('[$rule] $msg');
  log.writeln('VIOLATION [$rule] $msg');
}

Future<List<PlanEntry>> dinnersOf(DateTime fri) => (w.db.select(w.db.planEntries)
      ..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.day.isBiggerOrEqualValue(fri) & t.day.isSmallerThanValue(plus(fri, 7)))
      ..orderBy([(t) => OrderingTerm.asc(t.day)]))
    .get();

Future<List<FreezerBag>> activeBags() async => [for (final b in await FreezerRepository(w.db).all()) if (!b.deleted && bagIsActive(b)) b];

/// Bag / plan / reminder invariants at one moment.
Future<void> checkBags(String when, DateTime now) async {
  final bags = await activeBags();
  final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get();
  final live = {for (final e in entries) if (e.status == 'planned' && e.dishId != null) '${e.dishId}|${ymd(e.day)}'};
  final seen = <String, FreezerBag>{};
  for (final b in bags) {
    if (b.emergencyBuffer || b.cookDay == null) continue;
    final k = '${b.dishId}|${ymd(b.cookDay!)}';
    if (!live.contains(k)) flag('orphan_bag', '$when: bag "${b.label}" cook ${ymd(b.cookDay!)} has no planned dinner');
    if (seen.containsKey(k)) flag('dup_bag', '$when: two active bags for $k (${seen[k]!.label} and ${b.label})');
    seen[k] = b;
  }
  for (final r in planThawReminders(bags, now)) {
    final b = bags.firstWhere((x) => x.id == r.bagId);
    final k = '${b.dishId}|${b.cookDay == null ? '' : ymd(b.cookDay!)}';
    if (!live.contains(k)) flag('reminder_gone_dinner', '$when: thaw reminder ${r.id} for bag "${b.label}" cook ${b.cookDay}: dinner is gone');
  }
  // raw seafood: 1 day in the fridge, never frozen as a "buffer" past use-by
  for (final b in bags) {
    if (!isRawSeafood(b.protein) || b.location == 'freezer') continue;
    if (b.cookDay != null && daysBetweenDates(b.packedOn, b.cookDay!) > 1) flag('raw_seafood_fridge', '$when: raw seafood "${b.label}" packed ${ymd(b.packedOn)} for ${ymd(b.cookDay!)}');
    if (b.useBy != null && b.useBy!.isBefore(plus(now, 0)) && b.emergencyBuffer) flag('raw_seafood_expired_buffer', '$when: raw seafood spare "${b.label}" use-by ${ymd(b.useBy!)} still active as buffer');
  }
  // the buffer number the screen shows must only count what can still be eaten
  final n = bufferCount(bags);
  final good = bags.where((b) => b.emergencyBuffer && !(isRawSeafood(b.protein) && (b.location == 'fridge' || b.status == 'thawing')) && (b.location == 'freezer' || b.useBy == null || !b.useBy!.isBefore(DateTime(now.year, now.month, now.day)))).length;
  if (n != good) flag('buffer_count', '$when: bufferCount=$n but only $good spare bags are in the freezer or inside their use-by (${[for (final b in bags) if (b.emergencyBuffer && b.location != 'freezer' && b.useBy != null && b.useBy!.isBefore(DateTime(now.year, now.month, now.day))) '"${b.label}" ${b.location} use-by ${ymd(b.useBy!)}'].join('; ')})');
}

Future<void> checkShop(String when, DateTime fri) async {
  final items = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
  final byKey = <String, List<ShoppingItem>>{};
  for (final i in items) {
    if (i.manual) continue;
    byKey.putIfAbsent(itemKey(i.ingredientId, i.name, i.unit), () => []).add(i);
  }
  for (final e in byKey.entries) {
    final after = e.value.where(isAddedAfterShopping).length;
    if (e.value.length > 1 && !(e.value.length == 2 && after == 1)) flag('shop_dup', '$when: ${e.value.length} rows for ${e.value.first.name} (${e.value.map((i) => '${i.qty}${i.unit}${i.checked ? ' ticked' : ''}${isAddedAfterShopping(i) ? ' after' : ''}').join(', ')})');
  }
  final names = <String, int>{};
  for (final i in items) {
    names[normName(i.name)] = (names[normName(i.name)] ?? 0) + 1;
  }
  for (final e in names.entries) {
    if (e.value > 2) flag('shop_name_dup', '$when: name "${e.key}" appears ${e.value} times');
  }
}


Future<List<FreezerBag>> allBagRows() => FreezerRepository(w.db).all();

/// A bag in the fridge whose use-by is before the dinner it is for.
Future<void> checkUseBy(String when, DateTime now) async {
  for (final b in await activeBags()) {
    if (b.cookDay == null || b.useBy == null || b.emergencyBuffer) continue;
    if (b.location == 'freezer' && b.status == 'frozen') continue;
    if (dateOnly(b.useBy!).isBefore(dateOnly(b.cookDay!))) {
      flag('use_by_before_dinner', '$when: bag "${b.label}" ${b.location}/${b.status} use-by ${ymd(b.useBy!)} is before its dinner ${ymd(b.cookDay!)} (chip would say: ${expiryOf(b.useBy, dateOnly(now), location: b.location)})');
    }
  }
}

Future<void> tickAll(DateTime fri, String kind, String when) async {
  final mi = await prepRepo().midweekIndex();
  var row = (await prepRepo().sessionFor(sessionDayOf(fri, kind, mi), kind))!;
  final tasks = decodeList(row.timelineJson, ScheduledTask.fromJson);
  for (final t in countedTasks(tasks)) {
    await prepRepo().setDone(row, t.key, true);
  }
  await _checkSessionClears(when, fri, kind);
}

Future<List<String>> jobsNotInOneSession(DateTime friday, {Set<String> skipKinds = const {}}) async {
  final repo = prepRepo();
  final mi = await repo.midweekIndex();
  // R8-U2/U3: what the plan still needs is read from today on (the dinners that are over need no jar), and a session whose
  // own evening is over counts as past
  final list = await repo.computePrepList(friday, today: prepToday(simNow, friday, mi));
  final byKey = <String, List<String>>{};
  // work a live session had no room for is named on its "too much for ..." line, not lost (R3-U4)
  final named = <String>{};
  for (final k in sessionKinds) {
    if (skipKinds.contains(k)) continue;
    final row = await repo.sessionFor(sessionDayOf(friday, k, mi), k);
    if (row == null) continue;
    if (k != 'friday') named.addAll(MiseSnapshot.decode(await getSetting(w.db, miseSettingKey(row.id))).tooMuch.map((n) => n.name));
    for (final t in decodeList(row.timelineJson, ScheduledTask.fromJson)) {
      if (batchKeyOfTask(t.key) != null) (byKey[t.key] ??= []).add(k);
    }
  }
  final bad = <String>[];
  for (final b in list.batches) {
    if (b.atThaw) continue;
    final where = byKey[b.taskKey] ?? const <String>[];
    if (where.length == 1) continue;
    if (b.frozen && where.isEmpty && list.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session)) continue;
    if (skipKinds.isNotEmpty && where.isEmpty) continue;
    if (where.isEmpty && named.any((n) => b.name.contains(n) || n.contains(b.name))) continue;
    bad.add('${b.name} (${b.session}) is in ${where.isEmpty ? 'no session' : where.join(' and ')}');
  }
  for (final e in byKey.entries) {
    if (e.value.length > 1) bad.add('${e.key} is listed in ${e.value.join(' and ')}');
  }
  return bad;
}

Future<Map<String, bool>> doneOf(DateTime fri, String kind) async {
  final mi = await prepRepo().midweekIndex();
  final row = await prepRepo().sessionFor(sessionDayOf(fri, kind, mi), kind);
  return row == null ? {} : decodeDone(row.doneJson);
}

Future<void> shopEdit(String when, DateTime fri, int wi) async {
  final repo = ShopRepository(w.db);
  final before = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
  final changed = await repo.planChangedSinceList(fri);
  if (!changed) flag('shop_stamp_missed', '$when: plan edited but planChangedSinceList is false');
  await repo.regenerate(fri);
  if (await repo.planChangedSinceList(fri)) flag('shop_refresh_loop', '$when: still "changed" right after regenerate');
  final r2 = await repo.regenerate(fri);
  if (r2.inserted + r2.removed + r2.updated > 0) flag('shop_not_stable', '$when: second regenerate changed ${r2.inserted}/${r2.updated}/${r2.removed}');
  final after = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
  if (after.where((i) => i.checked && !i.manual).length < before.where((i) => i.checked && !i.manual).length) flag('shop_ticks_lost', '$when: ticks ${before.where((i) => i.checked && !i.manual).length} -> ${after.where((i) => i.checked && !i.manual).length}');
  if (after.where((i) => i.manual).length != before.where((i) => i.manual).length) flag('shop_manual_lost', '$when: manual rows changed');
  await checkShop(when, fri);
}

void main() {
  setUpAll(() async {
    await w.init(clock: DateTime(2027, 1, 14, 18));
  });
  tearDownAll(() async {
    File('${Directory.systemTemp.path}/r7_out_month.txt').writeAsStringSync(log.toString());
    await w.close();
  });

  test('four messy weeks, Thu 14 Jan 2027 to Thu 11 Feb 2027', () async {
    await w.reset();
    await setSetting(w.db, midweekDaySettingKey, '${DateTime.tuesday}');
    final fridays = [DateTime(2027, 1, 15), DateTime(2027, 1, 22), DateTime(2027, 1, 29), DateTime(2027, 2, 5)];
    final allDishes = w.dishes.values.toList();
    final dishById = {for (final d in allDishes) d.id: d};
    final plan = PlanRepository(w.db);
    final bagRepo = FreezerRepository(w.db);

    Future<Dish> otherOf(String proteinType, Set<String?> used, {bool easy = true}) async => allDishes.firstWhere((x) =>
        x.mealType == 'dinner' && x.status == 'active' && x.proteinType == proteinType && !used.contains(x.id) && (!easy || x.difficulty == 'easy'));

    for (var wi = 0; wi < fridays.length; wi++) {
      final fri = fridays[wi];
      log.writeln('\n===== WEEK ${wi + 1}: Friday ${ymd(fri)} =====');
      setNow(dayAt(plus(fri, -1), 18));
      await w.autoWeek(fri, 31 + wi * 17, midweek: DateTime.tuesday, today: simNow);
      var entries = await dinnersOf(fri);
      log.writeln('dinners: ${entries.map((e) => '${ymd(e.day).substring(5)} ${dishById[e.dishId]?.name}(${dishById[e.dishId]?.proteinType})').join(' | ')}');
      if (entries.length != 7) flag('plan_size', 'week ${wi + 1}: ${entries.length} dinners');
      final all = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(fri) & t.day.isSmallerThanValue(plus(fri, 7)))).get();
      for (final i in checkWeek(all, allDishes)) {
        if (i.severity == Severity.block) flag('week_rule', 'week ${wi + 1}: ${i.code} ${i.message}');
      }
      final types = <String, int>{};
      for (final e in entries) {
        final t = dishById[e.dishId]?.proteinType ?? '?';
        types[t] = (types[t] ?? 0) + 1;
      }
      final chicken = types['chicken'] ?? 0;
      final sea = (types['fish'] ?? 0) + (types['shrimp'] ?? 0) + (types['seafood'] ?? 0);
      if (chicken < 2 || chicken > 4 || sea < 2 || sea > 3) flag('rhythm', 'week ${wi + 1}: chicken=$chicken seafood=$sea ($types)');
      await SwipeRepository(w.db).confirmCurrent(fri, reminders: false);
      await ShopRepository(w.db).addManual(fri, name: 'Dish soap wk${wi + 1}', shop: 'grocery');
      final shopItems = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
      for (final i in shopItems) {
        if (!i.manual) await ShopRepository(w.db).setChecked(i.id, true);
      }
      await checkShop('week ${wi + 1} after confirm', fri);

      // ---- Friday (week 2 = holiday Friday: prep starts at 10:00, Friday dinner is eaten out)
      final holiday = wi == 1;
      setNow(dayAt(fri, holiday ? 10 : 17));
      // ignore: unused_local_variable
      var s = await prepRepo().buildAndSave(weekStart: fri, kind: 'friday', startAt: holiday ? dayAt(fri, 10) : null, reminders: false, now: simNow);
      await tickAll(fri, 'friday', 'week ${wi + 1} friday');
      await checkBags('week ${wi + 1} Fri after prep', simNow);
      await checkUseBy('week ${wi + 1} Fri after prep', simNow);
      final friDinner = entries.firstWhere((e) => e.day == fri);
      if (holiday) {
        setNow(dayAt(fri, 13));
        await DishStatusService(w.db).setStatus(friDinner.id, 'eaten_out');
        await checkBags('week ${wi + 1} Fri eaten out', simNow);
        await checkUseBy('week ${wi + 1} Fri eaten out', simNow);
        await shopEdit('week ${wi + 1} after Friday eaten out', fri, wi);
      }

      // ---- week 1: two plan edits after prep, then the rebuild chip, Friday rebuilt with ticks kept
      if (wi == 0) {
        setNow(dayAt(fri, 21));
        final ticksBefore = await doneOf(fri, 'friday');
        final used = {for (final e in entries) e.dishId};
        final wed = entries.firstWhere((x) => x.day == plus(fri, 5));
        final mon = entries.firstWhere((x) => x.day == plus(fri, 3));
        final o1 = await otherOf(dishById[wed.dishId]!.proteinType!, used);
        used.add(o1.id);
        final o2 = await otherOf(dishById[mon.dishId]!.proteinType!, used);
        await plan.setSlot(wed.day, 'dinner', o1.id);
        await plan.setSlot(mon.day, 'dinner', o2.id);
        log.writeln('EDIT x2: Wed ${dishById[wed.dishId]!.name} -> ${o1.name}; Mon ${dishById[mon.dishId]!.name} -> ${o2.name}');
        await checkBags('week 1 after two edits', simNow);
        await checkUseBy('week 1 after two edits', simNow);
        await shopEdit('week 1 after two edits', fri, wi);
        final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
        final sub = c.listen(prepPlanChangedProvider((fridayOfWeek: fri, kind: 'friday')), (_, __) {});
        Future<bool> chip(String kind) async {
          await Future<void>.delayed(const Duration(milliseconds: 60));
          return c.read(prepPlanChangedProvider((fridayOfWeek: fri, kind: kind)).future);
        }
        if (!await chip('friday')) flag('chip_not_shown', 'week 1: plan changed after prep but the chip is off');
        // rebuild Saturday ONLY while Friday is stale (the user taps the Saturday tab's rebuild)
        s = await prepRepo().buildAndSave(weekStart: fri, kind: 'saturday', reminders: false, now: simNow);
        final bad1 = await jobsNotInOneSession(fri, skipKinds: {'friday'});
        log.writeln('week 1 after Saturday-only rebuild (Friday skipped in check): $bad1');
        // rebuild Friday: cascade
        await prepRepo().buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: simNow);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        if (await chip('friday')) flag('chip_not_cleared', 'week 1: Friday chip still on after rebuild');
        if (await chip('saturday')) flag('chip_not_cleared', 'week 1: Saturday chip still on after Friday rebuild');
        if (await chip('midweek')) flag('chip_not_cleared', 'week 1: Tuesday chip still on after Friday rebuild');
        final ticksAfter = await doneOf(fri, 'friday');
        final newTimeline = decodeList((await prepRepo().sessionFor(fri, 'friday'))!.timelineJson, ScheduledTask.fromJson).map((t) => t.key).toSet();
        for (final e in ticksBefore.entries) {
          if (e.value && newTimeline.contains(e.key) && ticksAfter[e.key] != true) flag('tick_lost', 'week 1: Friday tick on ${e.key} lost by the rebuild');
        }
        final bad2 = await jobsNotInOneSession(fri);
        if (bad2.isNotEmpty) flag('job_session', 'week 1 after Friday rebuild: ${bad2.take(4).join('; ')}');
        // untick state: new tasks must be tickable and clear
        await tickAll(fri, 'friday', 'week 1 friday after rebuild');
        // a tick racing a rebuild
        final satRow = (await prepRepo().sessionFor(plus(fri, 1), 'saturday'))!;
        final satTasks = decodeList(satRow.timelineJson, ScheduledTask.fromJson).where((t) => countedTasks([t]).isNotEmpty).toList();
        if (satTasks.isNotEmpty) {
          final key = satTasks.first.key;
          setNow(dayAt(plus(fri, 1), 9));
          final rb = prepRepo().buildAndSave(weekStart: fri, kind: 'saturday', reminders: false, now: simNow);
          final tk = prepRepo().setDone(satRow, key, true);
          await Future.wait([rb, tk]);
          final dn = await doneOf(fri, 'saturday');
          if (dn[key] != true) flag('tick_lost_in_race', 'week 1: Saturday tick ($key) made while the rebuild ran was lost');
        }
        sub.close();
        c.dispose();
      }

      // ---- Saturday
      setNow(dayAt(plus(fri, 1), 10));
      s = await prepRepo().buildAndSave(weekStart: fri, kind: 'saturday', reminders: false, now: simNow);
      await tickAll(fri, 'saturday', 'week ${wi + 1} saturday');
      await checkUseBy('week ${wi + 1} Sat', simNow);

      // ---- daily loop
      var thawEarlyDone = false;
      for (var d = 0; d < 7; d++) {
        final day = plus(fri, d);
        setNow(dayAt(day, 17, 30));
        entries = await dinnersOf(fri);
        var e = entries.firstWhere((x) => x.day == day);
        // week 3: her away Sun + Mon (two dinners skipped on Saturday night) -> bags become spares, shop refresh, Tuesday rebuild
        if (wi == 2 && d == 1) {
          setNow(dayAt(day, 22));
          for (final dd in [2, 3]) {
            final x = (await dinnersOf(fri)).firstWhere((y) => y.day == plus(fri, dd));
            if (x.status == 'planned') await DishStatusService(w.db).setStatus(x.id, 'skipped');
          }
          log.writeln('her away: Sun + Mon skipped');
          await checkBags('week 3 after two skips', simNow);
          await checkUseBy('week 3 after two skips', simNow);
          await shopEdit('week 3 after two skips', fri, wi);
          setNow(dayAt(day, 17, 30));
        }
        // week 3: she is back on Monday morning -> Monday un-skipped: the spare goes back to it
        if (wi == 2 && d == 3 && e.status == 'skipped') {
          setNow(dayAt(day, 9));
          await DishStatusService(w.db).setStatus(e.id, 'planned');
          await checkBags('week 3 Mon un-skipped', simNow);
          await checkUseBy('week 3 Mon un-skipped', simNow);
          setNow(dayAt(day, 17, 30));
          e = (await dinnersOf(fri)).firstWhere((x) => x.day == day);
        }
        // week 3: thaw a bag two days early (the freezer screen lets you move any bag)
        if (wi == 2 && d == 2 && !thawEarlyDone) {
          final bags = await activeBags();
          final target = bags.where((b) => b.location == 'freezer' && b.cookDay != null && daysBetweenDates(simNow, b.cookDay!) >= 3 && !b.emergencyBuffer).toList();
          if (target.isNotEmpty) {
            await bagRepo.moveToFridge(target.first.id, now: simNow);
            thawEarlyDone = true;
            log.writeln('thaw early: "${target.first.label}" cook ${ymd(target.first.cookDay!)} moved on ${ymd(simNow)}');
            await checkUseBy('week 3 thaw early', simNow);
          }
        }
        // week 4: after prep, swap Sunday and Wednesday; later Thursday <-> Monday
        if (wi == 3 && d == 1) {
          setNow(dayAt(day, 20));
          await plan.swapDays(plus(fri, 2), plus(fri, 5), 'dinner');
          log.writeln('SWAP Sun<->Wed');
          await checkBags('week 4 after swap Sun/Wed', simNow);
          await checkUseBy('week 4 after swap Sun/Wed', simNow);
          await shopEdit('week 4 after swap Sun/Wed', fri, wi);
          setNow(dayAt(day, 17, 30));
          entries = await dinnersOf(fri);
          e = entries.firstWhere((x) => x.day == day);
        }
        if (wi == 3 && d == 2) {
          setNow(dayAt(day, 20));
          await plan.swapDays(plus(fri, 3), plus(fri, 6), 'dinner');
          log.writeln('SWAP Mon<->Thu');
          await checkBags('week 4 after swap Mon/Thu', simNow);
          await checkUseBy('week 4 after swap Mon/Thu', simNow);
          await shopEdit('week 4 after swap Mon/Thu', fri, wi);
          setNow(dayAt(day, 17, 30));
          entries = await dinnersOf(fri);
          e = entries.firstWhere((x) => x.day == day);
        }
        // a bag used past nothing: Wednesday's bag is deleted by hand, the dinner is cooked without it (week 2)
        if (wi == 1 && d == 5) {
          final bags = await activeBags();
          final mine = bags.where((b) => b.cookDay != null && ymd(b.cookDay!) == ymd(day) && b.dishId == e.dishId).toList();
          for (final b in mine) {
            await bagRepo.softDelete(b.id);
          }
          log.writeln('bag for ${ymd(day)} deleted by hand (${mine.length})');
        }
        // Tuesday session (after edits)
        if (d == 4) {
          setNow(dayAt(day, 19));
          s = await prepRepo().buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: simNow);
          await tickAll(fri, 'midweek', 'week ${wi + 1} midweek');
          final bad = await jobsNotInOneSession(fri, skipKinds: {'friday', 'saturday'});
          if (bad.isNotEmpty) log.writeln('week ${wi + 1} Tuesday job check: ${bad.take(3)}');
          setNow(dayAt(day, 17, 30));
        }
        // Wednesday of week 2: nothing to rebuild; Thursday: week 4 rebuild-while-ticking
        final fresh = (await dinnersOf(fri)).firstWhere((x) => x.day == day);
        if (fresh.status != 'planned') {
          await checkBags('week ${wi + 1} ${ymd(day)} not cooked (${fresh.status})', simNow);
          await checkUseBy('week ${wi + 1} ${ymd(day)} not cooked', simNow);
          continue;
        }
        // before cooking: a frozen bag for tonight must be flagged by the Today logic
        final frozen = frozenBagForDinner(await activeBags(), fresh.dishId, day);
        if (frozen != null) log.writeln('  ${ymd(day)}: still-frozen bag for tonight "${frozen.label}" (Today shows the still-frozen note)');
        final cd = await CookRepository(w.db).load(fresh.dishId!, day: day);
        if (cd == null) flag('cook_load', 'week ${wi + 1} ${ymd(day)}: cook load null');
        setNow(dayAt(day, 21));
        final ok = await CookRepository(w.db).submitRatings(fresh.dishId!, {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: simNow);
        if (!ok) flag('rate_not_marked', 'week ${wi + 1} ${ymd(day)}: ratings did not mark the dinner cooked');
        await checkBags('week ${wi + 1} ${ymd(day)} after cooking', simNow);
        await checkUseBy('week ${wi + 1} ${ymd(day)} after cooking', simNow);
      }
      setNow(dayAt(plus(fri, 6), 22));
      final bags = await activeBags();
      for (final b in bags) {
        if (!b.emergencyBuffer && b.cookDay != null && b.cookDay!.isBefore(plus(fri, 7))) flag('leftover_bag', 'week ${wi + 1}: bag "${b.label}" for ${ymd(b.cookDay!)} still active after the week');
      }
      log.writeln('end of week ${wi + 1}: active bags ${bags.length}, spares ${bags.where((b) => b.emergencyBuffer).length}, buffer ${bufferCount(bags)}');
    }
    // lost or duplicated bag over the month: each used bag matches a cooked dinner; no two rows share dish+cookDay while active
    final rows = await allBagRows();
    final cooked = {for (final e in await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.status.equals('cooked'))).get()) '${e.dishId}|${ymd(e.day)}'};
    for (final b in rows) {
      if (b.deleted || b.status != 'used' || b.cookDay == null) continue;
      if (!cooked.contains('${b.dishId}|${ymd(b.cookDay!)}')) flag('bag_used_no_cook', 'bag "${b.label}" is used but no cooked dinner ${ymd(b.cookDay!)}');
    }
    final ids = rows.map((b) => b.id).toList();
    if (ids.toSet().length != ids.length) flag('dup_bag_id', 'duplicate bag ids');
    File('${Directory.systemTemp.path}/r7_out_month.txt').writeAsStringSync(log.toString());
    expect(bad, isEmpty, reason: '${bad.length} violations:\n${bad.take(40).join('\n')}');
  });
}

/// After every counted task is ticked: Today / Prep header count and "Next up" agree (nothing left, nothing that cannot clear).
Future<void> _checkSessionClears(String when, DateTime fri, String kind) async {
  final mi = await prepRepo().midweekIndex();
  final row = await prepRepo().sessionFor(sessionDayOf(fri, kind, mi), kind);
  if (row == null) {
    flag('no_session', '$when: no saved session');
    return;
  }
  final tasks = decodeList(row.timelineJson, ScheduledTask.fromJson);
  final done = decodeDone(row.doneJson);
  final counted = countedTasks(tasks);
  final nDone = counted.where((t) => done[t.key] ?? false).length;
  // what the Prep screen's "Next up" lists
  final nextUp = [...nextUpTasks(tasks, done, 'him'), ...nextUpTasks(tasks, done, 'her')]; // the Prep screen's own list (R5-B1)
  log.writeln('$when: ${tasks.length} tasks, counted ${counted.length}, done $nDone, next-up left ${nextUp.length}${nextUp.isEmpty ? '' : ' (${nextUp.map((t) => t.title).join(', ')})'}');
  if (nDone != counted.length) flag('count_cannot_clear', '$when: $nDone of ${counted.length} counted tasks done after ticking all');
  if (nextUp.isNotEmpty) flag('next_up_not_empty', '$when: header says ${counted.length} of ${counted.length} but Next up still lists ${nextUp.map((t) => t.title).join(', ')}');
}
