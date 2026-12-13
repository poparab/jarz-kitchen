// R3-B1: the mid-week prep card on Today. R3-B8: "peel boiled eggs" follows the tick in Prep.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/sync/done_merge.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/today/mise_cards.dart';
import 'package:jarz_kitchen/features/today/today_logic.dart' show notPreppedNote;

void main() {
  PrepSummary sum({int tasks = 4, int done = 0, bool past = false}) => PrepSummary(taskCount: tasks, doneCount: done, past: past, built: true);

  group('R3-B1 showMidweekPrepCard', () {
    test('on the mid-week day: shown when the session has jobs', () {
      expect(showMidweekPrepCard(onMidweekDay: true, lateWindow: false, sum: sum(), dinnersAhead: true), isTrue);
      expect(showMidweekPrepCard(onMidweekDay: true, lateWindow: false, sum: const PrepSummary(), dinnersAhead: true), isFalse);
    });
    test('a normal Wednesday (everything ticked) shows nothing', () {
      expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: sum(done: 4), dinnersAhead: true), isFalse);
    });
    test('late in the week with undone work and dinners ahead: the catch-up card', () {
      expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: sum(done: 1), dinnersAhead: true), isTrue);
    });
    test('late in the week, undone work but no dinner left: nothing', () {
      expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: sum(), dinnersAhead: false), isFalse);
    });
    test('outside the late window and not the mid-week day: nothing', () {
      expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: false, sum: sum(), dinnersAhead: true), isFalse);
    });
  });

  test('R3-B8: boiledEggsMadeProvider turns true when the boil-eggs job is ticked while it is being watched', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final day = DateTime(2026, 12, 19);
    final task = {'key': 'bf:boil', 'dishId': 'bf', 'title': 'Boil 6 eggs', 'who': 'her', 'kind': 'burner', 'startMin': 0, 'endMin': 12};
    await db.into(db.prepSessions).insert(PrepSessionsCompanion.insert(
        id: 's1', day: day, kind: 'saturday', timelineJson: Value(jsonEncode([task])), doneJson: Value(freshDoneJson(DateTime(2026, 1, 1)))));
    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    final seen = <bool>[];
    c.listen(boiledEggsMadeProvider(DateTime(2026, 12, 20)), (_, v) => v.whenData(seen.add), fireImmediately: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(seen, [false]);
    // the tick is written by Prep while Today stays mounted
    final row = await (db.select(db.prepSessions)..where((s) => s.id.equals('s1'))).getSingle();
    await PrepRepository(db).setDone(row, 'bf:boil', true);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(seen.last, isTrue, reason: 'the provider did not react to the tick: $seen');
  });

  group('R3-U3 a dish swapped in after prep', () {
    Dish dish() => Dish(
        id: 'dish-lib-093',
        updatedAt: DateTime(2026, 12, 1),
        deleted: false,
        name: 'Churrasco',
        mealType: 'dinner',
        heat: 1,
        difficulty: 'easy',
        status: 'active',
        source: 'library',
        componentsJson: '[]',
        ingredientsJson: jsonEncode([{'name': 'Beef sirloin', 'qty': 750, 'unit': 'g'}, {'name': 'Salt', 'qty': 8, 'unit': 'g'}]),
        stepsJson: '[]',
        prepTasksJson: '[]',
        freezerJson: jsonEncode({'freezable': true}),
        safetyJson: '{}',
        tagsJson: '[]');
    FreezerBag bag(String dish, DateTime cook) => FreezerBag(
        id: 'b-$dish', updatedAt: DateTime(2026, 12, 18), deleted: false, label: 'x', dishId: dish, cookDay: cook, packedOn: DateTime(2026, 12, 18), location: 'freezer', status: 'frozen', emergencyBuffer: false);
    final thu = DateTime(2026, 12, 24);
    final today = DateTime(2026, 12, 22);

    test('week prepped, no bag for this dish: "Not prepped: buy fresh, 750 g Beef sirloin"', () {
      final n = notPreppedNote(dish(), [bag('other', DateTime(2026, 12, 21))], thu, today);
      expect(n, 'Not prepped: buy fresh, 750 g Beef sirloin');
      expect(notPreppedNote(dish(), [bag('other', DateTime(2026, 12, 21))], thu, today, arabic: true), startsWith('مش متجهّز'));
    });
    test('a bag for the day, an unprepped week, or a past day: no note', () {
      expect(notPreppedNote(dish(), [bag('dish-lib-093', thu)], thu, today), isNull);
      expect(notPreppedNote(dish(), const [], thu, today), isNull);
      expect(notPreppedNote(dish(), [bag('other', DateTime(2026, 12, 21))], DateTime(2026, 12, 20), today), isNull);
    });
  });
}
