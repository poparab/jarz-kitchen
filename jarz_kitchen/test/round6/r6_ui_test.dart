// Round 6 UI fixes: R5-U3, U4, U5, U10 and the P3 groups (U6, U7, U8, U11).
@Timeout(Duration(minutes: 10))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/router.dart' show DeepLinkFrame;
import 'package:jarz_kitchen/core/sync/backend.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/coach/coach_screen.dart' show coachBackendHint;
import 'package:jarz_kitchen/features/cook/cook_mode_screen.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/library/dish_detail_screen.dart';
import 'package:jarz_kitchen/features/library/library_repository.dart';
import 'package:jarz_kitchen/features/planner/planner_screen.dart' show swapTargets;
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/settings/settings_screen.dart' show exclusionOptionsFor;
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shop_screen.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart' show addedAfterShoppingNote;
import 'package:jarz_kitchen/features/today/mise_cards.dart' show showMidweekPrepCard;
import 'package:jarz_kitchen/features/today/service_on_today.dart' show DinnerServiceSection;
import 'package:jarz_kitchen/features/track/track_repository.dart' show parseWaterTargetL;
import 'package:jarz_kitchen/features/track/track_widgets.dart' show KeypadField, showKeypadSheet;

import '../scenarios/harness.dart';
import '../w3/w3_helpers.dart';

Future<void> settleAll(WidgetTester t, {int n = 6}) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

