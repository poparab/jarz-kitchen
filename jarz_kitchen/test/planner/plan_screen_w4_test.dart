import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/planner_screen.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';

import 'helpers.dart';

class _Clock extends ClockNotifier {
  _Clock(this.t);
  final DateTime t;
  @override
  DateTime now() => t;
}

void main() {
  late AppDatabase db;
  final fri = DateTime(2026, 12, 4);

  setUp(() async {
    db = memDb();
    await addPeople(db);
    await db.customStatement("UPDATE people SET protein_min_g = 170, kcal_max = 2200 WHERE id = 'him'");
    await db.customStatement("UPDATE people SET protein_min_g = 90, kcal_min = 1650 WHERE id = 'her'");
    await addDish(db, 'bf', mealType: 'breakfast', protein: 'eggs');
    await addDish(db, 'dn', protein: 'chicken');
    await addDish(db, 'dn2', protein: 'chicken');
    await addDish(db, 'snBig', mealType: 'snack');
    await db.customStatement('UPDATE dishes SET kcal_per_portion = 400, protein_per_portion = 25');
    await db.customStatement("UPDATE dishes SET kcal_per_portion = 180, protein_per_portion = 40, name = 'Big snack' WHERE id = 'snBig'");
    for (var i = 0; i < 7; i++) {
      final d = fri.add(Duration(days: i));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'b$i', day: d, slot: 'breakfast', dishId: const Value('bf')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'd$i', day: d, slot: 'dinner', dishId: Value(i == 0 ? 'dn2' : 'dn')));
    }
    planClock = () => fri;
  });
  tearDown(() async {
    planClock = today;
    await db.close();
  });

  Future<void> pump(WidgetTester t, {Size size = const Size(375, 812), DateTime? now, Locale locale = const Locale('en')}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [dbProvider.overrideWithValue(db), clockProvider.overrideWith(() => _Clock(now ?? DateTime(2026, 12, 4, 10)))],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const PlannerScreen(),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('phone: header scrolls with the page and the day list gets at least half the screen (W4-05)', (t) async {
    await pump(t);
    final firstDay = find.byType(Card).first;
    expect(firstDay, findsOneWidget);
    final top = t.getRect(firstDay).top;
    expect(812 - top, greaterThanOrEqualTo(812 * 0.5), reason: 'first day card starts at $top');
    // the header is part of the same scrolling list
    expect(find.byType(ListView), findsWidgets);
    await t.drag(find.byType(ListView).first, const Offset(0, -300));
    await t.pump();
    expect(t.getRect(find.byType(Card).first).top, lessThan(top));
    await close(t);
  });

  testWidgets('a draft week shows Confirm week; before Friday 17:00 there is no prep-day warning, after it there is (W4-11, W4-15)', (t) async {
    await pump(t, now: DateTime(2026, 12, 4, 10));
    expect(find.byKey(const ValueKey('confirm-week')), findsOneWidget);
    expect(find.byKey(const ValueKey('prep-day-started')), findsNothing);
    await close(t);
    // Friday 18:00 of the planned week: the prep session has started
    await pump(t, now: DateTime(2026, 12, 4, 18));
    expect(find.byKey(const ValueKey('prep-day-started')), findsOneWidget);
    expect(find.textContaining('Prep day has started'), findsOneWidget);
    await close(t);
  });

  testWidgets("Reem's low day gets the gentle kcal hint, in English and in Arabic with Latin digits (W4-06, W4-18)", (t) async {
    await pump(t);
    expect(find.byKey(const ValueKey('her-kcal-hint')), findsWidgets);
    expect(find.textContaining('Reem is about'), findsWidgets);
    expect(find.textContaining('1,650'), findsWidgets);
    await close(t);
    await pump(t, locale: const Locale('ar'));
    expect(find.textContaining('ريم ناقصها حوالي'), findsWidgets);
    expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
    await close(t);
  });

  testWidgets('tapping Fix tells what changed and Undo puts it back (W4-09)', (t) async {
    await pump(t);
    // open the issue list from the banner
    await t.tap(find.byIcon(Icons.warning_amber_rounded).first);
    await t.pump(const Duration(milliseconds: 300));
    final fix = find.textContaining('Fix: add Big snack');
    expect(fix, findsWidgets);
    await t.tap(fix.first);
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('Added Big snack as'), findsOneWidget);
    expect((await t.runAsync(() => db.select(db.planEntries).get()))!.where((e) => e.slot == 'snack' && !e.deleted).length, 1);
    await t.tap(find.text('Undo'));
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect((await t.runAsync(() => db.select(db.planEntries).get()))!.where((e) => e.slot == 'snack' && !e.deleted).length, 0);
    await close(t);
  });

  testWidgets('menu closed after the tile is gone: no exception (W4-17)', (t) async {
    await pump(t);
    await t.tap(find.byIcon(Icons.more_vert).first);
    await t.pumpAndSettle();
    expect(find.text('Change dish'), findsOneWidget);
    // leave the screen while the sheet is open, then close the sheet's route
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
  });
}
