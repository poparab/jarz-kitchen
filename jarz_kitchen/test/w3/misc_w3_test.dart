// W3: settings read-modify-write queues, timers, double-tap guards, Train month 4, weigh-in sheet.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/coach/sprint_repository.dart';
import 'package:jarz_kitchen/features/coach/sprint_screen.dart';
import 'package:jarz_kitchen/features/cook/cook_mode_screen.dart';
import 'package:jarz_kitchen/features/cook/cook_timers_provider.dart';
import 'package:jarz_kitchen/features/cook/dish_status.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/settings/settings_screen.dart' show exclusionLabel;
import 'package:jarz_kitchen/features/today/service_on_today.dart';
import 'package:jarz_kitchen/features/track/track_screen.dart';
import 'package:jarz_kitchen/features/train/train_models.dart';
import 'package:jarz_kitchen/features/train/train_repository.dart';
import 'package:jarz_kitchen/features/train/train_screen.dart';
import 'package:jarz_kitchen/features/train/train_settings.dart';

import 'w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  AppDatabase newDb() => AppDatabase.forTesting(NativeDatabase.memory());

  group('read-modify-write settings (W3-16)', () {
    test('two quick pull ticks on different lines both persist', () async {
      final db = newDb();
      final k = pullTicksKey(DateTime(2026, 12, 14), 'dish-x');
      final a = setPullTick(db, k, 0, true);
      final b = setPullTick(db, k, 2, true);
      await Future.wait([a, b]);
      expect(decodeTicks(await getSetting(db, k)), {0, 2});
      await setPullTick(db, k, 0, false);
      expect(decodeTicks(await getSetting(db, k)), {2});
      await db.close();
    });

    test('R2-C2 a pull tick is written to the shared mirror row (reaches the other phone)', () async {
      final db = newDb();
      final k = pullTicksKey(DateTime(2026, 12, 14), 'dish-x');
      expect(isSharedSettingKey(k), isTrue);
      await setPullTick(db, k, 1, true);
      final row = await (db.select(db.coachNotes)..where((n) => n.id.equals(sharedSettingRowId(k)))).getSingleOrNull();
      expect(row, isNotNull);
      expect(decodeTicks(row!.body), {1});
      await db.close();
    });

    test('two quick swaps both persist', () async {
      final db = newDb();
      final repo = TrainRepository(db);
      await Future.wait([
        repo.updateSwaps((m) => {...m, 'a': 'x'}),
        repo.updateSwaps((m) => {...m, 'b': 'y'}),
      ]);
      expect(decodeSwaps(await repo.getSetting(kSettingSwaps)), {'a': 'x', 'b': 'y'});
      await db.close();
    });

    test('two quick sprint adds both land', () async {
      final db = newDb();
      Sprint s(String id, int m) => Sprint(id: id, name: id, start: DateTime(2027, m, 1), end: DateTime(2027, m, 28));
      await Future.wait([addSprint(db, s('s02', 1)), addSprint(db, s('s03', 4))]);
      expect((await loadSprints(db)).map((x) => x.id), ['s01', 's02', 's03']);
      await db.close();
    });
  });

  group('timers (W3-21)', () {
    test('a second start of the same timer adds nothing; timers survive a reload', () async {
      final db = newDb();
      final c1 = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
      final n = c1.read(cookTimersProvider.notifier);
      expect(n.start('Chicken - step 3', 600), isTrue);
      expect(n.start('Chicken - step 3', 600), isTrue);
      expect(c1.read(cookTimersProvider).length, 1);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final end = c1.read(cookTimersProvider).single.endAt;
      c1.dispose();
      // a reload: new container, same database
      final c2 = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
      c2.read(cookTimersProvider);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final back = c2.read(cookTimersProvider);
      expect(back.length, 1);
      expect(back.single.label, 'Chicken - step 3');
      expect(back.single.endAt!.millisecondsSinceEpoch, end!.millisecondsSinceEpoch); // stored to the millisecond
      c2.read(cookTimersProvider.notifier).cancel(back.single.id);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      c2.dispose();
      await db.close();
    });

    testWidgets('the Start button becomes a running countdown with Stop; a double tap starts one timer', (t) async {
      final db = newDb();
      final c = await pumpScreen(t, db, const Scaffold(body: StartTimerButton(label: 'Sear', minutes: 8)));
      expect(find.text('Start timer: 8 min'), findsOneWidget);
      await t.tap(find.text('Start timer: 8 min'));
      await t.tap(find.byType(FilledButton), warnIfMissed: false);
      await t.pump();
      expect(c.read(cookTimersProvider).length, 1);
      expect(find.textContaining('Running 8:00'), findsOneWidget);
      await t.tap(find.byType(FilledButton));
      await t.pump();
      expect(c.read(cookTimersProvider), isEmpty);
      expect(find.text('Start timer: 8 min'), findsOneWidget);
      await unmountAll(t);
      await db.close();
    });
  });

  testWidgets('drop confirm: two taps on Cancel pop the dialog once, never the screen under it (W3-08)', (t) async {
    final db = newDb();
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(
              builder: (c2) => Scaffold(body: Column(children: [const Text('page'), TextButton(onPressed: () => confirmDropDialog(c2, 'Dish'), child: const Text('ask'))])),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('ask'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.tap(find.text('Cancel'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
    await db.close();
  });

  group('Start sprint (W3-18)', () {
    testWidgets('a double tap makes one sprint and leaves once', (t) async {
      SerialQueue.resetAll(); // global queues keep a finished test's tail
      final db = newDb();
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('home'))),
        GoRoute(path: '/coach/sprint-new', builder: (_, __) => const SprintFormScreen()),
      ]);
      t.view.physicalSize = const Size(400, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      ));
      router.push('/coach/sprint-new');
      await t.pumpAndSettle();
      final start = find.text('Start sprint');
      await t.tap(start);
      await t.tap(start, warnIfMissed: false);
      // the save is several real database round trips: alternate real time and pumps until it leaves
      for (var i = 0; i < 200 && find.text('home').evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.pumpAndSettle();
      expect((await t.runAsync(() => loadSprints(db)))!.length, 2);
      expect(find.text('home'), findsOneWidget);
      await unmountAll(t);
      await db.close();
    });
  });

  group('weigh-in sheet (W3-10, W3-25)', () {
    Future<AppDatabase> track(WidgetTester t, {double start = 148}) async {
      final db = newDb();
      await db.into(db.people).insert(PeopleCompanion.insert(id: 'him', name: 'Abdo', startKg: Value(start), goalKg: const Value(100), heightCm: const Value(182)));
      await pumpScreen(t, db, const TrackScreen(), size: const Size(400, 1400));
      await t.tap(find.text('Log weigh-in'));
      await t.pumpAndSettle();
      return db;
    }

    Future<void> keys(WidgetTester t, String digits) async {
      for (final k in digits.split('')) {
        await t.tap(find.text(k).last);
        await t.pump();
      }
    }

    testWidgets('252.5 after a start of 148 asks first; Cancel saves nothing, Save saves and closes the sheet', (t) async {
      final db = await track(t);
      await keys(t, '252.5');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Save 252.5 kg?'), findsOneWidget);
      expect(await db.select(db.weighIns).get(), isEmpty);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(await db.select(db.weighIns).get(), isEmpty);
      // R2-U13: Cancel returns to the keypad with the typed value, not out of the sheet
      expect(find.text('252.5'), findsWidgets);
      expect(find.text('Save'), findsOneWidget);
      // and the hardware keyboard still works after tapping keys on the pad
      await t.sendKeyDownEvent(LogicalKeyboardKey.digit1, character: '1');
      await t.sendKeyUpEvent(LogicalKeyboardKey.digit1);
      await t.pump();
      expect(find.text('252.5'), findsNothing);
      expect(find.text('1'), findsWidgets);
      await unmountAll(t);
      await db.close();
    });

    testWidgets('confirmed jump is saved and the sheet is gone', (t) async {
      final db = await track(t);
      await keys(t, '252.5');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Save')));
      await t.pumpAndSettle();
      expect((await db.select(db.weighIns).get()).single.kg, 252.5);
      expect(find.text('Weight'), findsWidgets);
      expect(find.byType(BottomSheet), findsNothing);
      await unmountAll(t);
      await db.close();
    });

    testWidgets('147.5 is within 5 kg: no question', (t) async {
      final db = await track(t);
      await keys(t, '147.5');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect((await db.select(db.weighIns).get()).single.kg, 147.5);
      await unmountAll(t);
      await db.close();
    });

    testWidgets('hardware keyboard: digits, dot, backspace and Enter', (t) async {
      final db = await track(t, start: 142);
      Future<void> key(LogicalKeyboardKey k, String? ch) async {
        await t.sendKeyDownEvent(k, character: ch);
        await t.sendKeyUpEvent(k);
        await t.pump();
      }

      await key(LogicalKeyboardKey.digit1, '1');
      await key(LogicalKeyboardKey.digit4, '4');
      await key(LogicalKeyboardKey.digit9, '9');
      await key(LogicalKeyboardKey.backspace, null);
      await key(LogicalKeyboardKey.digit0, '0');
      await key(LogicalKeyboardKey.period, '.');
      await key(LogicalKeyboardKey.digit2, '2');
      await key(LogicalKeyboardKey.enter, null);
      await t.pumpAndSettle();
      expect((await db.select(db.weighIns).get()).single.kg, 140.2);
      await unmountAll(t);
      await db.close();
    });

    testWidgets('R2-U13: digits, dot and numpad keys type without a character in the key event', (t) async {
      final db = await track(t, start: 146);
      Future<void> key(LogicalKeyboardKey k) async {
        await t.sendKeyDownEvent(k); // no character, as a desktop or web keyboard may report
        await t.sendKeyUpEvent(k);
        await t.pump();
      }

      await key(LogicalKeyboardKey.digit1);
      await key(LogicalKeyboardKey.numpad4);
      await key(LogicalKeyboardKey.digit6);
      await key(LogicalKeyboardKey.period);
      await key(LogicalKeyboardKey.numpad5);
      await key(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect((await db.select(db.weighIns).get()).single.kg, 146.5);
      await unmountAll(t);
      await db.close();
    });
  });

  group('Train (W3-06, W3-20)', () {
    testWidgets('month 4 with the home program: no "Month 1", chip says home, prompt says time to swim', (t) async {
      final db = newDb();
      Future<void> prog(String id, String mode, {bool active = false}) => db.into(db.programs).insert(
          ProgramsCompanion.insert(id: id, name: id, mode: mode, person: const Value('him'), daysJson: const Value('[]'), active: Value(active)));
      await prog('h', 'home', active: true);
      await prog('s', 'swim');
      await pumpScreen(t, db, const TrainScreen(), at: DateTime(2026, 12, 15, 10), size: const Size(400, 1800));
      expect(find.textContaining('Month 1'), findsNothing);
      expect(find.text('Training month 4: home workouts'), findsOneWidget);
      expect(find.text('Time to start swimming at the gym'), findsOneWidget);
      expect(find.text('Training week 14 · day 92'), findsOneWidget);
      await unmountAll(t);
      await db.close();
    });

    testWidgets('schedule rows fit at 360 px in Arabic: day name above the selector, no overflow', (t) async {
      final db = newDb();
      await pumpScreen(t, db, const Scaffold(body: TrainSettingsSheet()), arabic: true, size: const Size(360, 2400));
      expect(t.takeException(), isNull);
      expect(find.text('الأربعاء'), findsOneWidget);
      expect(find.text('الثلاثاء'), findsOneWidget);
      await unmountAll(t);
      await db.close();
    });
  });

  testWidgets('Cook shows the same jar as Prep without reopening (W3-02)', (t) async {
    final db = newDb();
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'd1',
        name: 'Bulgogi',
        mealType: 'dinner',
        serviceJson: Value(jsonEncode({'pull': [{'componentId': 'cmp-toum', 'text': 'Toum'}], 'finish': [{'text': 'Lemon'}]}))));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: today(), slot: 'dinner', dishId: const Value('d1')));
    await pumpScreen(t, db, const CookModeScreen(dishId: 'd1'), wrap: (c) => c);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('No prepped batch in stock'), findsOneWidget);
    await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
        id: 'b1', componentId: 'cmp-toum', name: 'Toum', madeOn: today(), useBy: today().add(const Duration(days: 3)), qty: 300, qtyLeft: 280));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('No prepped batch in stock'), findsNothing);
    expect(find.textContaining('280 g left'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('Settings chip reads "سمك عالي الزئبق" (E23)', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ));
    expect(exclusionLabel(ctx, 'high_mercury'), 'سمك عالي الزئبق');
  });
}
