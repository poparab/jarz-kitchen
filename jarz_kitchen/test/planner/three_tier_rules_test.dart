import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/household_rules.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';

import 'helpers.dart';

void main() {
  final fri = DateTime(2026, 12, 4); // Friday
  final sat = fri.add(const Duration(days: 1));
  final sun = fri.add(const Duration(days: 2));
  final mon = fri.add(const Duration(days: 3));
  final tue = fri.add(const Duration(days: 4));

  Dish makeDish(
    String id, {
    String? name,
    String protein = 'chicken',
    String difficulty = 'easy',
    int? activeMin = 15,
    int? totalMin,
    List<String> tags = const [],
  }) =>
      Dish(
        id: id,
        updatedAt: DateTime(2026),
        deleted: false,
        name: name ?? id,
        mealType: 'dinner',
        proteinType: protein,
        heat: 1,
        difficulty: difficulty,
        activeMin: activeMin,
        totalMin: totalMin,
        status: 'active',
        source: 'sprint01',
        componentsJson: '[]',
        ingredientsJson: '[]',
        stepsJson: '[]',
        prepTasksJson: '[]',
        freezerJson: '{"freezable":true}',
        safetyJson: '{}',
        tagsJson: jsonEncode(tags),
        serviceJson: '{}',
      );

  PlanEntry makeDinner(DateTime day, String dishId) => PlanEntry(
        id: 'e-${day.day}-$dishId',
        updatedAt: DateTime(2026),
        deleted: false,
        day: day,
        slot: 'dinner',
        dishId: dishId,
        carbDay: false,
        status: 'planned',
      );

  test('prep constants preserve existing windows and define three-tier limits', () {
    expect(fridayWindowMin, 210);
    expect(saturdayWindowMin, 60);
    expect(midweekHandsCapMin, 45);
    expect(fridayFreshnessWindowMin, 240); // he gives Friday up to 4 h: a guide, not a cap
    expect(weeknightPreferredActiveMin, 15);
    expect(weeknightMaxActiveMin, 30);
  });

  group('checkWeek weeknight active-time rules', () {
    test('<=15m active is clean, 16..30m is info only, >30m warns, 90m passive + 12m active is clean', () {
      final fast = makeDish('fast15', activeMin: 15, totalMin: 20);
      final passiveLong = makeDish('passive90', activeMin: 12, totalMin: 102, tags: ['oven']);
      final mid16 = makeDish('mid16', activeMin: 16, totalMin: 25);
      final mid30 = makeDish('mid30', activeMin: 30, totalMin: 40);
      final over31 = makeDish('over31', activeMin: 31, totalMin: 35);
      final medHard = makeDish('medHard', difficulty: 'medium', activeMin: 15);
      final dishes = [fast, passiveLong, mid16, mid30, over31, medHard];

      // <=15m active and 90m passive + 12m active on weeknights emit neither warn nor info for active time.
      final cleanIssues = checkWeek(
        [makeDinner(sun, fast.id), makeDinner(mon, passiveLong.id)],
        dishes,
      );
      expect(cleanIssues.where((i) => i.code == 'weeknight_hard' || i.code == 'weeknight_long_active'), isEmpty);

      // 16..30m emits Severity.info weeknight_long_active only (no weeknight_hard warning).
      final infoIssues = checkWeek(
        [makeDinner(sun, mid16.id), makeDinner(mon, mid30.id)],
        dishes,
      );
      expect(infoIssues.where((i) => i.code == 'weeknight_hard'), isEmpty);
      final longs = infoIssues.where((i) => i.code == 'weeknight_long_active').toList();
      expect(longs.length, 2);
      expect(longs.every((i) => i.severity == Severity.info), isTrue);

      // >30m active or difficulty != easy emits Severity.warn weeknight_hard (and not weeknight_long_active).
      final warnIssues = checkWeek(
        [makeDinner(sun, over31.id), makeDinner(mon, medHard.id)],
        dishes,
      );
      final hards = warnIssues.where((i) => i.code == 'weeknight_hard').toList();
      expect(hards.length, 2);
      expect(hards.every((i) => i.severity == Severity.warn), isTrue);
      expect(hards.first.message, contains('30 min active or less'));
      expect(warnIssues.where((i) => i.code == 'weeknight_long_active'), isEmpty);

      // Saturday is chef's night: activeMin > 30 and medium difficulty are allowed without warnings/info.
      final satIssues = checkWeek(
        [makeDinner(sat, over31.id)],
        dishes,
      );
      expect(satIssues.where((i) => i.code == 'weeknight_hard' || i.code == 'weeknight_long_active'), isEmpty);
    });
  });

  group('auto_plan stock-first scoring and <=15m weeknight preference', () {
    test('dinnerScore gives +0.8 for stockedBags and +0.25 for <=15m weeknight', () {
      final stocked = makeDish('d-stocked', activeMin: 20);
      final fresh = makeDish('d-fresh', activeMin: 20);
      final fast15 = makeDish('d-fast', activeMin: 15);
      final slow25 = makeDish('d-slow', activeMin: 25);

      final inp = DraftInput(
        friday: fri,
        dinners: [stocked, fresh, fast15, slow25],
        stockedBags: {'d-stocked': 2},
      );

      expect(dinnerScore(inp, stocked, mon) - dinnerScore(inp, fresh, mon), closeTo(0.8, 1e-9));
      expect(dinnerScore(inp, fast15, mon) - dinnerScore(inp, slow25, mon), closeTo(0.25, 1e-9));
      // No <=15m weeknight bonus on Saturday or Friday.
      expect(dinnerScore(inp, fast15, sat) - dinnerScore(inp, slow25, sat), closeTo(0.0, 1e-9));
    });

    test('chooseWeek prefers stockedBags + <=15m weeknights and accepts 25m easy while avoiding >30m on weeknights', () {
      // Two chicken options + other proteins; stockedFast has +0.8 (stock) +0.25 (<=15m) = +1.05 > jitter 0.6.
      final stockedFast = makeDish('chk-stocked', protein: 'chicken', activeMin: 15);
      final fresh25 = makeDish('chk-25', protein: 'chicken', activeMin: 25);
      final fresh35 = makeDish('chk-35', protein: 'chicken', activeMin: 35);
      final pool = [
        stockedFast,
        fresh25,
        fresh35,
        makeDish('chk-15b', protein: 'chicken', activeMin: 15),
        makeDish('chk-15c', protein: 'chicken', activeMin: 15),
        makeDish('red-1', protein: 'beef', activeMin: 15),
        makeDish('red-2', protein: 'lamb', activeMin: 15),
        makeDish('fish-1', protein: 'fish', activeMin: 15, tags: ['oven']),
        makeDish('shrimp-1', protein: 'shrimp', activeMin: 15),
      ];

      // Stocked dish is picked reliably across seeds.
      for (var seed = 0; seed < 5; seed++) {
        final res = chooseWeek(
          DraftInput(
            friday: fri,
            dinners: pool,
            stockedBags: {'chk-stocked': 1},
          ),
          seed: seed,
        );
        expect(res.dinners.values, contains('chk-stocked'));
        // chk-35 (>30m) is excluded on weeknights when <=30m options exist.
        res.dinners.forEach((day, id) {
          if (day.weekday != DateTime.friday && day.weekday != DateTime.saturday) {
            expect(id, isNot('chk-35'));
          }
        });
      }

      // A 25m easy dish is valid on weeknights when no faster chicken alternatives remain.
      final tightPool = [
        fresh25,
        fresh35,
        makeDish('chk-a', protein: 'chicken', activeMin: 15),
        makeDish('chk-b', protein: 'chicken', activeMin: 15),
        makeDish('red-1', protein: 'beef', activeMin: 15),
        makeDish('red-2', protein: 'lamb', activeMin: 15),
        makeDish('fish-1', protein: 'fish', activeMin: 15, tags: ['oven']),
        makeDish('shrimp-1', protein: 'shrimp', activeMin: 15),
      ];
      final res25 = chooseWeek(DraftInput(friday: fri, dinners: tightPool), seed: 0);
      expect(res25.dinners.values, contains('chk-25'));
      expect(res25.dinners.values, isNot(contains('chk-35')));
    });

    test('loadDraftContext populates stockedBags from unclaimed frozen non-buffer bags', () async {
      final db = memDb();
      addTearDown(db.close);
      planClock = () => fri;
      addTearDown(() => planClock = today);
      await addPeople(db);
      await seedPool(db);

      // Stocked unclaimed frozen bag -> counted.
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
            id: 'bag-stock',
            label: 'Stocked chicken',
            packedOn: fri.subtract(const Duration(days: 7)),
            dishId: const Value('chk0'),
          ));
      // Emergency buffer bag -> NOT counted.
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
            id: 'bag-buf',
            label: 'Buffer chicken',
            packedOn: fri.subtract(const Duration(days: 7)),
            dishId: const Value('chk1'),
            emergencyBuffer: const Value(true),
          ));
      // Already assigned to a cookDay -> NOT counted.
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
            id: 'bag-assigned',
            label: 'Assigned chicken',
            packedOn: fri.subtract(const Duration(days: 7)),
            dishId: const Value('chk2'),
            cookDay: Value(mon),
          ));

      final ctx = await loadDraftContext(db, fri);
      expect(ctx.input.stockedBags, {'chk0': 1});
    });
  });

  group('Friday freshness prep with stockedDishIds', () {
    final prepTasks = const [
      PrepTask(id: 'mix', title: 'Mix marinade', who: 'her', minutes: 10),
      PrepTask(id: 'rub', title: 'Coat and bag', who: 'him', minutes: 8, dependsOn: ['mix']),
      PrepTask(id: 'rest', title: 'Marinate', kind: 'passive', minutes: 40, dependsOn: ['rub']),
      PrepTask(id: 'cook', title: 'Grill', when: 'cook_day', who: 'him', kind: 'burner', minutes: 15),
    ];

    test('buildSessionTasks skips Friday marinate and pack tasks for stockedDishIds while keeping greens and non-stocked dishes', () {
      final planned = [
        PlannedDish(dishId: 'stocked-d', name: 'Stocked Chicken', slot: 'dinner', day: mon, tasks: prepTasks),
        PlannedDish(dishId: 'fresh-d', name: 'Fresh Chicken', slot: 'dinner', day: tue, tasks: prepTasks),
      ];

      final tasks = buildSessionTasks(
        kind: 'friday',
        sessionDay: fri,
        planned: planned,
        stockedDishIds: {'stocked-d'},
      );
      final keys = tasks.map((t) => t.key).toSet();

      // Stocked dish has no Friday prep or pack tasks.
      expect(keys.where((k) => k.startsWith('stocked-d:')), isEmpty);
      // Greens and non-stocked dish prep + merged pack task stay.
      expect(keys, contains('session:greens'));
      expect(keys, contains('fresh-d:mix'));
      expect(keys, contains('fresh-d:pack-${dayStamp(tue)}'));
    });

    test('scheduleWeekSession drops shop walk on Friday only when all planned dinners are stocked', () {
      final planned = [
        PlannedDish(dishId: 'stocked-1', name: 'Stocked 1', slot: 'dinner', day: mon, tasks: prepTasks),
        PlannedDish(dishId: 'stocked-2', name: 'Stocked 2', slot: 'dinner', day: tue, tasks: prepTasks),
      ];

      final allStocked = scheduleWeekSession(
        kind: 'friday',
        sessionDay: fri,
        planned: planned,
        list: const PrepList([], []),
        stockedDishIds: {'stocked-1', 'stocked-2'},
      );
      expect(allStocked.tasks.where((t) => t.title == 'Shop walk'), isEmpty);
      expect(allStocked.tasks.any((t) => t.key == 'session:greens'), isTrue);

      final partialStocked = scheduleWeekSession(
        kind: 'friday',
        sessionDay: fri,
        planned: planned,
        list: const PrepList([], []),
        stockedDishIds: {'stocked-1'},
      );
      expect(partialStocked.tasks.where((t) => t.title == 'Shop walk').length, 2);
    });

    test('PrepRepository.liveSession skips Friday protein tasks and shop walk when planned dinners are stocked in db', () async {
      final db = memDb();
      addTearDown(db.close);
      await addPeople(db);
      await db.into(db.dishes).insert(DishesCompanion.insert(
            id: 'd-stock',
            name: 'Stocked Kabab',
            mealType: 'dinner',
            proteinType: const Value('chicken'),
            prepTasksJson: Value(encodeList(prepTasks)),
            freezerJson: const Value('{"freezable":true}'),
          ));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
            id: 'p1',
            day: mon,
            slot: 'dinner',
            dishId: const Value('d-stock'),
          ));
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
            id: 'fb-1',
            label: 'Stocked Kabab',
            packedOn: fri.subtract(const Duration(days: 7)),
            dishId: const Value('d-stock'),
          ));

      final repo = PrepRepository(db, clock: () => fri);
      final live = await repo.liveSession(fri, 'friday', now: fri.subtract(const Duration(days: 1)));
      final keys = live.result.tasks.map((t) => t.key).toSet();

      expect(keys.where((k) => k.startsWith('d-stock:')), isEmpty);
      expect(live.result.tasks.where((t) => t.title == 'Shop walk'), isEmpty);
      expect(keys, contains('session:greens'));
    });
  });
}
