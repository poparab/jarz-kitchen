// Round 4 screen audit (R4-U1..U6): the real screens and providers over the real seed.
// Run: bash tool/check.sh test test/round4/r4_ui_test.dart
@Timeout(Duration(minutes: 12))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
import 'package:jarz_kitchen/core/service_card_of.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/kitchen/kitchen_hub_screen.dart';
import 'package:jarz_kitchen/features/planner/dish_picker.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/protein_fix.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart' show PrepSummary, prepPlanChangedProvider;
import 'package:jarz_kitchen/features/today/mise_cards.dart';
import 'package:jarz_kitchen/features/today/service_on_today.dart';

import '../scenarios/harness.dart';
import '../w3/w3_helpers.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  // a fresh database per test: a widget test leaves its queries in a finished fake-async zone, and the next test would wait on them
  setUp(() async {
    SerialQueue.resetAll(); // the global queues keep a finished test's tail, which never completes in this test's zone
    await w.init();
  });
  tearDown(() => w.close());
  quietDrift();

  // ------------------------------------------------------------------------------ R4-U1
  testWidgets('R4-U1: By dish counts the same jobs as the header, so every "N of M done" reaches M of M', (t) async {
    final pick = await t.runAsync(() async {
      BuiltSession? pick;
      for (var seed = 1; seed <= 12 && pick == null; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final f = (await w.buildAll(fri))['friday']!;
        if (f.result.tasks.any((x) => x.kind == 'passive')) pick = f;
      }
      if (pick == null) return null;
      final repo = PrepRepository(w.db);
      for (final x in pick.result.tasks.where((x) => x.kind != 'passive')) {
        await repo.setDone(pick.row, x.key, true);
      }
      return pick;
    });
    expect(pick, isNotNull, reason: 'no seeded week has a passive rest row on Friday');
    await pumpScreen(t, w.db, const PrepScreen(), at: DateTime(2026, 12, 18, 16), size: const Size(400, 3000));
    await settle(t);
    await t.tap(find.text('By dish'));
    await settle(t);
    final counts = <RegExp>[RegExp(r'^(\d+) of (\d+) done$')];
    var seen = 0;
    for (final e in find.byType(Text).evaluate()) {
      final txt = (e.widget as Text).data ?? '';
      final m = counts.first.firstMatch(txt);
      if (m == null) continue;
      seen++;
      expect(m.group(1), m.group(2), reason: 'By dish says "$txt" after every listed job was ticked');
    }
    expect(seen, greaterThan(0));
    expect(find.textContaining('tasks done'), findsOneWidget);
    await unmountAll(t);
  });

  // ------------------------------------------------------------------------------ R4-U2
  group('R4-U2 the catch-up card', () {
    test('the card opens the week it counts', () {
      expect(prepRouteFor(DateTime(2026, 12, 18)), '/prep?week=2026-12-18');
    });

    test('Wednesday: the catch-up card is on (dinners still ahead); Thursday evening: off (the only dinner left is tonight\'s)', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final built = await w.buildAll(fri);
      final repo = PrepRepository(w.db);
      for (final k in ['friday', 'saturday']) {
        for (final x in built[k]!.result.tasks) {
          await repo.setDone(built[k]!.row, x.key, true);
        }
      }
      // keep only a dinner on Wednesday and one on Thursday: nothing cooked, the Tuesday session never happened
      await (w.db.delete(w.db.planEntries)..where((e) => e.slot.equals('dinner') & e.day.isNotIn([DateTime(2026, 12, 23), DateTime(2026, 12, 24)]))).go();
      Future<bool> ahead(DateTime now) async {
        final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db), clockProvider.overrideWith(() => FakeClock(now))]);
        final sub = c.listen(catchUpDinnersAheadProvider(fri), (_, __) {});
        bool? v;
        for (var i = 0; i < 100 && v == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          v = c.read(catchUpDinnersAheadProvider(fri)).value;
        }
        sub.close();
        c.dispose();
        return v ?? false;
      }

      expect(await ahead(DateTime(2026, 12, 23, 10)), isTrue, reason: 'Wednesday morning: Wednesday and Thursday dinners are ahead');
      expect(await ahead(DateTime(2026, 12, 24, 10)), isTrue, reason: 'Thursday morning: tonight\'s dinner can still use the work');
      expect(await ahead(DateTime(2026, 12, 24, 18)), isFalse, reason: 'Thursday evening: only tonight\'s dinner is left; a 19:30 session cannot help it');
      expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: PrepSummary(taskCount: 3, doneCount: 0, built: false), dinnersAhead: false), isFalse);
    });
  });

  // ------------------------------------------------------------------------------ R4-U3
  group('R4-U3 a dish swapped in after prep', () {
    final churrasco = () => w.dishes['dish-lib-main-093']!;

    test('it has a service card with the protein and the chimichurri', () {
      final card = serviceCardOf(churrasco());
      expect(card.pull, isNotEmpty);
      final all = card.pull.map((p) => p.text).join(' | ');
      expect(all, contains('Beef sirloin'));
      expect(all, contains('750'));
      expect(all, contains('Chimichurri'));
      expect(all, contains('Garlic 15 g'));
      expect(card.pull.map((p) => p.textAr ?? '').join(' ').isNotEmpty, isTrue);
    });

    test('step 1 shows the beef weight and step 2 every chimichurri line', () {
      final d = churrasco();
      final lines = decodeList(d.ingredientsJson, IngredientLine.fromJson);
      final steps = decodeList(d.stepsJson, CookStep.fromJson);
      final s1 = stepQuantityLines(steps[0].text, lines);
      expect(s1.any((l) => l.name.contains('Beef') && l.qty == 750), isTrue, reason: s1.map((l) => l.name).join(', '));
      final s2 = stepQuantityLines(steps[1].text, lines).map((l) => l.name.toLowerCase()).join(' | ');
      for (final n in ['parsley', 'oregano', 'garlic', 'vinegar', 'olive oil']) {
        expect(s2, contains(n));
      }
    });

    test('no step text of any dish carries developer wording', () {
      final dev = RegExp(r'setout task|\bthe \w+ task\b|this task', caseSensitive: false);
      for (final d in w.dishes.values) {
        for (final s in decodeList(d.stepsJson, CookStep.fromJson)) {
          expect(dev.hasMatch(s.text), isFalse, reason: '${d.id}: ${s.text}');
          expect(dev.hasMatch(s.textAr ?? ''), isFalse, reason: '${d.id}: ${s.textAr}');
        }
      }
    });

    testWidgets('Today\'s service block lists the pull list for the swapped-in churrasco', (t) async {
      await pumpScreen(t, w.db, Scaffold(body: SingleChildScrollView(child: DinnerServiceSection(dish: churrasco(), day: day(5)))), at: DateTime(2026, 12, 23, 12));
      await settle(t);
      expect(find.textContaining('Beef sirloin'), findsWidgets);
      expect(find.textContaining('Chimichurri'), findsWidgets);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------------------ R4-U4
  testWidgets('R4-U4: the cheese-only shakshuka cup never asks for mini kofta from the freezer', (t) async {
    final cup = w.dishes['dish-bf-shakshuka-cup']!;
    final tomorrow = DateTime(2026, 12, 20);
    await t.runAsync(() async {
    await w.reset();
    await w.entry(tomorrow, 'breakfast', cup.id);
    // a jar of a component of the dish sits in the FRIDGE: it must not stand for frozen kofta
    final ref = decodeList(cup.componentsJson, DishComponentRef.fromJson);
    if (ref.isNotEmpty) {
      await w.db.into(w.db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'pb1', componentId: ref.first.componentId, name: 'jar', madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 25), qty: 100, qtyLeft: 100));
    }
    });
    await pumpScreen(t, w.db, const Scaffold(body: SingleChildScrollView(child: NightBeforeCard())), at: DateTime(2026, 12, 19, 21));
    await settle(t);
    expect(find.textContaining('mini kofta'), findsNothing);
    await unmountAll(t);
    await t.runAsync(() => w.db.into(w.db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'kb', label: 'kofta', packedOn: DateTime(2026, 12, 18), dishId: Value(cup.id))));
    await pumpScreen(t, w.db, const Scaffold(body: SingleChildScrollView(child: NightBeforeCard())), at: DateTime(2026, 12, 19, 21));
    await settle(t);
    expect(find.textContaining('mini kofta'), findsNothing);
    await unmountAll(t);
    await t.runAsync(() async {
      await w.db.delete(w.db.freezerBags).go();
      await w.db.delete(w.db.prepBatches).go();
    });
  });

  // ------------------------------------------------------------------------------ R4-U5
  group('R4-U5 Arabic jars and notes', () {
    test('every component has an Arabic name with Arabic letters', () {
      for (final c in w.compRows.values) {
        expect(RegExp(r'[؀-ۿ]').hasMatch(c.nameAr ?? ''), isTrue, reason: c.id);
      }
    });

    test('jarName shows the Arabic component name in Arabic and keeps a variant suffix', () {
      final b = PrepBatch(id: 'b', updatedAt: DateTime(2026), deleted: false, componentId: 'cmp-x', name: 'Garlic yogurt', madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 22), qty: 1, qtyLeft: 1, unit: 'g', location: 'fridge', status: 'active');
      expect(jarName(b, {'cmp-x': 'Garlic yogurt'}, {'cmp-x': 'زبادي بالثوم'}, true), 'زبادي بالثوم');
      expect(jarName(b, {'cmp-x': 'Garlic yogurt'}, {'cmp-x': 'زبادي بالثوم'}, false), 'Garlic yogurt');
      expect(jarName(b, {}, {}, true), 'Garlic yogurt');
    });

    testWidgets('Fridge & freezer in Arabic lists the jar by its Arabic name', (t) async {
      final c = w.compRows.values.firstWhere((c) => c.nameAr != null);
      await t.runAsync(() async {
      await w.reset();
      await w.db.into(w.db.prepBatches).insert(PrepBatchesCompanion.insert(id: 'pj', componentId: c.id, name: c.name, madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 25), qty: 100, qtyLeft: 100));
      });
      await pumpScreen(t, w.db, const FreezerScreen(), at: DateTime(2026, 12, 19, 10), arabic: true);
      await settle(t);
      expect(find.text(c.nameAr!), findsOneWidget);
      await unmountAll(t);
      await t.runAsync(() => w.db.delete(w.db.prepBatches).go());
    });

    test('the thaw notes of Adana, yakitori, shrimp and kebab halabi have an Arabic version without English words', () {
      for (final id in ['dish-a6', 'dish-b7', 'dish-a4', 'dish-lib-main-004', 'dish-scout-adana-kebab', 'dish-scout-momo-yakitori']) {
        final fz = FreezerInfo.parse(w.dishes[id]!.freezerJson);
        expect(fz.labelNoteAr, isNotNull, reason: id);
        expect(RegExp(r'[A-Za-z]{3,}').hasMatch(fz.labelNoteAr!), isFalse, reason: '$id: ${fz.labelNoteAr}');
      }
    });

    test('bagArabicProvider gives the Arabic note of a bag whose dish has no at-thaw items', () async {
      final d = w.dishes['dish-a6']!;
      final bag = FreezerBag(
          id: 'ab', updatedAt: DateTime(2026), deleted: false, label: 'x', dishId: d.id, packedOn: DateTime(2026, 12, 18), cookDay: DateTime(2026, 12, 22), location: 'freezer', status: 'frozen',
          emergencyBuffer: false, atThaw: FreezerInfo.parse(d.freezerJson).labelNote);
      final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
      addTearDown(c.dispose);
      final ar = await c.read(bagArabicProvider(bag).future);
      expect(ar.note, FreezerInfo.parse(d.freezerJson).labelNoteAr);
    });
  });

  // ------------------------------------------------------------------------------ R4-U6
  group('R4-U6', () {
    test('the protein Fix never swaps Friday\'s cook-fresh dinner or Saturday\'s chef\'s night', () {
      final dinners = [for (final d in w.dishes.values) if (d.mealType == 'dinner' && d.status != 'drop') d]..sort((a, b) => (a.proteinPerPortion ?? 0).compareTo(b.proteinPerPortion ?? 0));
      var swapsWhenAllowed = 0;
      final breakfasts = [for (final d in w.dishes.values) if (d.mealType == 'breakfast' && d.status != 'drop') d]..sort((a, b) => (a.proteinPerPortion ?? 0).compareTo(b.proteinPerPortion ?? 0));
      for (final low in dinners.take(25)) {
        for (var i = 0; i < 7; i++) {
          final entries = [
            PlanEntry(id: 'b$i', updatedAt: DateTime(2026), deleted: false, day: day(i), slot: 'breakfast', dishId: breakfasts.first.id, carbDay: false, status: 'planned'),
            PlanEntry(id: 'e$i', updatedAt: DateTime(2026), deleted: false, day: day(i), slot: 'dinner', dishId: low.id, carbDay: false, status: 'planned'),
          ];
          for (final p in ['him', 'her']) {
            // no snacks offered: only a dinner swap can fix the shortfall
            final fix = planProteinFix(day: day(i), personId: p, weekEntries: entries, dishes: w.dishes.values.toList(), people: w.people, allowed: (d) => d.mealType == 'dinner');
            if (i == 0 || i == 1) {
              expect(fix?.swapTo, isNull, reason: '${low.id} on day $i');
              // the same call with the guard off (what the auto-plan uses) would have swapped it: the test bites
              final open = planProteinFix(day: day(i), personId: p, weekEntries: entries, dishes: w.dishes.values.toList(), people: w.people, allowed: (d) => d.mealType == 'dinner', allowFriSat: true);
              if (open?.swapTo != null) swapsWhenAllowed++;
            }
          }
        }
      }
      expect(swapsWhenAllowed, greaterThan(0), reason: 'the fixture never offers a Friday/Saturday swap, so the guard is not exercised');
    });

    testWidgets('the picker words a repeat for the choice, not as an existing count', (t) async {
      final entries = (await t.runAsync(() async {
        await w.reset();
        await w.entry(day(3), 'dinner', 'dish-scout-kofta-el-hati');
        return w.db.select(w.db.planEntries).get();
      }))!;
      for (final pickDay in [day(3), day(4)]) {
        await pumpScreen(t, w.db, Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => showDishPicker(c, slot: 'dinner', day: pickDay, weekEntries: entries), child: const Text('open')))),
            at: DateTime(2026, 12, 19, 10), size: const Size(500, 2400));
        await t.tap(find.text('open'));
        await settle(t);
        await t.enterText(find.byType(TextField).first, 'Kofta el Hati with tahini sauce and tomato-onion salad');
        await settle(t);
        if (pickDay == day(3)) {
          expect(find.textContaining('this would be time'), findsNothing, reason: 'the dish already in this slot counts once');
        } else {
          expect(find.textContaining('this would be time 2'), findsOneWidget);
        }
        expect(find.textContaining('planned 2 times'), findsNothing);
        await unmountAll(t);
      }
    });

    test('a swap and swap-back leaves the plan identical: no "Plan changed" chip, a real change shows it', () async {
      await w.reset();
      await w.autoWeek(fri, 5, midweek: DateTime.tuesday);
      await w.buildAll(fri);
      final repo = PrepRepository(w.db);
      final fp = await repo.planFingerprint(fri);
      // swap Tuesday and Wednesday dinners and back, through the real plan code
      final plan = PlanRepository(w.db);
      await plan.swapDays(day(4), day(5), 'dinner');
      await plan.swapDays(day(4), day(5), 'dinner');
      expect(await repo.planFingerprint(fri), fp);
      final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
      addTearDown(c.dispose);
      expect(await c.read(prepPlanChangedProvider((fridayOfWeek: fri, kind: 'friday')).future), isFalse);
      await w.entry(day(2), 'lunch', 'dish-a1');
      await plan.swapDays(day(4), day(5), 'dinner');
      c.invalidate(prepPlanChangedProvider((fridayOfWeek: fri, kind: 'friday')));
      expect(await c.read(prepPlanChangedProvider((fridayOfWeek: fri, kind: 'friday')).future), isTrue);
    });

    test('Friday\'s fresh fish does not say "(thawed)", the other days keep it', () async {
      final b4 = w.dishes['dish-b4']!;
      final fresh = serviceCardOf(b4, cookDay: day(0));
      expect(fresh.pull.map((p) => p.text).join(' '), isNot(contains('(thawed)')));
      expect(fresh.pull.map((p) => p.textAr ?? '').join(' '), isNot(contains('(متفلّجة)')));
      final other = serviceCardOf(w.dishes['dish-a5']!, cookDay: day(3));
      expect(other.pull.map((p) => p.text).join(' '), contains('(thawed)'));
    });

    testWidgets('the Kitchen hub shows ONE inventory count', (t) async {
      final c0 = w.compRows.values.first;
      await t.runAsync(() async {
        await w.reset();
        await w.db.into(w.db.prepBatches).insert(PrepBatchesCompanion.insert(id: 'h1', componentId: c0.id, name: c0.name, madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 25), qty: 1, qtyLeft: 1, location: const Value('freezer')));
        // a weekly fridge jar is not freezer stock: never counted
        await w.db.into(w.db.prepBatches).insert(PrepBatchesCompanion.insert(id: 'h3', componentId: c0.id, name: c0.name, madeOn: DateTime(2026, 12, 18), useBy: DateTime(2026, 12, 25), qty: 1, qtyLeft: 1));
        await w.db.into(w.db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'h2', label: 'x', packedOn: DateTime(2026, 12, 18)));
      });
      await pumpScreen(t, w.db, const KitchenHubScreen(), at: DateTime(2026, 12, 19, 10));
      await settle(t);
      expect(find.textContaining(RegExp(r'\bjars?\b')), findsNothing);
      expect(find.textContaining(RegExp(r'\bbags?\b')), findsNothing);
      expect(find.text('2 items'), findsOneWidget);
      await unmountAll(t);
      await t.runAsync(() async {
        await w.db.delete(w.db.prepBatches).go();
        await w.db.delete(w.db.freezerBags).go();
      });
    });
  });
}