PrepSummary sum(int total, int done) => PrepSummary(taskCount: total, doneCount: done, handsMin: 30, makespanMin: 30, built: true);

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  // ------------------------------------------------------------------ R5-U3
  test('R5-U3: Today\'s mid-week prep card is gone once every counted task is ticked, on the day itself too', () {
    expect(showMidweekPrepCard(onMidweekDay: true, lateWindow: false, sum: sum(3, 3), dinnersAhead: true), isFalse);
    expect(showMidweekPrepCard(onMidweekDay: true, lateWindow: false, sum: sum(3, 2), dinnersAhead: true), isTrue);
    expect(showMidweekPrepCard(onMidweekDay: true, lateWindow: false, sum: sum(0, 0), dinnersAhead: true), isFalse);
    expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: sum(3, 3), dinnersAhead: true), isFalse);
  });

  // ------------------------------------------------------------------ R5-U4
  group('R5-U4 bag state is truthful', () {
    FreezerBag bag({required String location, required String status, required DateTime cookDay, DateTime? useBy, String dishId = 'dish-a4'}) => FreezerBag(
        id: 'b1',
        updatedAt: DateTime(2026),
        deleted: false,
        dishId: dishId,
        label: 'Shrimp · Garlic-chili shrimp a la plancha · cook · packed 18 Dec',
        packedOn: DateTime(2026, 12, 18),
        cookDay: cookDay,
        useBy: useBy,
        location: location,
        status: status,
        emergencyBuffer: false);

    test('frozenBagForDinner finds a bag that is still in the freezer for that night, never a thawed one', () {
      final frozen = bag(location: 'freezer', status: 'frozen', cookDay: DateTime(2026, 12, 20));
      expect(frozenBagForDinner([frozen], 'dish-a4', DateTime(2026, 12, 20)), isNotNull);
      expect(frozenBagForDinner([frozen], 'dish-a4', DateTime(2026, 12, 21)), isNull);
      expect(frozenBagForDinner([frozen], 'dish-a3', DateTime(2026, 12, 20)), isNull);
      final thawed = bag(location: 'fridge', status: 'thawing', cookDay: DateTime(2026, 12, 20));
      expect(frozenBagForDinner([thawed], 'dish-a4', DateTime(2026, 12, 20)), isNull);
    });

    testWidgets('a swapped-in dinner whose bag is still frozen says so on Today, and never "From the fridge"', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
      final dish = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('dish-a4'))).getSingle()))!;
      final day = DateTime(2026, 12, 20);
      Future<void> pump() async {
        await pumpScreen(t, db, Scaffold(body: SingleChildScrollView(child: DinnerServiceSection(dish: dish, day: day))), at: DateTime(2026, 12, 20, 12), size: const Size(420, 1600));
        await settleAll(t);
      }

      await t.runAsync(() => db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: 'b1', label: 'Shrimp · plancha', packedOn: DateTime(2026, 12, 18), dishId: const Value('dish-a4'), cookDay: Value(day), useBy: Value(DateTime(2026, 12, 25)))));
      await pump();
      expect(find.byKey(const Key('still-frozen-note')), findsOneWidget);
      expect(find.textContaining('Still frozen'), findsOneWidget);
      expect(find.text('From the fridge'), findsNothing);
      await unmountAll(t);
      // once the bag is moved to the fridge the heading is the fridge's again
      await t.runAsync(() => (db.update(db.freezerBags)..where((b) => b.id.equals('b1'))).write(const FreezerBagsCompanion(location: Value('fridge'), status: Value('thawing'))));
      await pump();
      expect(find.byKey(const Key('still-frozen-note')), findsNothing);
      expect(find.text('From the fridge'), findsOneWidget);
      await unmountAll(t);
    });

    testWidgets('a fridge bag that expires before tomorrow\'s dinner says so with both dates (R7-B2), not "For Mon dinner"; "Use today" stays for a bag cooked tonight', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> insert(String id, DateTime cook) => db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: id,
          label: 'Chicken · Joojeh · $id',
          packedOn: DateTime(2026, 12, 18),
          cookDay: Value(cook),
          useBy: Value(DateTime(2026, 12, 20)),
          location: const Value('fridge'),
          status: const Value('thawing')));
      await t.runAsync(() async {
        await insert('later', DateTime(2026, 12, 21));
        await insert('tonight', DateTime(2026, 12, 20));
      });
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 20, 12), size: const Size(420, 2000));
      await settleAll(t);
      expect(find.text('Use by Sun · dinner Mon: cook earlier or discard'), findsOneWidget);
      expect(find.textContaining('For Mon dinner'), findsNothing);
      expect(find.text('Use today'), findsOneWidget);
      await unmountAll(t);
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 20, 12), arabic: true, size: const Size(420, 2000));
      await settleAll(t);
      expect(find.textContaining('اطبخه بدري أو ارميه'), findsOneWidget);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------ R5-U5
  group('R5-U5 the Full recipe salad step lists the salad\'s own lines', () {
    final w = World();
    setUpAll(() => w.init());
    tearDownAll(() => w.close());

    Future<Map<String, double>> cards(String dishId, int stepIdx, {bool arabic = false}) async {
      final cd = (await CookRepository(w.db).load(dishId))!;
      final step = cd.steps[stepIdx];
      final q = stepQuantityLines(step.text, cd.stepLines, stepTextAr: arabic ? step.textAr : null);
      return {for (final l in q) l.name.toLowerCase(): l.qty ?? -1};
    }

    for (final dishId in ['dish-a1', 'dish-b2']) {
      for (final arabic in [false, true]) {
        test('$dishId salad step (${arabic ? 'Arabic' : 'English'}): tomato 350, cucumber 300, onion 60, parsley 15', () async {
          final cd = (await CookRepository(w.db).load(dishId))!;
          final idx = cd.steps.indexWhere((s) => s.text.startsWith('Dice the tomato'));
          expect(idx, greaterThanOrEqualTo(0));
          final c = await cards(dishId, idx, arabic: arabic);
          expect(c['tomato'], 350, reason: '$c');
          expect(c['cucumber'], 300);
          expect(c.entries.where((e) => e.key.contains('onion')).map((e) => e.value), [60], reason: '$c');
          expect(c.entries.where((e) => e.key.contains('parsley')).map((e) => e.value), [15], reason: '$c');
          expect(c.length, 4, reason: 'only the salad lines: $c');
        });
      }
    }

    test('the grill and tray steps keep their own amounts', () async {
      final lamb = await cards('dish-b2', 1); // "Electric grill ... onions, tomatoes and peppers on first"
      expect(lamb.entries.any((e) => e.key.contains('onion') && e.value == 300), isTrue, reason: '$lamb');
      expect(lamb.entries.any((e) => e.key.contains('tomato') && e.value == 400), isTrue, reason: '$lamb');
      final bream = await cards('dish-a1', 0); // the tray bed
      expect(bream.entries.any((e) => e.key.contains('onion') && e.value == 150), isTrue, reason: '$bream');
      expect(bream.entries.any((e) => e.key.contains('tomato') && e.value == 150), isTrue, reason: '$bream');
    });
  });

  // ------------------------------------------------------------------ R5-U10
  group('R5-U10 a page opened by its address has the bottom navigation and a back arrow', () {
    Future<GoRouter> pumpRouter(WidgetTester t, AppDatabase db, String start) async {
      final router = GoRouter(initialLocation: start, routes: [
        GoRoute(path: '/', builder: (c, s) => const Scaffold(body: Text('home'))),
        GoRoute(path: '/library', builder: (c, s) => const Scaffold(body: Text('library page'))),
        for (final p in const ['/plan', '/kitchen', '/train', '/track']) GoRoute(path: p, builder: (c, s) => Scaffold(body: Text('tab $p'))),
        GoRoute(path: '/library/dish/:id', builder: (c, s) => DeepLinkFrame(tab: 2, child: DishDetailScreen(id: s.pathParameters['id']!))),
        GoRoute(path: '/library/edit/:id', builder: (c, s) => const Scaffold(body: Text('edit'))),
        GoRoute(path: '/cook/:id', builder: (c, s) => const Scaffold(body: Text('cook'))),
      ]);
      t.view.physicalSize = const Size(420, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ));
      await settleAll(t);
      return router;
    }

    testWidgets('refresh on the dish page: bottom navigation, and back goes to the Library', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
      await pumpRouter(t, db, '/library/dish/dish-a1');
      expect(find.byKey(const Key('deep-link-nav')), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await settleAll(t);
      expect(find.text('library page'), findsOneWidget);
      await unmountAll(t);
    });

    testWidgets('the nav bar leads to the other tabs', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
      await pumpRouter(t, db, '/library/dish/dish-a1');
      await t.tap(find.text('Plan'));
      await settleAll(t);
      expect(find.text('tab /plan'), findsOneWidget);
      await unmountAll(t);
    });

    testWidgets('pushed from a tab the page has no second bar, and back pops', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
      final router = await pumpRouter(t, db, '/');
      router.push('/library/dish/dish-a1');
      await settleAll(t);
      expect(find.byKey(const Key('deep-link-nav')), findsNothing);
      await t.tap(find.byType(BackButton));
      await settleAll(t);
      expect(find.text('home'), findsOneWidget);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------ P3
  test('R5-U6: the swap list offers no day that is already cooked', () {
    final days = [for (var i = 0; i < 7; i++) DateTime(2026, 12, 18 + i)];
    PlanEntry e(DateTime d, String status, {String slot = 'dinner'}) =>
        PlanEntry(id: '$d$slot', updatedAt: DateTime(2026), deleted: false, day: d, slot: slot, dishId: 'x', carbDay: false, status: status);
    final entries = [e(days[0], 'cooked'), e(days[1], 'cooked'), e(days[2], 'planned'), e(days[3], 'skipped'), e(days[0], 'planned', slot: 'breakfast')];
    final offered = swapTargets(days, entries, 'dinner', days[2]);
    expect(offered, [days[3], days[4], days[5], days[6]]);
    expect(swapTargets(days, entries, 'breakfast', days[2]).contains(days[0]), isTrue, reason: 'only the dinner of Fri was cooked');
  });

  test('R5-U11: each person\'s avoid chips are their own list, not the other\'s', () {
    final him = exclusionOptionsFor('him', {});
    final her = exclusionOptionsFor('her', {});
    for (final k in ['no_molokhia', 'no_okra', 'no_mushrooms']) {
      expect(him, isNot(contains(k)));
      expect(her, contains(k));
    }
    for (final k in ['no_salmon', 'no_minced_chicken', 'dislike:mullet', 'dislike:canned_tuna', 'dislike:chicken_liver']) {
      expect(her, isNot(contains(k)));
      expect(him, contains(k));
    }
    for (final k in ['allergen:oats', 'allergen:bulgur', 'no_pork', 'no_alcohol', 'no_cabbage']) {
      expect(him, contains(k));
      expect(her, contains(k));
    }
    // something already ticked stays visible so it can be un-ticked
    expect(exclusionOptionsFor('him', {'no_okra'}), contains('no_okra'));
  });

  test('R5-U11: Coach only says "Connect backend" when none is configured', () {
    expect(coachBackendHint(const BackendState(status: BackendStatus.notConfigured, checking: false), arabic: false), contains('Connect backend'));
    expect(coachBackendHint(const BackendState(status: BackendStatus.notConfigured, checking: true), arabic: false), isNull, reason: 'still checking');
    expect(coachBackendHint(const BackendState(status: BackendStatus.ready, checking: false), arabic: false), isNull);
    for (final s in [BackendStatus.signedOut, BackendStatus.error]) {
      final h = coachBackendHint(BackendState(status: s, checking: false), arabic: false)!;
      expect(h, isNot(contains('Connect backend')));
      expect(coachBackendHint(BackendState(status: s, checking: false), arabic: true)!, isNot(contains('اربط')));
    }
  });

  test('R5-U11: the water target never goes under 1.5 L', () {
    expect(parseWaterTargetL('0.5', 'him'), 3.0);
    expect(parseWaterTargetL('1', 'her'), 2.5);
    expect(parseWaterTargetL('1.5', 'her'), 1.5);
    expect(parseWaterTargetL('2.25', 'her'), 2.25);
  });

  testWidgets('R5-U8: the water keypad refuses 0.5 L and 1.3 L, takes 1.5 and 2.25 (steps of 0.25)', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    List<double?>? result;
    await pumpScreen(
        t,
        db,
        Builder(
            builder: (c) => Scaffold(
                body: Center(
                    child: FilledButton(
                        onPressed: () async => result = await showKeypadSheet(c, title: 'Water', fields: const [KeypadField(label: 'Litres', unit: 'L', initial: 3, min: 1.5, max: 8, step: 0.25)]),
                        child: const Text('open'))))));
    await t.tap(find.text('open'));
    await settleAll(t);
    FilledButton save() => t.widget<FilledButton>(find.ancestor(of: find.text('Save'), matching: find.byType(FilledButton)));
    Future<void> type(String s) async {
      for (final ch in s.split('')) {
        await t.tap(find.widgetWithText(FilledButton, ch).first);
        await t.pump();
      }
    }

    expect(find.byKey(const Key('keypad-step-hint')), findsOneWidget);
    Future<void> clear() async {
      for (var i = 0; i < 6; i++) {
        await t.tap(find.byIcon(Icons.backspace_outlined));
        await t.pump();
      }
    }

    await type('0.5');
    expect(save().onPressed, isNull, reason: '0.5 L is under the minimum');
    await clear();
    await type('1.3');
    expect(save().onPressed, isNull, reason: '1.3 is not a multiple of 0.25');
    await clear();
    await type('1.25');
    expect(save().onPressed, isNull, reason: '1.25 is under 1.5');
    await clear();
    await type('1.75');
    expect(save().onPressed, isNotNull);
    await clear();
    await type('2.25');
    expect(save().onPressed, isNotNull, reason: 'two decimals are typed for a step of 0.25');
    await t.tap(find.text('Save'));
    await settleAll(t);
    expect(result, [2.25]);
    await unmountAll(t);
  });

  test('R5-U11: a dish with only verdicts (no stars) is rated in the Library, with the same score Coach uses', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'd1', name: 'D', mealType: 'dinner'));
    for (final (p, v) in [('him', 'keep'), ('her', 'tweak')]) {
      await db.into(db.ratings).insert(RatingsCompanion.insert(id: 'r$p', dishId: 'd1', person: p, day: DateTime(2026, 12, 18), verdict: v));
    }
    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    final sub = c.listen(allRatingsProvider, (_, __) {});
    addTearDown(sub.close);
    await c.read(allRatingsProvider.future);
    expect(c.read(avgRatingProvider)['d1'], 3.5);
  });

  // ------------------------------------------------------------------ prep header / shop (real week)
  group('real week', () {
    final w = World();
    final friday = DateTime(2026, 12, 18);
    setUpAll(() => w.init(clock: DateTime(2026, 12, 17, 18)));
    tearDownAll(() => w.close());

    testWidgets('R5-U7: the Prep header says the hands-on minutes are for both of you', (t) async {
      await t.runAsync(() async {
        await w.reset();
        await w.autoWeek(friday, 3);
        await PrepRepository(w.db).buildAndSave(weekStart: friday, kind: 'friday', reminders: false, now: DateTime(2026, 12, 18, 9));
      });
      await pumpScreen(t, w.db, PrepScreen(weekFriday: friday), at: DateTime(2026, 12, 18, 17, 30), size: const Size(420, 2400));
      await settleAll(t, n: 10);
      expect(find.textContaining('hands-on for both of you'), findsOneWidget);
      expect(find.textContaining('(window'), findsOneWidget);
      await unmountAll(t);
    });

    testWidgets('R5-U8: rows under "Added after shopping" get their own heading, and a plan edit refreshes the list on its own', (t) async {
      final clock = DateTime(2026, 12, 16, 10);
      final week = planningWeekStart(clock);
      await t.runAsync(() async {
        await w.reset();
        await w.db.delete(w.db.shoppingItems).go();
        await w.autoWeek(week, 5);
        await ShopRepository(w.db).regenerate(week);
        // the shopping has started (everything ticked), then the plan gets a red-meat dinner it did not have
        await (w.db.update(w.db.shoppingItems)).write(const ShoppingItemsCompanion(checked: Value(true)));
        await w.db.into(w.db.shoppingItems).insert(ShoppingItemsCompanion.insert(
            id: 'late1', weekStart: week, name: 'Late sirloin', shop: 'butcher', note: const Value(addedAfterShoppingNote), checked: const Value(true), qty: const Value(750), unit: const Value('g')));
        final dins = await (w.db.select(w.db.planEntries)..where((e) => e.slot.equals('dinner') & e.deleted.equals(false))).get()
          ..sort((a, b) => a.day.compareTo(b.day));
        final used = {for (final d in dins) d.dishId};
        final red = w.dishes.values.firstWhere((d) => d.mealType == 'dinner' && d.status == 'active' && !used.contains(d.id) && (d.proteinType == 'lamb' || d.proteinType == 'beef'));
        await (w.db.update(w.db.planEntries)..where((e) => e.id.equals(dins[3].id))).write(PlanEntriesCompanion(dishId: Value(red.id), updatedAt: Value(DateTime.now())));
      });
      final before = (await t.runAsync(() => w.db.select(w.db.shoppingItems).get()))!;
      await pumpScreen(t, w.db, const ShopScreen(), at: clock, size: const Size(1300, 1400));
      await settleAll(t, n: 10);
      expect(find.byKey(const Key('shop-added-after')), findsWidgets);
      final rows = (await t.runAsync(() => w.db.select(w.db.shoppingItems).get()))!.where((i) => !i.deleted && i.shop != 'grocery').toList();
      final shopsWithBoth = {
        for (final shop in {for (final i in rows) i.shop})
          if (rows.any((i) => i.shop == shop && i.note == addedAfterShoppingNote) && rows.any((i) => i.shop == shop && i.note != addedAfterShoppingNote)) shop
      };
      expect(shopsWithBoth, isNotEmpty, reason: 'the fixture has a shop with late and ordinary rows: ${[for (final i in rows) '${i.shop}:${i.name}:${i.note}']}');
      expect(find.byKey(const Key('shop-rest-heading')), findsNWidgets(shopsWithBoth.length));
      // a plan edit while the screen is open: no tap on Regenerate
      await t.runAsync(() async {
        final dins = await (w.db.select(w.db.planEntries)..where((e) => e.slot.equals('dinner') & e.deleted.equals(false))).get()
          ..sort((a, b) => a.day.compareTo(b.day));
        final used = {for (final d in dins) d.dishId};
        final other = w.dishes.values.firstWhere((d) => d.mealType == 'dinner' && d.status == 'active' && !used.contains(d.id) && d.proteinType == 'fish');
        await (w.db.update(w.db.planEntries)..where((e) => e.id.equals(dins[2].id))).write(PlanEntriesCompanion(dishId: Value(other.id), updatedAt: Value(DateTime.now())));
      });
      await settleAll(t, n: 14);
      final after = (await t.runAsync(() => w.db.select(w.db.shoppingItems).get()))!;
      final sig = (List<ShoppingItem> l) => ([for (final i in l) '${i.name}|${i.qty}|${i.deleted}']..sort()).join(';');
      expect(sig(after), isNot(sig(before)), reason: 'the list followed the plan edit without Regenerate');
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------ cook Done page
  testWidgets('R5-U11: the Cook Done page has no Next button; the steps before it do', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'd1', name: 'Two steps', mealType: 'dinner', stepsJson: Value(encodeList([const CookStep(text: 'Chop'), const CookStep(text: 'Cook')]))));
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('home'))),
      GoRoute(path: '/cook/:id', builder: (_, s) => CookModeScreen(dishId: s.pathParameters['id']!)),
    ]);
    t.view.physicalSize = const Size(400, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(overrides: [dbProvider.overrideWithValue(db)], child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router)));
    router.push('/cook/d1');
    await settleAll(t);
    expect(find.byKey(const Key('cook-next')), findsOneWidget);
    await t.tap(find.byKey(const Key('cook-next')));
    await settleAll(t);
    expect(find.text('Finish'), findsOneWidget);
    await t.tap(find.byKey(const Key('cook-next')));
    await settleAll(t);
    expect(find.byKey(const Key('cook-next')), findsNothing, reason: 'Done page');
    expect(find.text('Next'), findsNothing);
    await unmountAll(t);
  });
}
