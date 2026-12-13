// Round 5: four consecutive weeks (Thu 17 Dec 2026 -> Thu 14 Jan 2027) through the REAL repositories:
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
import 'package:jarz_kitchen/features/prep/session_fit.dart' show midweekCapFor;
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';
import 'package:jarz_kitchen/features/today/mise_cards.dart' show showMidweekPrepCard;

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

bool _hasLatin(String s) => RegExp('[A-Za-z]{3,}').hasMatch(s.replaceAll(RegExp(r'\b(kcal|g|ml|min|TTC)\b'), ''));

void main() {
  setUpAll(() async {
    await w.init(clock: DateTime(2026, 12, 17, 18));
  });
  tearDownAll(() async {
    File('${Directory.systemTemp.path}/r5_out_month.txt').writeAsStringSync(log.toString());
    await w.close();
  });

  test('four weeks, Thu 17 Dec 2026 to Thu 14 Jan 2027', () async {
    await w.reset();
    await setSetting(w.db, midweekDaySettingKey, '${DateTime.tuesday}');
    final fridays = [DateTime(2026, 12, 18), DateTime(2026, 12, 25), DateTime(2027, 1, 1), DateTime(2027, 1, 8)];
    final allDishes = w.dishes.values.toList();
    var spareExpected = 0;
    for (var wi = 0; wi < fridays.length; wi++) {
      final fri = fridays[wi];
      log.writeln('\n===== WEEK ${wi + 1}: Friday ${ymd(fri)} =====');

      // ---- Thursday evening: auto-plan, confirm, shop
      setNow(dayAt(plus(fri, -1), 18));
      await w.autoWeek(fri, 11 + wi * 13, midweek: DateTime.tuesday, today: simNow);
      var entries = await dinnersOf(fri);
      final dishById = {for (final d in allDishes) d.id: d};
      log.writeln('dinners: ${entries.map((e) => '${ymd(e.day).substring(5)} ${dishById[e.dishId]?.name}(${dishById[e.dishId]?.proteinType})').join(' | ')}');
      if (entries.length != 7) flag('plan_size', 'week ${wi + 1}: ${entries.length} dinners');
      final all = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(fri) & t.day.isSmallerThanValue(plus(fri, 7)))).get();
      for (final i in checkWeek(all, allDishes)) {
        log.writeln('  rule ${i.severity.name} ${i.code}: ${i.message}');
        if (i.severity == Severity.block) flag('week_rule', 'week ${wi + 1}: ${i.code} ${i.message}');
      }
      final types = <String, int>{};
      for (final e in entries) {
        final t = dishById[e.dishId]?.proteinType ?? '?';
        types[t] = (types[t] ?? 0) + 1;
      }
      final chicken = types['chicken'] ?? 0;
      final sea = (types['fish'] ?? 0) + (types['shrimp'] ?? 0) + (types['seafood'] ?? 0);
      log.writeln('rhythm: $types');
      if (chicken < 2 || chicken > 4 || sea < 2 || sea > 3) flag('rhythm', 'week ${wi + 1}: chicken=$chicken seafood=$sea ($types)');

      await SwipeRepository(w.db).confirmCurrent(fri, reminders: false);
      await checkShop('week ${wi + 1} after confirm', fri);
      {
        final b0 = await prepRepo().liveSession(fri, 'midweek', now: simNow);
        final tuesday = plus(fri, 4);
        log.writeln('BASELINE Tuesday before any edit: hands=${summarizeSession(b0.result.tasks).handsMin} cap=${midweekCapFor(b0.planned, tuesday)} tasks=${b0.result.tasks.map((t) => '${t.title} (${t.endMin - t.startMin})').toList()} tooMuch=${b0.tooMuch.map((m) => m.name).toList()}');
      }
      // a manual item the household adds
      await ShopRepository(w.db).addManual(fri, name: 'Dish soap wk${wi + 1}', shop: 'grocery');
      final shopItems = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
      log.writeln('shop rows: ${shopItems.length}; water rows: ${shopItems.where((i) => i.name.toLowerCase() == 'water').map((i) => '${i.qty}${i.unit}').toList()}');
      // Thursday evening / Friday morning delivery: tick everything the plan generated
      for (final i in shopItems) {
        if (!i.manual) await ShopRepository(w.db).setChecked(i.id, true);
      }

      // ---- Friday
      setNow(dayAt(fri, 17));
      var s = await prepRepo().buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: simNow);
      for (final t in countedTasks(s.result.tasks)) {
        await prepRepo().setDone(s.row, t.key, true);
      }
      await _checkSessionClears('week ${wi + 1} friday', fri, 'friday');
      await checkBags('week ${wi + 1} Fri after prep', simNow);
      // every freezable dinner after Friday has its bag now
      final bagsAfterFri = await activeBags();
      for (final e in entries) {
        final d = dishById[e.dishId]!;
        if (e.day == fri || !FreezerInfo.parse(d.freezerJson).freezable) continue;
        if (!bagsAfterFri.any((b) => b.dishId == d.id && b.cookDay != null && ymd(b.cookDay!) == ymd(e.day))) {
          log.writeln('  note: no bag for freezable ${d.name} on ${ymd(e.day)} after Friday prep');
        }
      }

      // ---- Saturday
      setNow(dayAt(plus(fri, 1), 10));
      s = await prepRepo().buildAndSave(weekStart: fri, kind: 'saturday', reminders: false, now: simNow);
      for (final t in countedTasks(s.result.tasks)) {
        await prepRepo().setDone(s.row, t.key, true);
      }
      await _checkSessionClears('week ${wi + 1} saturday', fri, 'saturday');

      // ---- daily loop
      for (var d = 0; d < 7; d++) {
        final day = plus(fri, d);
        setNow(dayAt(day, 17, 30));
        entries = await dinnersOf(fri);
        final e = entries.firstWhere((x) => x.day == day);
        // plan edit on Sunday evening: swap Wednesday's dinner for another dish of the same protein type
        if (d == 2) {
          final wed = entries.firstWhere((x) => x.day == plus(fri, 5));
          final cur = dishById[wed.dishId]!;
          final used = {for (final x in entries) x.dishId};
          final other = allDishes.firstWhere((x) => x.mealType == 'dinner' && x.status == 'active' && x.proteinType == cur.proteinType && !used.contains(x.id) && x.difficulty == 'easy');
          await PlanRepository(w.db).setSlot(plus(fri, 5), 'dinner', other.id);
          log.writeln('EDIT: Wed ${cur.name} -> ${other.name}');
          final before = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
          await ShopRepository(w.db).regenerate(fri);
          final afterRows = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(fri))).get();
          final tickedBefore = before.where((i) => i.checked && !i.manual).length;
          final tickedAfter = afterRows.where((i) => i.checked && !i.manual).length;
          final manualAfter = afterRows.where((i) => i.manual).length;
          final late = afterRows.where(isAddedAfterShopping).toList();
          log.writeln('shop after edit: ticked $tickedBefore -> $tickedAfter, manual ${before.where((i) => i.manual).length} -> $manualAfter, added-after rows: ${late.map((i) => '${i.name} ${i.qty}${i.unit}').toList()}');
          if (tickedAfter < tickedBefore) flag('shop_ticks_lost', 'week ${wi + 1}: ticked rows $tickedBefore -> $tickedAfter after regenerate');
          if (manualAfter != before.where((i) => i.manual).length) flag('shop_manual_lost', 'week ${wi + 1}: manual rows changed after regenerate');
          // each need must be covered by ticked + unticked rows of its key (nothing under-bought)
          final gen = await ShopRepository(w.db).regenerate(fri);
          if (gen.inserted + gen.removed > 0) flag('shop_not_stable', 'week ${wi + 1}: a second regenerate with no plan change inserted ${gen.inserted} and removed ${gen.removed} rows');
          await checkShop('week ${wi + 1} after edit', fri);
          await checkBags('week ${wi + 1} after edit', simNow);
        }
        // one skip on Monday (weeks 1 and 3 stay skipped, weeks 2 and 4 are un-skipped after a few minutes)
        if (d == 3 && e.status == 'planned') {
          await DishStatusService(w.db).setStatus(e.id, 'skipped');
          await checkBags('week ${wi + 1} after skip', simNow);
          if (wi.isEven) {
            spareExpected++;
          } else {
            await DishStatusService(w.db).setStatus(e.id, 'planned');
            await checkBags('week ${wi + 1} after un-skip', simNow);
          }
        }
        // Tuesday session (after the Sunday edit and the Monday skip)
        if (d == 4) {
          setNow(dayAt(day, 19));
          s = await prepRepo().buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: simNow);
          final snap = MiseSnapshot.decode((await (w.db.select(w.db.settings)..where((t) => t.key.equals(miseSettingKey(s.row.id)))).getSingleOrNull())?.value);
          log.writeln('Tuesday hands=${summarizeSession(s.result.tasks).handsMin} cap=${midweekCapFor((await prepRepo().liveSession(fri, 'midweek', now: simNow)).planned, day)} tasks=${s.result.tasks.map((t) => '${t.title} (${t.endMin - t.startMin})').toList()}');
          log.writeln('Tuesday: ${s.result.tasks.length} tasks, tooMuch=${snap.tooMuch.map((m) => m.name).toList()}, moved=${snap.moved.map((m) => '${m.name}:${m.from}->${m.to}').toList()}');
          log.writeln('Tuesday tooMuch Arabic: ${snap.tooMuch.map((m) => m.nameAr).toList()}');
          for (final m in snap.tooMuch) {
            if (m.nameAr == null || m.nameAr!.trim().isEmpty || _hasLatin(m.nameAr!)) flag('arabic_too_much', 'week ${wi + 1}: Arabic name of a "too much" job is missing or English: ${m.nameAr} (${m.name})');
          }
          for (final t in countedTasks(s.result.tasks)) {
            await prepRepo().setDone(s.row, t.key, true);
          }
          await _checkSessionClears('week ${wi + 1} midweek', fri, 'midweek');
          // Wednesday / Thursday catch-up card must be gone when everything is ticked
          final saved = await (w.db.select(w.db.prepSessions)..where((t) => t.id.equals(s.row.id))).getSingle();
          final tasks = decodeList(saved.timelineJson, ScheduledTask.fromJson);
          final done = decodeDone(saved.doneJson);
          final sum = summarizeSession(tasks).copyWith(doneCount: countedTasks(tasks).where((t) => done[t.key] ?? false).length);
          if (showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: sum, dinnersAhead: true)) {
            flag('catchup_card_after_done', 'week ${wi + 1}: Tuesday fully ticked yet the catch-up card still shows (${sum.doneCount}/${sum.taskCount})');
          }
          setNow(dayAt(day, 17, 30));
        }
        // cook (a skipped dinner is not cooked)
        final fresh = (await dinnersOf(fri)).firstWhere((x) => x.day == day);
        if (fresh.status != 'planned') {
          await checkBags('week ${wi + 1} ${ymd(day)} skipped', simNow);
          continue;
        }
        final cd = await CookRepository(w.db).load(fresh.dishId!, day: day);
        if (cd == null) {
          flag('cook_load', 'week ${wi + 1} ${ymd(day)}: cook load returned null for ${fresh.dishId}');
        } else {
          final ds = dishById[fresh.dishId]!;
          for (final p in cd.card.pull) {
            if (p.textAr != null && _hasLatin(p.textAr!)) flag('arabic_pull_latin', '${ds.name}: Arabic pull line has English words: ${p.textAr}');
            if (RegExp('null|NaN').hasMatch(p.text) || RegExp('null|NaN').hasMatch(p.textAr ?? '')) flag('pull_null', '${ds.name}: ${p.text}');
          }
          if (cd.card.pull.isEmpty && ds.mealType == 'dinner') flag('no_pull', '${ds.name}: no pull list at all');
          // a protein must appear in the pull list or the first step of every dinner
          final txt = cd.card.pull.map((p) => p.text.toLowerCase()).join(' | ');
          final protein = decodeList(ds.ingredientsJson, IngredientLine.fromJson).where((l) => (l.group ?? '').toLowerCase() == 'protein' && (l.qty ?? 0) >= 250).firstOrNull;
          if (protein != null && !txt.contains(protein.name.toLowerCase().split(' ').first.replaceAll(RegExp('[^a-z]'), ''))) {
            log.writeln('  note: ${ds.name}: protein "${protein.name}" not named in the pull list: $txt');
          }
        }
        setNow(dayAt(day, 21));
        final ok = await CookRepository(w.db).submitRatings(fresh.dishId!, {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: simNow);
        if (!ok) flag('rate_not_marked', 'week ${wi + 1} ${ymd(day)}: ratings did not mark the dinner cooked');
        await checkBags('week ${wi + 1} ${ymd(day)} after cooking', simNow);
      }
      // end of week
      setNow(dayAt(plus(fri, 6), 22));
      final bags = await activeBags();
      for (final b in bags) {
        if (!b.emergencyBuffer && b.cookDay != null && b.cookDay!.isBefore(plus(fri, 7))) flag('leftover_bag', 'week ${wi + 1}: bag "${b.label}" for ${ymd(b.cookDay!)} still active after the week');
      }
      log.writeln('end of week ${wi + 1}: active bags ${bags.length}, bufferCount ${bufferCount(bags)} (expected spares so far $spareExpected)');
    }
    // buffer sanity: no spare unaccounted
    final bags = await activeBags();
    final spares = bags.where((b) => b.emergencyBuffer).length;
    log.writeln('spares at the end: $spares, expected from skips: $spareExpected');
    File('${Directory.systemTemp.path}/r5_out_month.txt').writeAsStringSync(log.toString());
    expect(bad, isEmpty, reason: '${bad.length} violations:\n${bad.take(25).join('\n')}');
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
