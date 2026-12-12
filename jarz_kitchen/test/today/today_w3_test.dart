// W3 Today screen: clock rollover, rating moments, cards that agree with each other, Arabic.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/today/sprint_today_card.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  AppDatabase newDb() => AppDatabase.forTesting(NativeDatabase.memory());

  Future<void> dish(AppDatabase db, String id, String name,
      {String? nameAr, String mealType = 'dinner', List<Map<String, dynamic>> tasks = const [], Map<String, dynamic>? freezer, String? service}) {
    return db.into(db.dishes).insert(DishesCompanion.insert(
          id: id,
          name: name,
          nameAr: Value(nameAr),
          mealType: mealType,
          prepTasksJson: Value(jsonEncode(tasks)),
          freezerJson: Value(jsonEncode(freezer ?? {})),
          serviceJson: Value(service),
        ));
  }

  Future<void> plan(AppDatabase db, String id, DateTime day, String dishId, {String slot = 'dinner', String status = 'planned'}) =>
      db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: id, day: day, slot: slot, dishId: Value(dishId), status: Value(status)));

  Future<void> rate(AppDatabase db, String person, String dishId, DateTime day, String verdict) => db.into(db.ratings).insert(
      RatingsCompanion.insert(id: 'rt-$dishId-$person', dishId: dishId, person: person, day: day, verdict: verdict));

  Future<void> tick(WidgetTester t, FakeClock clock, DateTime to) async {
    clock.t = to;
    final c = ProviderScope.containerOf(t.element(find.byType(TodayScreen)));
    c.read(clockProvider.notifier).refresh();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Today moves to the next day at midnight without a restart (W3-03)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await dish(db, 'b', 'Dish B');
    await plan(db, 'p1', DateTime(2026, 12, 13), 'a');
    await plan(db, 'p2', DateTime(2026, 12, 14), 'b');
    final clock = FakeClock(DateTime(2026, 12, 13, 23, 59));
    await pumpScreen(t, db, const TodayScreen(), clock: clock);
    expect(find.text('Dish A'), findsWidgets);
    expect(find.text('Dish B'), findsNothing);
    await tick(t, clock, DateTime(2026, 12, 14, 0, 1));
    expect(find.text('Dish B'), findsWidgets);
    expect(find.text('Rate tonight\'s dinner'), findsNothing); // B is not rated before 20:30
    await unmountAll(t);
    await db.close();
  });

  testWidgets('the rate card appears at 20:30 on the clock, not on the next unrelated rebuild (W3-03)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await plan(db, 'p1', DateTime(2026, 12, 14), 'a');
    final clock = FakeClock(DateTime(2026, 12, 14, 20, 29));
    await pumpScreen(t, db, const TodayScreen(), clock: clock);
    expect(find.text('Rate tonight\'s dinner'), findsNothing);
    expect(find.text('Cook'), findsOneWidget);
    await tick(t, clock, DateTime(2026, 12, 14, 20, 30));
    expect(find.text('Rate tonight\'s dinner'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('last night never marked asks "Did you cook it?"; Yes marks it cooked and then it can be rated (W3-09)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await plan(db, 'p0', DateTime(2026, 12, 13), 'a');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 9));
    expect(find.text('Did you cook it?'), findsOneWidget);
    expect(find.text('Rate last night'), findsNothing);
    expect(find.text('Keep'), findsNothing);
    await t.tap(find.text('Yes, we cooked it'));
    await t.pump(const Duration(milliseconds: 300));
    expect((await db.select(db.planEntries).get()).single.status, 'cooked');
    expect(find.text('Rate last night'), findsOneWidget);
    expect(find.text('Keep'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('"No" skips the dinner and nothing is rated', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await plan(db, 'p0', DateTime(2026, 12, 13), 'a');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 9));
    await t.tap(find.text('No'));
    await t.pump(const Duration(milliseconds: 300));
    expect((await db.select(db.planEntries).get()).single.status, 'skipped');
    expect(find.text('Did you cook it?'), findsNothing);
    expect(await db.select(db.ratings).get(), isEmpty);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('after I rate, the card waits for Reem until she rates (W3-22)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await plan(db, 'p0', DateTime(2026, 12, 13), 'a', status: 'cooked');
    await rate(db, 'him', 'a', DateTime(2026, 12, 13), 'keep');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 9));
    expect(find.textContaining('Waiting for Reem'), findsOneWidget);
    await rate(db, 'her', 'a', DateTime(2026, 12, 13), 'tweak');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Waiting for'), findsNothing);
    expect(find.textContaining('Thank you'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('a cooked dinner collapses to one row (W3-26) and a second dinner entry is listed too (W3-27)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await dish(db, 'b', 'Dish B');
    await plan(db, 'p1', DateTime(2026, 12, 14), 'a', status: 'cooked');
    await plan(db, 'p2', DateTime(2026, 12, 14), 'b');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 9));
    expect(find.text('Cooked: Dish A'), findsOneWidget);
    expect(find.text('Also tonight'), findsOneWidget);
    expect(find.text('Dish B'), findsOneWidget);
    expect(find.text('Cook'), findsOneWidget); // only B can still be cooked
    await unmountAll(t);
    await db.close();
  });

  testWidgets('the Cook button comes before the checklist so it is on screen (W3-26)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A', service: jsonEncode({
      'pull': [for (var i = 0; i < 6; i++) {'text': 'Item $i'}],
      'finish': [{'text': 'Lemon'}],
    }));
    await plan(db, 'p1', DateTime(2026, 12, 14), 'a');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 7, 30), size: const Size(1024, 768));
    final cook = t.getRect(find.text('Cook'));
    expect(cook.bottom, lessThan(768));
    expect(cook.top, lessThan(t.getRect(find.text('Item 0')).top));
    await unmountAll(t);
    await db.close();
  });

  testWidgets('at-thaw card windows: 08:00 and 16:00 today, 18:30 today and tomorrow, cooked dinner drops out (W3-14)', (t) async {
    final db = newDb();
    final thaw = {'acidAtThaw': true, 'freezable': true};
    final tasks = [{'title': 'Add the lime juice', 'when': 'at_thaw', 'who': 'him'}];
    await dish(db, 'a', 'Dish A', freezer: thaw, tasks: tasks);
    await dish(db, 'b', 'Dish B', freezer: thaw, tasks: tasks);
    await plan(db, 'p1', DateTime(2026, 12, 14), 'a');
    await plan(db, 'p2', DateTime(2026, 12, 15), 'b');
    final clock = FakeClock(DateTime(2026, 12, 14, 8));
    await pumpScreen(t, db, const TodayScreen(), clock: clock);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Dish A: Add the lime juice'), findsOneWidget);
    expect(find.text('Dish B: Add the lime juice'), findsNothing);
    await tick(t, clock, DateTime(2026, 12, 14, 16));
    expect(find.text('Dish A: Add the lime juice'), findsOneWidget); // no dead window 15:00-17:00
    await tick(t, clock, DateTime(2026, 12, 14, 18, 30));
    expect(find.text('Dish A: Add the lime juice'), findsOneWidget);
    expect(find.text('Dish B: Add the lime juice'), findsOneWidget);
    expect(find.text('Tonight, for tomorrow\'s marinade'), findsOneWidget);
    await (db.update(db.planEntries)..where((e) => e.id.equals('p1'))).write(const PlanEntriesCompanion(status: Value('cooked')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Dish A: Add the lime juice'), findsNothing);
    expect(find.text('Dish B: Add the lime juice'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('empty freezer: one honest line, no "Move 2 burritos" for burritos that were never made (W3-15)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Dish A');
    await dish(db, 'bf', 'Beef burrito', mealType: 'breakfast', service: jsonEncode({
      'nightBefore': [{'text': 'Move 2 burritos from the freezer to the fridge'}, {'text': 'Peel 2 boiled eggs for him'}],
    }));
    await plan(db, 'p1', DateTime(2026, 12, 15), 'a');
    await plan(db, 'p2', DateTime(2026, 12, 15), 'bf', slot: 'breakfast');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 18, 30));
    expect(find.text('Nothing in the freezer for tomorrow: buy fresh.'), findsOneWidget);
    expect(find.textContaining('Nothing to move'), findsNothing);
    expect(find.textContaining('Move 2 burritos'), findsNothing);
    expect(find.text('Peel 2 boiled eggs for him'), findsOneWidget);
    // with a frozen batch the move step is real
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'fb', label: 'Burritos', packedOn: DateTime(2026, 12, 11), dishId: const Value('bf')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Move 2 burritos'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('Saturday card: empty session says so and names chef\'s night; it is gone by 21:26 (W3-13, W3-31)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Lamb chops');
    await plan(db, 'p1', DateTime(2026, 12, 12), 'a');
    final clock = FakeClock(DateTime(2026, 12, 12, 10));
    await pumpScreen(t, db, const TodayScreen(), clock: clock);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('No prep this morning. Chef\'s night: Lamb chops.'), findsOneWidget);
    expect(find.text('Short prep, then chef\'s night'), findsNothing);
    await tick(t, clock, DateTime(2026, 12, 12, 21, 26));
    expect(find.textContaining('No prep this morning'), findsNothing);
    expect(find.text('Chef\'s night'), findsNothing);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('three quick +250 ml taps give 0.75 L (W3-04)', (t) async {
    final db = newDb();
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 12), size: const Size(400, 2200));
    final btn = find.text('+250 ml');
    await t.ensureVisible(btn);
    await t.pump();
    await t.tap(btn);
    await t.tap(btn);
    await t.tap(btn);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    final row = (await db.select(db.dailyMetrics).get()).single;
    expect(row.waterL, 0.75);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('Arabic dinner card has no English sentence (W3-19)', (t) async {
    final db = newDb();
    await dish(db, 'a', 'Tawook', nameAr: 'شيش طاووق', tasks: [
      {'title': 'Chop the salad', 'titleAr': 'قطّع السلطة', 'when': 'cook_day', 'who': 'her'},
      {'title': 'Grill the chicken', 'titleAr': 'اشوي الفراخ', 'when': 'cook_day', 'who': 'him'},
    ]);
    await plan(db, 'p1', DateTime(2026, 12, 14), 'a');
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 14, 9), arabic: true);
    final card = find.ancestor(of: find.text('عشاء النهارده'), matching: find.byType(Card)).first;
    final texts = [for (final w in t.widgetList<Text>(find.descendant(of: card, matching: find.byType(Text)))) w.data ?? ''];
    expect(texts, contains('شيش طاووق'));
    for (final s in texts) {
      expect(RegExp(r'[A-Za-z]{3,}').hasMatch(s), isFalse, reason: 'English text in the Arabic dinner card: "$s"');
    }
    expect(find.textContaining('قطّع السلطة'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  group('sprint card wording on the last days (W3-23)', () {
    Future<void> show(WidgetTester t, AppDatabase db, DateTime now) async {
      await pumpScreen(t, db, Scaffold(body: SprintTodayCard(now: now)));
    }

    testWidgets('14 Dec ends, 15 Dec ends today, 16 Dec ended; day N of M', (t) async {
      final db = newDb();
      await show(t, db, DateTime(2026, 12, 14, 8));
      expect(find.textContaining('Sprint 01 ends Tue 15 Dec'), findsOneWidget);
      expect(find.text('Day 91 of 92'), findsOneWidget);
      await show(t, db, DateTime(2026, 12, 15, 8));
      expect(find.textContaining('Sprint 01 ends today'), findsOneWidget);
      expect(find.text('Day 92 of 92'), findsOneWidget);
      await show(t, db, DateTime(2026, 12, 16, 8));
      expect(find.textContaining('Sprint 01 ended Tue 15 Dec'), findsOneWidget);
      await unmountAll(t);
      await db.close();
    });
  });
}
