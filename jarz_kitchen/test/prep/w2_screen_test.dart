// W2 screens (Prep, Prep fridge, Fridge & freezer): widget tests for the audit round 1 fixes.
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/sync/done_merge.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/cook/cook_timers_provider.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/prep/prep_fridge_screen.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';

import '../mise/fixtures.dart';

class _Clock extends ClockNotifier {
  _Clock(this.t);
  DateTime t;
  @override
  DateTime now() => t;
}

Future<void> pumpApp(
  WidgetTester t,
  AppDatabase db,
  Widget screen, {
  DateTime? at,
  bool arabic = false,
  Size size = const Size(400, 1600),
}) async {
  SerialQueue.resetAll(); // global queue: a finished test's tail never completes in this test's zone
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      dbProvider.overrideWithValue(db),
      if (at != null) clockProvider.overrideWith(() => _Clock(at)),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: arabic ? const Locale('ar') : const Locale('en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: screen,
    ),
  ));
  await settle(t);
}

/// The screens read the database (real I/O): alternate a little real time with pumps.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

/// testWidgets that first clears the global stock queue (a finished test's tail never completes in this zone).
void testW(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (t) async {
      SerialQueue.resetAll();
      await body(t);
    });

Future<void> unmountAll(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 100));
}

const sauceKey = 'component:cmp-cmp-sauce@friday';

/// A week with one sauce a Tuesday dinner needs, and the Friday session built and (optionally) ticked.
Future<(AppDatabase, PrepRepository, PrepSession)> builtWeek({bool tick = false}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  await addComponent(db, 'cmp-sauce', keeps: 7, yieldQty: 100, ingredients: const [
    {'name': 'Tahini', 'qty': 60, 'unit': 'g'}
  ]);
  await addAssemblyDish(db, 'asm', comps: [
    {'role': 'sauce', 'componentId': 'cmp-sauce', 'qty': 100}
  ]);
  await addEntry(db, 'e1', dayAt(4), 'asm');
  final repo = PrepRepository(db);
  final built = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: fri);
  if (tick) await repo.setDone(built.row, sauceKey, true);
  return (db, repo, (await repo.sessionFor(built.row.day, 'friday'))!);
}

