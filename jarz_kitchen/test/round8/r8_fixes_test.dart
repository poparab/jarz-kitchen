// Round 8: R8-U1 (rating a dinner marks it cooked), R8-U2 (no job for a cooked or past dinner), R8-U3 (a rebuild after the
// session's own evening moves its unticked jobs on), R8-U4 (a Fix that does not clear is not offered), R8-U5 (one bag-status
// line everywhere) and the R8-U6 list.
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart' show expiryChipText;
import 'package:jarz_kitchen/features/planner/dish_picker.dart' show dedupeForPicker;
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/protein_fix.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/today/today_repository.dart';
import 'package:jarz_kitchen/features/train/progression.dart';

import '../planner/swipe_deck_test.dart' show mk;
import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);

DateTime at(DateTime d, int h, [int m = 0]) => DateTime(d.year, d.month, d.day, h, m);

/// Changes the plan after the week was built: other dishes on three nights.
Future<void> editPlan(int seed) async {
  final plan = PlanRepository(w.db);
  final dins = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get()
    ..sort((a, b) => a.day.compareTo(b.day));
  final used = {for (final d in dins) d.dishId};
  final fresh = [
    for (final d in w.dishes.values)
      if (d.mealType == 'dinner' && d.status == 'active' && !used.contains(d.id) && decodeList(d.componentsJson, DishComponentRef.fromJson).length >= 2) d
  ]..sort((a, b) => a.id.compareTo(b.id));
  for (var i = 0; i < 3 && i < dins.length - 1; i++) {
    await plan.setSlot(dins[i + 1].day, 'dinner', fresh[(seed * 3 + i) % fresh.length].id);
  }
}

