// Round 4: what round 3 left open (R3-U3 rest, R3-U4, R3-U6, R3-U9). A failing test is a real defect.
// Run: bash tool/check.sh test test/round4/r4_flow_test.dart
@Timeout(Duration(minutes: 12))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/l10n/person_names.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart' show PullNeed;
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_reminders.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';
import 'package:jarz_kitchen/features/settings/settings_screen.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shop_screen.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';
import 'package:jarz_kitchen/features/today/service_on_today.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';
import 'package:jarz_kitchen/features/track/track_widgets.dart';

import '../scenarios/harness.dart';
import '../w3/w3_helpers.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);

Future<void> tickAll(PrepRepository repo, BuiltSession s) async {
  for (final t in s.result.tasks) {
    await repo.setDone(s.row, t.key, true);
  }
}

/// The screens read the database (real I/O): alternate a little real time with pumps.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await w.init();
  });
  tearDownAll(() => w.close());
  quietDrift();

  // ------------------------------------------------------------------------------ R3-U4
  group('R3-U4 Tuesday after a plan edit', () {
    for (final seed in [3, 5, 7]) {
      test('seed $seed: confirm, tick all of Friday, swap a dinner and add one: Tuesday stays inside its cap and the banner matches the list', () async {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final repo = PrepRepository(w.db);
        final built = await w.buildAll(fri);
        await tickAll(repo, built['friday']!);
        final pr = PlanRepository(w.db);
        await pr.setSlot(day(5), 'dinner', 'dish-lib-main-093'); // Argentinian churrasco + chimichurri
        await w.entry(day(6), 'dinner', 'dish-a4');
        final now = day(3);
        final live = await repo.liveSession(fri, 'midweek', now: now);
        final cap = midweekCapFor(live.planned, day(4));
        // R7-U1: the components a dinner pulls are pinned (never dropped); only the work that could have gone is held to the cap
        final dinnerComps = {for (final p in live.planned) if (p.isDinner) ...p.componentIds};
        final pinnedMin = [for (final id in dinnerComps) sessionRowMinutes(live.list.forSession('midweek'), id)].fold<int>(0, (a, b) => a + b);
        final hands = summarizeSession(live.result.tasks).handsMin - pinnedMin;
        expect(hands, lessThanOrEqualTo(cap), reason: 'seed $seed: Tuesday is $hands min hands-on, cap $cap (top-ups and catch-up bypassed the fitter)');
        // overflow is named with its minutes and is not in the list
        final titles = live.result.tasks.map((t) => t.title).join(' | ');
        for (final m in live.tooMuch) {
          expect(m.minutes, greaterThan(0));
          expect(titles.contains(m.name), isFalse, reason: '"${m.name}" is in "too much" and in the list');
        }
        // the saved session and its banner come from the final list
        final saved = await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: now);
        final snap = MiseSnapshot.decode((await (w.db.select(w.db.settings)..where((t) => t.key.equals(miseSettingKey(saved.row.id)))).getSingleOrNull())?.value);
        final inList = snap.batches.map((b) => b.name).toSet();
        for (final m in snap.moved) {
          if (m.from == 'midweek' && m.to != 'midweek') expect(inList.contains(m.name), isFalse, reason: '"${m.name}" is said to move to ${m.to} but is still on Tuesday');
          if (m.to == 'midweek') expect(inList.contains(m.name), isTrue, reason: '"${m.name}" is said to move to Tuesday but is not in its list');
        }
        expect(snap.tooMuch.map((m) => m.name), live.tooMuch.map((m) => m.name));
        final savedHands = summarizeSession(saved.result.tasks).handsMin - pinnedMin;
        expect(savedHands, lessThanOrEqualTo(cap), reason: 'saved Tuesday $savedHands min, cap $cap');
      });
    }

    test('overflow goes to the earliest later real session that can keep it; only what fits nowhere is named as too much', () {
      PlannedBatch batch(String id, int min) => PlannedBatch(
          key: '$id@saturday',
          componentId: id,
          name: 'Sauce $id',
          session: 'saturday',
          needQty: 200,
          qty: 200,
          unit: 'g',
          scale: 1,
          activeMin: min,
          useBy: day(7),
          firstNeedDay: 5,
          lastNeedDay: 6);
      final list = PrepList([batch('a', 30), batch('b', 30), batch('c', 30)], const []);
      // Saturday carries (Friday is past), mid-week is Tuesday: two 30 min jobs overrun the 60 min window
      final fit = fitCarry(kind: 'saturday', weekStart: fri, midweekIndex: 4, planned: const [], list: list, extra: const [], components: const {}, today: day(1));
      expect(fit.moved, isNotEmpty, reason: 'nothing moved to mid-week');
      expect(fit.moved.every((m) => m.from == 'saturday' && m.to == 'midweek'), isTrue);
      expect(fit.tooMuch, isEmpty);
      expect(fit.list.forSession('saturday').length + fit.list.forSession('midweek').length, 3);
      // with mid-week past as well (nothing later), the overflow is named with minutes and leaves the list
      final late = fitCarry(kind: 'midweek', weekStart: fri, midweekIndex: 4, planned: const [], list: PrepList([for (final b in list.batches) b.copyWith(session: 'midweek')], const []), extra: const [], components: const {}, today: day(4));
      expect(late.tooMuch, isNotEmpty);
      expect(late.tooMuch.every((m) => m.minutes > 0), isTrue);
      expect(late.list.forSession('midweek').length + late.tooMuch.length, 3);
    });
  });

  // ------------------------------------------------------------------------------ R3-U3 rest
  group('R3-U3 added after shopping', () {
    ShoppingItem row(String id, String name, double qty, {bool checked = false, String? note, String unit = 'g'}) => ShoppingItem(
        id: id, updatedAt: DateTime(2026, 12, 17), deleted: false, weekStart: fri, name: name, qty: qty, unit: unit, shop: 'butcher', checked: checked, manual: false, note: note);
    Need need(String name, double qty) => Need(key: itemKey(null, name, 'g'), name: name, qty: qty, unit: 'g', shop: 'butcher');

    test('planMerge: nothing ticked yet, a new ingredient is an ordinary row', () {
      final p = planMerge([row('a', 'Chicken thigh', 750)], [need('Chicken thigh', 750), need('Beef sirloin', 750)]);
      expect(p.toInsert.single.name, 'Beef sirloin');
      expect(p.toInsert.single.after, isFalse);
    });

    test('planMerge: shopping started, a new ingredient is marked "added after shopping"; a bought row keeps what was bought and only the difference is added', () {
      final p = planMerge(
        [row('a', 'Chicken thigh', 750, checked: true), row('b', 'Lamb', 1500, checked: true)],
        [need('Chicken thigh', 750), need('Lamb', 2250), need('Beef sirloin', 750)],
      );
      final byName = {for (final n in p.toInsert) n.name: n};
      expect(byName['Beef sirloin']!.after, isTrue);
      expect(byName['Lamb']!.after, isTrue);
      expect(byName['Lamb']!.qty, 750, reason: '2250 needed, 1500 bought: buy 750 more, not 2250');
      expect(p.toUpdate.containsKey('b'), isFalse, reason: 'the bought row is left as it is');
      expect(p.toDelete, isEmpty);
      // a second run does not add the difference twice
      final again = planMerge(
        [row('a', 'Chicken thigh', 750, checked: true), row('b', 'Lamb', 1500, checked: true), row('c', 'Lamb', 750, note: addedAfterShoppingNote)],
        [need('Chicken thigh', 750), need('Lamb', 2250)],
      );
      expect(again.toInsert, isEmpty);
      expect(again.toUpdate.containsKey('c'), isFalse, reason: 'R7-B3: the marked row already holds 750, so it is not rewritten');
    });

    test('regenerate: a churrasco swapped in after the shopping puts its beef in the butcher list, marked, and nothing is listed twice', () async {
      await w.reset();
      await w.db.delete(w.db.shoppingItems).go();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final shop = ShopRepository(w.db);
      await shop.regenerate(fri);
      for (final i in await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get()) {
        await shop.setChecked(i.id, true); // everything is bought
      }
      await PlanRepository(w.db).setSlot(day(5), 'dinner', 'dish-lib-main-093');
      await shop.regenerate(fri);
      final rows = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get();
      final late = rows.where(isAddedAfterShopping).toList();
      expect(late, isNotEmpty, reason: 'no row marked "added after shopping"');
      expect(late.every((r) => !r.checked), isTrue);
      final beef = late.where((r) => r.name.toLowerCase().contains('beef') || r.name.toLowerCase().contains('sirloin')).toList();
      expect(beef, isNotEmpty, reason: 'the churrasco protein is not on the list: ${late.map((r) => r.name).join(', ')}');
      expect(beef.first.shop, 'butcher');
      // no unchecked row repeats an ingredient that has a marked row, and no key has two marked rows
      final keys = [for (final r in late) itemKey(r.ingredientId, r.name, r.unit)];
      expect(keys.toSet().length, keys.length);
      final unchecked = [for (final r in rows) if (!r.checked && !isAddedAfterShopping(r)) itemKey(r.ingredientId, r.name, r.unit)];
      expect(unchecked.toSet().length, unchecked.length);
      // a second Update changes nothing
      final before = rows.length;
      await shop.regenerate(fri);
      expect((await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get()).length, before);
    });

    testWidgets('the Shop screen shows the "Added after shopping" group on top of its shop', (t) async {
      final db = w.db;
      await db.delete(db.shoppingItems).go();
      await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(
          id: 'x1', weekStart: fri, name: 'Beef sirloin', shop: 'butcher', qty: const Value(750), unit: const Value('g'), note: const Value(addedAfterShoppingNote)));
      await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(id: 'x2', weekStart: fri, name: 'Lamb', shop: 'butcher', qty: const Value(1500), unit: const Value('g'), checked: const Value(true)));
      await pumpScreen(t, db, const ShopScreen(), at: DateTime(2026, 12, 18, 16));
      await settle(t);
      await t.tap(find.textContaining('Butcher').first);
      await settle(t);
      expect(find.text('ADDED AFTER SHOPPING'), findsOneWidget);
      expect(find.text('Beef sirloin'), findsOneWidget);
      expect(find.text(addedAfterShoppingNote), findsNothing, reason: 'the marker is not shown as a note');
      await unmountAll(t);
      await db.delete(db.shoppingItems).go();
    });
  });

  testWidgets('R3-U3: the Today dinner card says "Not prepped: buy fresh, 750 g Beef sirloin ..." for a dish swapped in after the prep', (t) async {
    await w.reset();
    final db = w.db;
    final thu = DateTime(2026, 12, 24);
    await db.delete(db.freezerBags).go();
    // the week was prepped: a bag for another dinner cooks on Wednesday; the churrasco has none
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'bag-other', label: 'Chicken · Peri-peri', packedOn: DateTime(2026, 12, 18), dishId: const Value('dish-b1'), cookDay: Value(DateTime(2026, 12, 23)), protein: const Value('Chicken')));
    await w.entry(thu, 'dinner', 'dish-lib-main-093');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 24, 15));
    await settle(t);
    final note = find.byKey(const Key('not-prepped-note'));
    expect(note, findsOneWidget);
    expect(tester(t, note), startsWith('Not prepped: buy fresh, 750 g'));
    expect(tester(t, note), contains('Beef sirloin'));
    await unmountAll(t);
    await db.delete(db.freezerBags).go();
  });

  // ------------------------------------------------------------------------------ R3-U6
  group('R3-U6 Ta\'meya soak', () {
    test('seed: the dried fava soaks before the session, so the batch has no rest row and nothing says "ready Sat"', () async {
      final c = w.comps['cmp-taameya-mix']!;
      expect(c.prep.soakBefore, isTrue);
      expect(c.prep.passiveMin, 480);
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-a1');
      await w.entry(day(2), 'breakfast', 'dish-bf-taameya');
      final repo = PrepRepository(w.db);
      final list = await repo.computePrepList(fri);
      final tm = list.batches.where((b) => b.componentId == 'cmp-taameya-mix').toList();
      expect(tm, isNotEmpty, reason: 'the Ta\'meya batch is not in the week\'s list');
      expect(tm.every((b) => b.passiveMin == 0 && b.soakMin == 480), isTrue);
      final built = await w.buildAll(fri);
      final tasks = [for (final k in sessionKinds) ...built[k]!.result.tasks];
      expect(tasks.where((t) => t.key.contains('taameya') && t.key.endsWith('~rest')), isEmpty, reason: 'a rest row for the ta\'meya is still scheduled');
      expect(tasks.where((t) => t.title.startsWith('Rest / set') && t.title.contains('Ta\'meya')), isEmpty);
      // the saved Friday session carries the night-before soak
      final snap = MiseSnapshot.decode((await (w.db.select(w.db.settings)..where((t) => t.key.equals(miseSettingKey(built['friday']!.row.id)))).getSingleOrNull())?.value);
      final soak = snap.nightBefore.where((n) => n.name.contains('fava')).toList();
      expect(soak, hasLength(1), reason: 'no soak line on Friday: ${snap.nightBefore.map((n) => n.name)}');
      expect(soak.single.name, matches(RegExp(r'^Thursday night: soak \d+ g dried fava beans \(about 8 h\)$')));
      expect(soak.single.minutes, 5);
      expect(soak.single.nameAr, startsWith('ليلة الخميس: انقع'));
      expect(RegExp(r'[A-Za-z]{3,}').hasMatch(soak.single.nameAr!), isFalse, reason: soak.single.nameAr);
    });

    test('Thursday night has the soak note, other nights have none', () async {
      final repo = PrepRepository(w.db);
      expect((await repo.soakNotesForNight(day(-1))).map((n) => n.name).join(), contains('Thursday night: soak'));
      expect(await repo.soakNotesForNight(day(-2)), isEmpty);
      expect(await repo.soakNotesForNight(day(0)), isEmpty);
    });

    test('the 21:00 reminder is planned like the thaw reminder, not for a night that is over', () {
      final night = DateTime(2026, 12, 17);
      final r = planSoakReminders({night: ['Thursday night: soak 400 g dried fava beans (about 8 h)']}, DateTime(2026, 12, 15, 9));
      expect(r, hasLength(1));
      expect(r.single.at, DateTime(2026, 12, 17, 21));
      expect(r.single.id, soakFirstId);
      expect(r.single.body, contains('soak 400 g'));
      expect(planSoakReminders({night: ['x']}, DateTime(2026, 12, 17, 22)), isEmpty);
      expect(planSoakReminders({night: <String>[]}, DateTime(2026, 12, 15)), isEmpty);
    });

    testWidgets('Today on Thursday evening shows "Thursday night: soak ..." and not in the morning', (t) async {
      final db = w.db;
      await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 17, 19));
      await settle(t);
      expect(find.byKey(const Key('soak-tonight')), findsOneWidget);
      expect(tester(t, find.byKey(const Key('soak-tonight'))), contains('Thursday night: soak'));
      await unmountAll(t);
      await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 17, 9));
      await settle(t);
      expect(find.byKey(const Key('soak-tonight')), findsNothing);
      await unmountAll(t);
    });

    testWidgets('the Prep screen lists the soak under the Friday header', (t) async {
      await w.reset();
      await w.entry(day(1), 'dinner', 'dish-a1');
      await w.entry(day(2), 'breakfast', 'dish-bf-taameya');
      await w.buildAll(fri);
      await pumpScreen(t, w.db, PrepScreen(weekFriday: fri), at: DateTime(2026, 12, 17, 12));
      await settle(t);
      expect(find.byKey(const Key('prep-night-before')), findsWidgets);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------------------ R3-U9
  group('R3-U9 smaller points', () {
    testWidgets('(a) renamed Reema shows as typed in Settings and Prep, in English and Arabic', (t) async {
      await w.reset();
      final db = w.db;
      await (db.update(db.people)..where((p) => p.id.equals('her'))).write(const PeopleCompanion(name: Value('Reema')));
      await w.entry(day(1), 'dinner', 'dish-a1');
      await w.buildAll(fri);
      for (final ar in [false, true]) {
        const name = 'Reema'; // the typed name is shown as typed, in Arabic too
        await pumpScreen(t, db, const SettingsScreen(), at: DateTime(2026, 12, 18, 9), arabic: ar, wrap: (c) => PersonNamesScope(child: c));
        await settle(t);
        expect(find.text(name), findsWidgets, reason: 'Settings, ${ar ? 'ar' : 'en'}');
        expect(find.text('ريم'), findsNothing);
        expect(find.text('Reem'), findsNothing);
        await unmountAll(t);
        await pumpScreen(t, db, PrepScreen(weekFriday: fri), at: DateTime(2026, 12, 18, 12), arabic: ar, wrap: (c) => PersonNamesScope(child: c));
        await settle(t);
        expect(find.textContaining(name), findsWidgets, reason: 'Prep, ${ar ? 'ar' : 'en'}');
        expect(find.byWidgetPredicate((w) => w is Text && RegExp(r'\bReem\b').hasMatch(w.data ?? '')), findsNothing);
        expect(find.byWidgetPredicate((w) => w is Text && RegExp(r'ريم(?![\u0600-\u06FF])').hasMatch(w.data ?? '')), findsNothing);
        await unmountAll(t);
      }
    });

    test('(b) joojeh (dish-b3): the marinade jar is not in the Tuesday pull list, the other jars are', () async {
      await w.reset();
      await w.entry(day(4), 'dinner', 'dish-b3');
      final cd = (await CookRepository(w.db).load('dish-b3', day: day(4)))!;
      final pull = cd.card.pull;
      final iM = pull.indexWhere((p) => p.componentId == 'cmp-joojeh-marinade');
      final iY = pull.indexWhere((p) => p.componentId == 'cmp-mast-o-khiar');
      expect(iM, greaterThanOrEqualTo(0));
      expect(cd.needOf(iM), PullNeed.inBag);
      expect(cd.needOf(iY), isNot(PullNeed.inBag));
    });

    testWidgets('(b) Today: the joojeh service section leaves out the marinade jar', (t) async {
      await w.reset();
      await w.entry(day(4), 'dinner', 'dish-b3');
      final dish = w.dishes['dish-b3']!;
      await pumpScreen(t, w.db, Scaffold(body: SingleChildScrollView(child: DinnerServiceSection(dish: dish, day: day(4)))), at: DateTime(2026, 12, 22, 15));
      await settle(t);
      expect(find.textContaining('Cucumber yogurt'), findsWidgets);
      expect(find.textContaining('saffron-yogurt marinade'), findsNothing);
      await unmountAll(t);
    });

    test('(c) baba ghanoug: the batch task and the recipe step say the same minutes', () {
      final c = w.comps['cmp-baba-ghanoug']!;
      final stepMin = int.parse(RegExp(r'(\d+) min').firstMatch(c.steps.first.text)!.group(1)!);
      expect(c.prep.activeMin + c.prep.passiveMin, stepMin, reason: 'prep ${c.prep.activeMin}+${c.prep.passiveMin} vs "${c.steps.first.text}"');
    });

    testWidgets('(d) the weigh-in keypad sheet opens on the root navigator, above the whole shell', (t) async {
      final root = _Obs(), inner = _Obs();
      await t.pumpWidget(MaterialApp(
        navigatorObservers: [root],
        home: Scaffold(
          body: Navigator(
            observers: [inner],
            onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (c) => Center(child: TextButton(onPressed: () => showKeypadSheet(c, title: 'Weigh-in', fields: const [KeypadField(label: 'kg', unit: 'kg', initial: 100)]), child: const Text('open')))),
          ),
          bottomNavigationBar: NavigationBar(destinations: const [NavigationDestination(icon: Icon(Icons.home), label: 'Home'), NavigationDestination(icon: Icon(Icons.person), label: 'Me')]),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pump(const Duration(milliseconds: 50));
      expect(root.pushed.whereType<ModalBottomSheetRoute<dynamic>>(), hasLength(1), reason: 'the sheet is not on the root navigator');
      expect(inner.pushed.whereType<ModalBottomSheetRoute<dynamic>>(), isEmpty, reason: 'the sheet is on the tab navigator, under the bar while it opens');
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
    });
  });

  // ------------------------------------------------------------------------------ item 5
  testWidgets('"Freeze it today" on Fridge & freezer puts a raw seafood tub in the freezer, end to end', (t) async {
    final db = w.db;
    await db.delete(db.freezerBags).go();
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'raw-tub',
        label: 'Seafood · Alexandrian seafood soup',
        packedOn: DateTime(2026, 12, 18),
        protein: const Value('Seafood'),
        treatment: const Value('Alexandrian seafood soup'),
        location: const Value('fridge'),
        status: const Value('thawing'),
        useBy: Value(DateTime(2026, 12, 19)),
        emergencyBuffer: const Value(true))); // a spare: its dinner went
    await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 18, 21));
    await settle(t);
    final button = find.byKey(const Key('freeze-it-today'));
    expect(button, findsOneWidget);
    await t.ensureVisible(button);
    await t.tap(button);
    await settle(t);
    final bag = (await FreezerRepository(db).byId('raw-tub'))!;
    expect((bag.location, bag.status), ('freezer', 'frozen'));
    expect(bag.useBy, isNotNull);
    expect(find.byKey(const Key('freeze-it-today')), findsNothing, reason: 'the button stays after the tub is frozen');
    expect(find.text('Move to fridge'), findsOneWidget);
    await unmountAll(t);
    await db.delete(db.freezerBags).go();
  });
}

String tester(WidgetTester t, Finder f) => (t.widget(f) as Text).data ?? '';

class _Obs extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed.add(route);
}