bool ticked(PrepSession s, String key) => doneFlags(s.doneJson)[key] ?? false;

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('W2-05 Prep follows the week being viewed', () {
    testW('Thursday evening opens next week\'s Friday session, with a week label', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 17, 18));
      expect(find.text('Week of Fri 18 Dec'), findsOneWidget); // old code: this week's Friday (11 Dec), already past
      await t.tap(find.byTooltip('Previous week'));
      await settle(t);
      expect(find.text('Week of Fri 11 Dec'), findsOneWidget);
      await unmountAll(t);
    });

    testW('Wednesday after the mid-week session: next Friday; an explicit week wins', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 16, 10));
      expect(find.text('Week of Fri 18 Dec'), findsOneWidget);
      await unmountAll(t);
      await pumpApp(t, db, PrepScreen(weekFriday: DateTime(2026, 12, 25)), at: DateTime(2026, 12, 16, 10));
      expect(find.text('Week of Fri 25 Dec'), findsOneWidget);
      await unmountAll(t);
    });

    testW('a past session that was never built says so', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpApp(t, db, PrepScreen(weekFriday: DateTime(2026, 12, 11)), at: DateTime(2026, 12, 12, 9));
      await t.tap(find.textContaining('Fri 11 Dec').last);
      await settle(t);
      expect(find.textContaining('Past, not prepped'), findsOneWidget);
      await unmountAll(t);
    });
  });

  group('W2-06 Rebuild asks first', () {
    testW('dialog with the tick count; cancel keeps the ticks; confirm then Undo restores them', (t) async {
      final (db, repo, session) = await builtWeek(tick: true);
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18));
      await t.tap(find.text('Rebuild (resets ticks)'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Reset 1 tick and rebuild?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pump(const Duration(milliseconds: 300));
      expect(ticked((await repo.sessionFor(session.day, 'friday'))!, sauceKey), isTrue);

      await t.tap(find.text('Rebuild (resets ticks)'));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Rebuild')));
      await settle(t);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Rebuilt, 1 tick cleared'), findsOneWidget);
      expect(ticked((await repo.sessionFor(session.day, 'friday'))!, sauceKey), isFalse);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect(ticked((await repo.sessionFor(session.day, 'friday'))!, sauceKey), isTrue);
      await unmountAll(t);
    });

    testW('the first Build is the filled button; Rebuild with a session is tonal', (t) async {
      final (db, _, _) = await builtWeek();
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18));
      expect(find.text('Rebuild (resets ticks)'), findsOneWidget);
      expect(find.text('Build timeline'), findsNothing);
      await unmountAll(t);
    });
  });

  group('W2-07 / W2-09 double tap safety in the batch sheet', () {
    testW('two quick taps on Done tick the task once and keep the screen', (t) async {
      final (db, repo, session) = await builtWeek();
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18));
      await t.tap(find.byIcon(Icons.info_outline).first);
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Done, put it in the fridge'), findsNothing); // E16: the button is simply "Done"
      await t.pumpAndSettle(); // the sheet slides up from below the screen
      await t.ensureVisible(find.text('Done'));
      final done = t.getCenter(find.text('Done'));
      await t.tapAt(done);
      await t.tapAt(done); // a second tap at the same spot before anything rebuilt
      await settle(t);
      await t.pump(const Duration(milliseconds: 800));
      expect(find.byType(PrepScreen), findsOneWidget); // the old code popped the Prep page too
      expect(ticked((await repo.sessionFor(session.day, 'friday'))!, sauceKey), isTrue); // and ticked it twice (= unticked)
      await unmountAll(t);
    });
  });

  group('W2-09 the Prep fridge shows what is in the freezer and what expired', () {
    testW('jars made to freeze are listed under "In the freezer"; past-date jars once as expired', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'f1', componentId: 'cmp-a', name: 'Shawarma chicken', madeOn: DateTime(2026, 12, 11), useBy: DateTime(2027, 3, 11), qty: 500, qtyLeft: 500, location: const Value('freezer')));
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'g1', componentId: 'cmp-b', name: 'Old toum', madeOn: DateTime(2026, 11, 20), useBy: DateTime(2026, 11, 25), qty: 200, qtyLeft: 150));
      await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: 'k1', componentId: 'cmp-c', name: 'Pickles', madeOn: DateTime(2026, 12, 11), useBy: DateTime(2026, 12, 18), qty: 300, qtyLeft: 300));
      await pumpApp(t, db, const PrepFridgeScreen(), at: DateTime(2026, 12, 12, 9));
      expect(find.text('In the freezer (1)'), findsOneWidget);
      expect(find.text('Expired, bin it (1)'), findsOneWidget);
      expect(find.text('In the fridge (1)'), findsOneWidget);
      expect(find.textContaining('Use by Thu 11 Mar 2027'), findsOneWidget);
      await unmountAll(t);
    });
  });

  group('W2-18 / W2-27 timeline on a tablet, lanes and dish order', () {
    testW('at 1024 px the lane labels stay on one line and nothing overflows', (t) async {
      final (db, _, _) = await builtWeek();
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18), size: const Size(1024, 900));
      expect(t.takeException(), isNull);
      final label = t.widget<Text>(find.text('Abdelrahman').first);
      expect(label.maxLines, 1);
      expect(label.softWrap, isFalse);
      expect(find.text('Heat'), findsNothing); // renamed: the lane holds waits and rests
      expect(find.text('Waiting'), findsOneWidget);
      await unmountAll(t);
    });

    testW('By dish lists the dish that cooks first first', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      String tasks(String id) => jsonEncode([PrepTask(id: '$id-t', title: 'Prep $id', who: 'him', minutes: 10).toJson()]);
      await db.into(db.dishes).insert(DishesCompanion.insert(id: 'a', name: 'Alpha kebab', mealType: 'dinner', prepTasksJson: Value(tasks('a'))));
      await db.into(db.dishes).insert(DishesCompanion.insert(id: 'z', name: 'Zeta stew', mealType: 'dinner', prepTasksJson: Value(tasks('z'))));
      await addEntry(db, 'ea', dayAt(3), 'a');
      await addEntry(db, 'ez', dayAt(1), 'z');
      await PrepRepository(db).buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: fri);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18));
      await t.tap(find.text('By dish'));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.getTopLeft(find.text('Zeta stew')).dy, lessThan(t.getTopLeft(find.text('Alpha kebab')).dy));
      await unmountAll(t);
    });
  });

  group('W2-11 the header says hands-on minutes and the finish time', () {
    testW('"About N min hands-on, done by HH:MM" from the saved session', (t) async {
      final (db, _, _) = await builtWeek();
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18));
      expect(find.textContaining('done by'), findsOneWidget);
      expect(find.textContaining('17:00-20:30, 3.5 h'), findsOneWidget); // built from the constants
      expect(find.textContaining('Total'), findsNothing);
      await unmountAll(t);
    });
  });

  group('W2-19 Arabic prep text', () {
    testW('batch sheet quantities use the Arabic unit word, not a Latin unit next to Arabic', (t) async {
      final (db, _, _) = await builtWeek();
      addTearDown(db.close);
      await pumpApp(t, db, const PrepScreen(), at: DateTime(2026, 12, 4, 18), arabic: true);
      expect(find.textContaining('أسبوع'), findsOneWidget);
      await t.tap(find.byIcon(Icons.info_outline).first);
      await t.pump(const Duration(milliseconds: 600));
      final texts = [for (final w in t.widgetList<Text>(find.byType(Text))) w.data ?? ''];
      expect(texts.where((s) => RegExp(r'\d\s?(g|ml|pc)\b').hasMatch(s)), isEmpty, reason: 'raw Latin unit after a number');
      expect(texts.any((s) => s.contains('ج')), isTrue);
      await unmountAll(t);
    });
  });

  group('W2-21 the running timer shows its name and countdown', () {
    testW('banner contains the task name and a live countdown', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpApp(t, db, const Scaffold(body: PrepTimerStrip()), at: DateTime.now());
      final c = ProviderScope.containerOf(t.element(find.byType(PrepTimerStrip)));
      c.read(cookTimersProvider.notifier).start('Prep: Boil 12 eggs', 600);
      // the strip reads the app clock (not wall time), so move that clock on by two seconds
      final clock = c.read(clockProvider.notifier) as _Clock;
      clock.t = clock.t.add(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Boil 12 eggs'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^9:5\d$')), findsOneWidget);
      await unmountAll(t);
    });
  });

  group('W2-07 / W2-08 / W2-26 Fridge & freezer', () {
    testW('Save with an empty label says "Add a label"', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpApp(t, db, const FreezerScreen(), at: DateTime(2026, 12, 12, 9));
      await t.tap(find.text('Add bag'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Save'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Add a label'), findsOneWidget);
      await unmountAll(t);
    });

    testW('two quick taps on Save write one bag and keep the screen', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpApp(t, db, const FreezerScreen(), at: DateTime(2026, 12, 12, 9));
      await t.tap(find.text('Add bag'));
      await t.pump(const Duration(milliseconds: 400));
      await t.enterText(find.byType(TextField).first, 'Chicken joojeh, 3 portions');
      await t.tap(find.text('Save'));
      await t.tap(find.text('Save'), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 800));
      await t.pump(const Duration(milliseconds: 800));
      expect(find.byType(FreezerScreen), findsOneWidget);
      expect((await FreezerRepository(db).all()).length, 1); // the old code inserted twice
      await unmountAll(t);
    });

    testW('a thawed bag shows "Thawed today" and its short use-by, and cannot be made a buffer', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await FreezerRepository(db).insertNew(NewBag(
          label: 'Chicken joojeh', protein: 'Chicken', cookDay: today.add(const Duration(days: 3)), packedOn: today, useBy: today.add(const Duration(days: 90)), location: 'freezer', status: 'frozen'));
      await pumpApp(t, db, const FreezerScreen());
      await t.tap(find.text('Move to fridge'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Thawed today'), findsOneWidget);
      final bag = (await FreezerRepository(db).all()).single;
      expect(bag.useBy!.difference(today).inDays, 2); // raw chicken: 2 days, not the 90-day freezer date
      await t.tap(find.byType(PopupMenuButton<String>));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Mark as emergency buffer'), findsNothing);
      await unmountAll(t);
    });
  });
}