void main() {
  setUpAll(() async {
    await w.init(clock: DateTime(2026, 12, 17, 18));
    await initializeDateFormatting('ar');
  });
  tearDownAll(() => w.close());

  // ------------------------------------------------------------------------------------------------ R8-U1
  group('R8-U1: one "mark cooked" for Today rating, Cook > Finish and Plan > Cooked', () {
    final day = DateTime(2026, 12, 21);

    Future<Map<String, Object?>> endState(Future<void> Function(PlanEntry e, String dishId) act) async {
      await w.reset();
      await w.db.delete(w.db.ratings).go();
      final dish = w.dishes.values.firstWhere((d) =>
          d.mealType == 'dinner' &&
          d.status == 'active' &&
          decodeList(d.componentsJson, DishComponentRef.fromJson).any((r) => (r.qty ?? 0) > 0));
      await w.entry(day, 'dinner', dish.id);
      await w.db.into(w.db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'b1', label: 'x', packedOn: DateTime(2026, 12, 18), dishId: Value(dish.id), cookDay: Value(day)));
      for (final r in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
        await w.db.into(w.db.prepBatches).insert(PrepBatchesCompanion.insert(
            id: 'jar-${r.componentId}', componentId: r.componentId, name: r.componentId, madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 30), qty: 5000, qtyLeft: 5000, unit: const Value('g')));
      }
      final e = await (w.db.select(w.db.planEntries)..where((t) => t.dishId.equals(dish.id))).getSingle();
      await act(e, dish.id);
      final fresh = await (w.db.select(w.db.planEntries)..where((t) => t.id.equals(e.id))).getSingle();
      final bag = await (w.db.select(w.db.freezerBags)..where((t) => t.id.equals('b1'))).getSingle();
      final jars = await (w.db.select(w.db.prepBatches)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
      final record = await getSetting(w.db, consumedKey(e.id));
      return {
        'status': fresh.status,
        'bag': bag.status,
        'jars': [for (final j in jars) '${j.id}:${j.qtyLeft.toStringAsFixed(1)}'].join(','),
        'record': record != null,
      };
    }

    test('the three entry points end in the same state: cooked, bag used, jars drawn down, undo record kept', () async {
      final today = await endState((e, dishId) async {
        expect(await rateDinnerEntry(w.db, e, 'him', 'keep'), isTrue);
      });
      final cook = await endState((e, dishId) async {
        await CookRepository(w.db).submitRatings(dishId, {'him': const PersonVerdict('keep')}, now: at(day, 20));
      });
      final plan = await endState((e, dishId) => PlanRepository(w.db).setStatus(e.id, 'cooked'));
      expect(plan['status'], 'cooked');
      expect(plan['bag'], 'used');
      expect(plan['record'], isTrue);
      expect((plan['jars'] as String).contains(':5000.0'), isFalse, reason: 'a jar was drawn down');
      expect(cook, plan, reason: 'Cook > Finish ends like Plan > Cooked');
      expect(today, plan, reason: 'rating from Today ends like Plan > Cooked (before the fix the dinner stayed planned)');
    });

    test('a rated dinner is cooked: Coach counts it and its bag is not left to "discard"', () async {
      final s = await endState((e, dishId) async => rateDinnerEntry(w.db, e, 'her', 'tweak'));
      expect(s['status'], 'cooked');
      expect(s['bag'], 'used');
    });

    test('a skipped or eaten-out dinner asks first: nothing is written until it is confirmed', () async {
      await w.reset();
      final dish = w.dishes.values.firstWhere((d) => d.mealType == 'dinner' && d.status == 'active');
      for (final away in ['skipped', 'eaten_out']) {
        await w.reset();
        await w.db.delete(w.db.ratings).go();
        await w.entry(day, 'dinner', dish.id, status: away);
        final e = await (w.db.select(w.db.planEntries)).getSingle();
        expect(await rateDinnerEntry(w.db, e, 'him', 'keep'), isFalse);
        expect(await w.db.select(w.db.ratings).get(), isEmpty, reason: 'no rating before the answer');
        expect((await (w.db.select(w.db.planEntries)).getSingle()).status, away);
        expect(await rateDinnerEntry(w.db, e, 'him', 'keep', confirmedAte: true), isTrue);
        expect((await (w.db.select(w.db.planEntries)).getSingle()).status, 'cooked');
        expect(await w.db.select(w.db.ratings).get(), hasLength(1));
      }
    });

    test('Cook > Finish on a skipped dinner leaves it skipped unless the screen confirmed', () async {
      await w.reset();
      final dish = w.dishes.values.firstWhere((d) => d.mealType == 'dinner' && d.status == 'active');
      await w.entry(day, 'dinner', dish.id, status: 'skipped');
      final repo = CookRepository(w.db);
      expect(await repo.hasAwayDinner(dish.id, now: at(day, 20)), isTrue);
      expect(await repo.submitRatings(dish.id, {'him': const PersonVerdict('keep')}, now: at(day, 20)), isFalse);
      expect((await (w.db.select(w.db.planEntries)).getSingle()).status, 'skipped');
      expect(await repo.submitRatings(dish.id, {'him': const PersonVerdict('keep')}, now: at(day, 20), markSkipped: true), isTrue);
      expect((await (w.db.select(w.db.planEntries)).getSingle()).status, 'cooked');
    });
  });

  // ------------------------------------------------------------------------------------------------ R8-U2
  group('R8-U2: no job for a cooked or past dinner', () {
    final tue = at(fri.add(const Duration(days: 4)), 12);

    test('the live session offers no task for a dish whose dinners are all cooked or past (job_for_past_or_cooked_dinner)', () async {
      final repo = PrepRepository(w.db);
      for (var seed = 1; seed <= 4; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed);
        await w.buildAll(fri, now: fri.subtract(const Duration(days: 1)));
        // Sunday's dinner was cooked and Friday and Saturday are past (today is Tuesday)
        final dins = await (w.db.select(w.db.planEntries)..where((t) => t.slot.equals('dinner'))).get();
        final sun = dins.firstWhere((e) => e.day == fri.add(const Duration(days: 2)));
        await PlanRepository(w.db).setStatus(sun.id, 'cooked');
        final entries = await w.db.select(w.db.planEntries).get();
        final ahead = {for (final e in entries) if (e.dishId != null && e.status == 'planned' && !e.day.isBefore(dateOnly(tue))) e.dishId!};
        final gone = {for (final e in entries) if (e.dishId != null && !ahead.contains(e.dishId)) e.dishId!};
        expect(gone, isNotEmpty);
        final live = await repo.liveSession(fri, 'midweek', now: tue);
        final bad = [for (final t in live.result.tasks) if (gone.contains(t.dishId)) t.key];
        expect(bad, isEmpty, reason: 'seed $seed: tasks for past or cooked dinners: $bad');
      }
    });

    test('ticking a stale pack job never creates a bag for a past cook day', () async {
      final repo = PrepRepository(w.db, clock: () => tue);
      await w.reset();
      await w.autoWeek(fri, 2);
      final built = await w.buildAll(fri, now: fri.subtract(const Duration(days: 1)));
      final row = built['friday']!.row;
      final tasks = decodeList(row.timelineJson, ScheduledTask.fromJson);
      final stale = [for (final t in tasks) if (parsePackKey(t.key) != null && parsePackKey(t.key)!.cookDay.isBefore(dateOnly(tue))) t.key];
      expect(stale, isNotEmpty, reason: 'the fixture has a pack job for a dinner before Tuesday');
      for (final k in stale) {
        await repo.setDone(row, k, true);
        final p = parsePackKey(k)!;
        final bags = await (w.db.select(w.db.freezerBags)..where((t) => t.dishId.equals(p.dishId) & t.cookDay.equals(p.cookDay))).get();
        expect(bags, isEmpty, reason: '$k made a bag for a cook day that is past');
      }
    });
  });

  // ------------------------------------------------------------------------------------------------ R8-U3
  group('R8-U3: Friday night rebuild moves the unticked jobs into a live session', () {
    test('prepToday: the session day counts as tomorrow once the session is over, never earlier', () {
      expect(prepToday(at(fri, 12), fri, 4), fri);
      expect(prepToday(at(fri, 20, 29), fri, 4), fri);
      expect(prepToday(at(fri, 21, 30), fri, 4), fri.add(const Duration(days: 1)));
      expect(prepToday(at(fri.add(const Duration(days: 2)), 22), fri, 4), fri.add(const Duration(days: 2)), reason: 'no session on Sunday');
    });

    test('after a plan edit at 21:30 every unticked job is in Saturday or mid-week, none in the finished Friday session', () async {
      final repo = PrepRepository(w.db, clock: () => at(fri, 17));
      var checked = 0;
      for (var seed = 1; seed <= 6; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed);
        final built = await w.buildAll(fri, now: fri.subtract(const Duration(days: 1)));
        final fridayRow = built['friday']!.row;
        for (final t in decodeList(fridayRow.timelineJson, ScheduledTask.fromJson)) {
          await repo.setDone(fridayRow, t.key, true);
        }
        await editPlan(seed);
        final night = at(fri, 21, 30);
        await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: night);
        final mi = await repo.midweekIndex();
        final rows = {for (final k in sessionKinds) k: await repo.sessionFor(sessionDayOf(fri, k, mi), k)};
        final fr = rows['friday']!;
        final done = decodeDone(fr.doneJson);
        final unticked = [for (final t in decodeList(fr.timelineJson, ScheduledTask.fromJson)) if (!(done[t.key] ?? false)) t.key];
        expect(unticked, isEmpty, reason: 'seed $seed: unticked jobs stranded in the finished Friday session: $unticked');
        // every job the plan still needs that was not ticked is in exactly one LIVE session
        final list = await repo.computePrepList(fri, today: prepToday(night, fri, mi));
        final where = <String, List<String>>{};
        for (final k in sessionKinds) {
          final row = rows[k];
          if (row == null) continue;
          for (final t in decodeList(row.timelineJson, ScheduledTask.fromJson)) {
            if (batchKeyOfTask(t.key) != null) (where[t.key] ??= []).add(k);
          }
        }
        final tooMuch = <String>{};
        for (final k in ['saturday', 'midweek']) {
          final row = rows[k];
          if (row != null) tooMuch.addAll(MiseSnapshot.decode(await getSetting(w.db, miseSettingKey(row.id))).tooMuch.map((n) => n.name));
        }
        for (final b in list.batches) {
          if (b.atThaw || (done[b.taskKey] ?? false)) continue;
          if (b.frozen && list.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session)) continue;
          final in_ = where[b.taskKey] ?? const <String>[];
          // work that fitted nowhere is named in a live session's "too much" note, which is also a place that is not past
          if (in_.isEmpty && tooMuch.contains(b.name)) continue;
          expect(in_.where((k) => k != 'friday'), hasLength(1), reason: 'seed $seed: ${b.name} (${b.session}) is in ${in_.isEmpty ? 'no session' : in_.join(' and ')}');
          expect(in_.contains('friday'), isFalse, reason: 'seed $seed: ${b.name} sits in the past Friday session');
          checked++;
        }
      }
      expect(checked, greaterThan(0));
    });

    test('a plan edit at 21:30 builds Saturday\'s live session with the dish jobs of the new dinners', () async {
      final repo = PrepRepository(w.db, clock: () => at(fri, 17));
      await w.reset();
      await w.autoWeek(fri, 3);
      final built = await w.buildAll(fri, now: fri.subtract(const Duration(days: 1)));
      for (final t in decodeList(built['friday']!.row.timelineJson, ScheduledTask.fromJson)) {
        await repo.setDone(built['friday']!.row, t.key, true);
      }
      await editPlan(3);
      final live = await repo.liveSession(fri, 'saturday', now: at(fri, 21, 30));
      expect(live.caughtUp.map((p) => p.kind), contains('friday'), reason: 'Saturday carries the finished Friday session');
    });
  });

  // ------------------------------------------------------------------------------------------------ R8-U4
  group('R8-U4: the protein Fix is offered only when it clears the shortfall for both people', () {
    final mon = DateTime(2026, 12, 14);
    PlanEntry entry(String slot, String id) => PlanEntry(id: '$slot-$id', updatedAt: DateTime(2026), deleted: false, day: mon, slot: slot, dishId: id, carbDay: false, status: 'planned');
    Person person(String id, int minG) =>
        Person(id: id, updatedAt: DateTime(2026), deleted: false, name: id, portionFactor: id == 'him' ? 2 : 1, exclusionsJson: '[]', ttcSafety: id == 'her', proteinMinG: minG);
    Dish withNums(Dish d, double kcal, double protein) => d.copyWith(kcalPerPortion: Value(kcal), proteinPerPortion: Value(protein));
    final dishes = [
      withNums(mk('bf', mealType: 'breakfast', protein: 'eggs'), 400, 30),
      withNums(mk('d0', protein: 'chicken'), 450, 35),
      withNums(mk('d1', protein: 'chicken'), 500, 50),
    ];
    final base = [entry('breakfast', 'bf'), entry('dinner', 'd0')];

    test('a fix that clears both is offered', () {
      final people = [person('him', 170), person('her', 90)];
      final fix = clearingProteinFix(day: mon, personId: 'him', weekEntries: base, dishes: dishes, people: people);
      expect(fix, isNotNull);
      expect(fix!.swapTo!.id, 'd1');
    });

    test('a fix that leaves her short (or anyone short) is not offered: the shortfall is shown plainly', () {
      final people = [person('him', 170), person('her', 140)];
      // planProteinFix still has a (partial) fix for him ...
      expect(planProteinFix(day: mon, personId: 'him', weekEntries: base, dishes: dishes, people: people), isNotNull);
      // ... but it does not clear her, so no button
      expect(clearingProteinFix(day: mon, personId: 'him', weekEntries: base, dishes: dishes, people: people), isNull);
      expect(clearingProteinFix(day: mon, personId: 'her', weekEntries: base, dishes: dishes, people: people), isNull);
    });
  });

  // ------------------------------------------------------------------------------------------------ R8-U5
  group('R8-U5: one bag-status line everywhere', () {
    final tue = DateTime(2026, 12, 22);
    FreezerBag bag({required DateTime useBy}) => FreezerBag(
        id: 'b', updatedAt: DateTime(2026), deleted: false, dishId: 'd1', label: 'Pollo', treatment: 'Pollo a la brasa', cookDay: tue, packedOn: DateTime(2026, 12, 19),
        useBy: useBy, location: 'fridge', status: 'thawing', emergencyBuffer: false);

    test('"Tomorrow\'s bag" never says "Cook it tomorrow" for a bag that expires before the dinner', () {
      final late = tomorrowProteinNote(tue, [bag(useBy: DateTime(2026, 12, 21))], {'d1'});
      expect(late, contains('Use by Mon · dinner Tue: cook earlier or discard'));
      expect(late, isNot(contains('Cook it tomorrow')));
      final lateAr = tomorrowProteinNote(tue, [bag(useBy: DateTime(2026, 12, 21))], {'d1'}, arabic: true);
      expect(lateAr, isNot(contains('اطبخه بكرة')));
      final fine = tomorrowProteinNote(tue, [bag(useBy: DateTime(2026, 12, 22))], {'d1'});
      expect(fine, contains('Cook it tomorrow'));
    });

    testWidgets('the Fridge chip and the card line are the same helper text', (t) async {
      late String chip;
      await t.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(builder: (c) {
          chip = expiryChipText(c, Expiry.expired, DateTime(2026, 12, 21), forDinner: tue);
          return const SizedBox();
        }),
      ));
      final b = bag(useBy: DateTime(2026, 12, 21));
      expect(bagConflictLine(b), chip);
      expect(chip, 'Use by Mon · dinner Tue: cook earlier or discard');
      expect(bagConflictLine(bag(useBy: DateTime(2026, 12, 22))), isNull);
    });

    test('the conflict wording lives in one place (the freezer logic) and no other screen words it itself', () {
      final hits = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final s = f.readAsStringSync();
        if (s.contains('cook earlier or discard') || s.contains('cook it earlier or discard')) hits.add(f.path.replaceAll('\\', '/'));
      }
      expect(hits, ['lib/features/freezer/freezer_logic.dart']);
    });
  });

  // ------------------------------------------------------------------------------------------------ R8-U6
  group('R8-U6', () {
    test('a braise in the pressure cooker is not hands-on: the Prep header and the Saturday window', () {
      const title = 'Batch braise: sear 12 min, aromatics, pressure 50 min + 15 natural release, shred, defat, reduce the liquid';
      final mins = attentionMinutes('burner', title, 85);
      expect(mins, lessThanOrEqualTo(25));
      expect(attentionMinutes('burner', 'Sear the steaks', 12), 12, reason: 'a short searing step stays fully hands-on');
      const braise = ScheduledTask(key: 'd:braise', dishId: 'd', title: title, who: 'him', kind: 'burner', startMin: 0, endMin: 85);
      const pack = ScheduledTask(key: 'd:pack', dishId: 'd', title: 'Portion', who: 'her', kind: 'hands', startMin: 85, endMin: 95);
      final s = summarizeSession([braise, pack]);
      expect(s.handsMin, lessThan(45), reason: 'the 65 passive minutes are not hands-on');
      expect(overrunMinOf('saturday', summarizeSession([braise])), 0, reason: 'a braise alone does not push Saturday over its hour');
      expect(overrunMinOf('friday', summarizeSession([braise])), 0);
    });

    testWidgets('the pull line counts every jar of the component', (t) async {
      PrepBatch jar(String id, double left) => PrepBatch(
          id: id, updatedAt: DateTime(2026), deleted: false, componentId: 'c1', name: 'Vinaigrette', madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 30),
          qty: 40, qtyLeft: left, unit: 'g', location: 'fridge', status: 'active');
      final jars = [jar('a', 23), jar('b', 35), jar('c', 23)];
      expect(stockLeftFor(jars, 'c1', DateTime(2026, 12, 23)), 81);
      late ({String text, bool missing})? line;
      await t.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(builder: (c) {
          line = pullStockLine(c, const PullItem(componentId: 'c1', text: 'Vinaigrette'), jars.first, needQty: 30, totalLeft: stockLeftFor(jars, 'c1', DateTime(2026, 12, 23)));
          return const SizedBox();
        }),
      ));
      expect(line!.missing, isFalse, reason: '81 g in three jars is enough for 30 g');
      expect(line!.text, contains('81 g left'));
    });

    test('no "deload" chip before anything was logged', () {
      expect(showDeloadChip(15, 0), isFalse);
      expect(showDeloadChip(15, 3), isTrue);
      expect(showDeloadChip(14, 3), isFalse);
    });

    test('library dishes have Arabic bag text: split note and freezer note', () {
      final dishes = w.dishes.values.where((d) => d.status != 'active').toList();
      var bags = 0;
      for (final d in dishes) {
        if ((d.splitNote ?? '').trim().isNotEmpty) {
          final ar = ServiceCard.parse(d.serviceJson).splitNoteAr ?? '';
          expect(RegExp(r'[\u0600-\u06FF]').hasMatch(ar), isTrue, reason: '${d.id} split note has no Arabic');
          expect(RegExp(r'[A-Za-z]{2,}').hasMatch(ar), isFalse, reason: '${d.id} split note Arabic has English');
          bags++;
        }
        final fz = FreezerInfo.parse(d.freezerJson);
        if ((fz.labelNote ?? '').isNotEmpty && (fz.labelNoteAr ?? '').isNotEmpty) {
          expect(RegExp(r'[A-Za-z]{3,}').hasMatch(fz.labelNoteAr!), isFalse, reason: '${d.id} label note Arabic has English');
        }
      }
      expect(bags, greaterThan(50));
      final withNote = [for (final d in dishes) if ((FreezerInfo.parse(d.freezerJson).labelNote ?? '').isNotEmpty) d];
      final missing = [for (final d in withNote) if ((FreezerInfo.parse(d.freezerJson).labelNoteAr ?? '').isEmpty) d.id];
      expect(missing, isEmpty, reason: 'library dishes with a freezer note and no Arabic version: $missing');
    });

    test('the dish picker lists one Adana kebab and one beef pho (same name or variant group)', () {
      // Curated 3-tier catalog drops duplicate pho/Adana variants; still exercise dedupeForPicker across all seed rows.
      final all = w.dishes.values.toList();
      expect(all.where((d) => d.name == 'Beef pho (no noodles)'), hasLength(2), reason: 'the library holds two rows named Beef pho (dinner and soup)');
      expect(all.where((d) => decodeStrings(d.tagsJson).contains('variant:adana-kebab')), hasLength(3), reason: 'the three Adana kebabs share one group');
      final listed = dedupeForPicker(all);
      expect(listed.where((d) => d.name == 'Beef pho (no noodles)'), hasLength(1));
      expect(listed.where((d) => decodeStrings(d.tagsJson).contains('variant:adana-kebab')), hasLength(1));
      expect(listed.length, lessThan(all.length));
    });
  });
}
