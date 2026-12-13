// R2-S8 (planner side): a dish that does not freeze and keeps only a few days in the fridge is placed
// (by the planner) only inside that life, counted from the prep session that makes it; a manual
// placement beyond it raises a warning. The window is read from the dish data.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/fridge_life.dart';
import 'package:jarz_kitchen/features/planner/rules/household_rules.dart';

import 'swipe_deck_test.dart' show mk, dinnerPool;

Dish fridgeOnly(String id, {String protein = 'beef', int? keeps = 2, bool freezable = false, List<Map<String, dynamic>> tasks = const []}) =>
    mk(id, protein: protein).copyWith(
      freezerJson: jsonEncode({'freezable': freezable, if (keeps != null) 'keepsDaysFridge': keeps}),
      prepTasksJson: jsonEncode(tasks),
    );

PlanEntry dinnerOn(DateTime day, String dishId) =>
    PlanEntry(id: 'e-$dishId-${day.day}', updatedAt: DateTime(2026), deleted: false, day: day, slot: 'dinner', dishId: dishId, carbDay: false, status: 'planned');

void main() {
  final fri = DateTime(2026, 12, 18);
  DateTime dayN(int n) => addDays(fri, n);

  group('fridgeLifeOk reads the dish data', () {
    test('keeps 2 from the Friday session: Fri, Sat, Sun yes; Mon to Thu no', () {
      final d = fridgeOnly('t', keeps: 2);
      expect([for (var i = 0; i < 7; i++) fridgeLifeOk(d, dayN(i), fri)], [true, true, true, false, false, false, false]);
      expect(fridgeLastCookOffset(d), 2);
    });
    test('keeps 1 (marinated lamb chops): Friday and Saturday only', () {
      final d = fridgeOnly('c', protein: 'lamb', keeps: 1);
      expect([for (var i = 0; i < 4; i++) fridgeLifeOk(d, dayN(i), fri)], [true, true, false, false]);
    });
    test('a dish that freezes, or has no stated fridge life, has no limit', () {
      expect(fridgeLifeOk(fridgeOnly('f', freezable: true), dayN(5), fri), isTrue);
      expect(fridgeLifeOk(fridgeOnly('n', keeps: null), dayN(5), fri), isTrue); // beef, no stated life
      expect(fridgeLifeOk(fridgeOnly('fish', protein: 'fish', keeps: null), dayN(1), fri), isTrue); // raw fish: 1 day, Friday and Saturday (R3-U2)
      expect(fridgeLifeOk(fridgeOnly('fish', protein: 'fish', keeps: null), dayN(2), fri), isFalse);
      expect(fridgeOnlyDays(fridgeOnly('f', freezable: true)), isNull);
    });
    test('made only in the Saturday session: the life counts from Saturday', () {
      final d = fridgeOnly('s', keeps: 2, tasks: [
        {'id': 't1', 'title': 'Brine', 'who': 'him', 'when': 'saturday', 'kind': 'hands', 'minutes': 10}
      ]);
      expect([for (var i = 0; i < 5; i++) fridgeLifeOk(d, dayN(i), fri)], [true, true, true, true, false]);
    });
    test('without an explicit Friday it uses the prep week of the day', () {
      expect(fridgeLifeOk(fridgeOnly('t', keeps: 2), DateTime(2026, 12, 21)), isFalse); // Monday
      expect(fridgeLifeOk(fridgeOnly('t', keeps: 2), DateTime(2026, 12, 20)), isTrue); // Sunday
    });
  });

  test('checkWeek warns when a fridge-only dish is placed beyond its life, and not inside it', () {
    final d = fridgeOnly('tender', keeps: 2);
    final late = checkWeek([dinnerOn(dayN(3), 'tender')], [d]);
    final warn = late.where((i) => i.code == 'fridge_life').toList();
    expect(warn, hasLength(1));
    expect(warn.single.severity, Severity.warn);
    expect(warn.single.dishId, 'tender');
    expect(warn.single.message, contains('not for the freezer'));
    expect(warn.single.messageAr, isNotNull);
    expect(checkWeek([dinnerOn(dayN(2), 'tender')], [d]).where((i) => i.code == 'fridge_life'), isEmpty);
    // the same dish marked freezable raises nothing on Monday
    final fz = fridgeOnly('tender', keeps: 2, freezable: true);
    expect(checkWeek([dinnerOn(dayN(3), 'tender')], [fz]).where((i) => i.code == 'fridge_life'), isEmpty);
  });

  test('the planner never puts a fridge-only dish after its life (many seeds), and it follows the data', () {
    for (final keeps in [1, 2]) {
      final pool = [
        for (final d in dinnerPool()) d.id == 'r0' || d.id == 'r1' || d.id == 'r2' ? fridgeOnly(d.id, protein: d.proteinType ?? 'beef', keeps: keeps) : d,
      ];
      var placed = 0;
      for (var seed = 0; seed < 60; seed++) {
        final r = chooseWeek(DraftInput(friday: fri, dinners: pool, breakfasts: const []), seed: seed);
        r.dinners.forEach((day, id) {
          final dish = pool.firstWhere((d) => d.id == id);
          if (fridgeOnlyDays(dish) != null) placed++;
          expect(fridgeLifeOk(dish, day, fri), isTrue, reason: 'seed $seed keeps $keeps: $id on ${day.weekday}');
        });
      }
      expect(placed, greaterThan(0), reason: 'fridge-only dishes are still used inside their window');
    }
  });
}
