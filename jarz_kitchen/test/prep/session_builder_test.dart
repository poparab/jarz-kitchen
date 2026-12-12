import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_reminders.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';

PlannedDish pd(String id, DateTime day, List<PrepTask> tasks, {String slot = 'dinner'}) =>
    PlannedDish(dishId: id, name: 'Dish $id', slot: slot, day: day, tasks: tasks);

void main() {
  final fri = DateTime(2026, 12, 11); // Friday
  final sat = fri.add(const Duration(days: 1));
  final sun = fri.add(const Duration(days: 2));
  final mon = fri.add(const Duration(days: 3));

  final marinade = [
    const PrepTask(id: 'mix', title: 'Mix marinade', who: 'her', minutes: 10),
    const PrepTask(id: 'rub', title: 'Rub it in', who: 'her', minutes: 5, dependsOn: ['mix']),
    const PrepTask(id: 'rest', title: 'Marinate', kind: 'passive', minutes: 60, dependsOn: ['rub']),
    const PrepTask(id: 'dayb', title: 'Salt the fish', when: 'day_before', minutes: 5),
    const PrepTask(id: 'cook', title: 'Grill', when: 'cook_day', who: 'him', kind: 'burner', minutes: 15),
    const PrepTask(id: 'sauce', title: 'Make toum', when: 'saturday', minutes: 10),
  ];

  test('Friday session: friday tasks, weekend day_before tasks, packs, greens', () {
    final tasks = buildSessionTasks(
      kind: 'friday',
      sessionDay: fri,
      planned: [pd('mon', mon, marinade), pd('sat', sat, marinade), pd('sun', sun, marinade)],
    );
    final keys = tasks.map((e) => e.key).toSet();
    expect(keys, contains('mon:mix'));
    expect(keys, isNot(contains('mon:dayb'))); // Monday dinner has no weekend day-before work
    expect(keys, contains('sat:dayb'));
    expect(keys, contains('sun:dayb'));
    expect(keys, isNot(contains('mon:cook')));
    expect(keys, isNot(contains('mon:sauce')));
    expect(keys, contains('session:greens'));
    expect(keys, contains('mon:pack-20261214'));
    expect(keys, contains('sat:pack-20261212'));
    // the last hands task of Reem and the pack are ONE tick (the pack key keeps the bag creation);
    // the passive marinate waits for it, not the other way round
    expect(keys, isNot(contains('mon:rub')));
    final pack = tasks.firstWhere((e) => e.key == 'mon:pack-20261214').task;
    expect(pack.dependsOn, ['mix']);
    expect(pack.who, 'her');
    expect(pack.title, 'Rub it in + pack & label');
    expect(pack.minutes, 5 + 8);
    expect(tasks.firstWhere((e) => e.key == 'mon:rest').task.dependsOn, [pack.id]);
  });

  test('pack is not merged when the dish has two final hands tasks or a different person does them', () {
    final two = [
      const PrepTask(id: 'a', title: 'A', who: 'her', minutes: 5),
      const PrepTask(id: 'b', title: 'B', who: 'her', minutes: 5),
    ];
    final tasks = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, two)]);
    expect(tasks.map((e) => e.key), containsAll(['mon:a', 'mon:b', 'mon:pack-20261214']));
    expect(tasks.firstWhere((e) => e.key == 'mon:pack-20261214').task.dependsOn, ['a', 'b']);
    final him = [const PrepTask(id: 'slice', title: 'Slice', who: 'him', minutes: 15)];
    final t2 = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, him)]);
    expect(t2.map((e) => e.key), containsAll(['mon:slice', 'mon:pack-20261214']));
    expect(t2.firstWhere((e) => e.key == 'mon:pack-20261214').task.title, startsWith('Pack & label'));
  });

  test('a dinner cooked on the session day cooks itself and is not packed', () {
    final tasks = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('fri', fri, marinade)]);
    final keys = tasks.map((e) => e.key).toSet();
    expect(keys, contains('fri:cook'));
    expect(keys.where((k) => k.contains(':pack-')), isEmpty);
    final r = scheduleSession(tasks);
    expect(r.unscheduled, isEmpty);
  });

  test('Saturday session: saturday tasks only; chef\'s-night cooking is not a morning task', () {
    final tasks = buildSessionTasks(kind: 'saturday', sessionDay: sat, planned: [pd('sat', sat, marinade), pd('mon', mon, marinade)]);
    final keys = tasks.map((e) => e.key).toSet();
    expect(keys, containsAll(['sat:sauce', 'mon:sauce']));
    expect(keys, isNot(contains('sat:cook')));
    expect(keys, isNot(contains('mon:mix')));
    expect(keys.where((k) => k.contains(':pack-') || k.startsWith('session:')), isEmpty);
  });

  test('breakfast prep tasks come in once per dish, without packing', () {
    final bf = [const PrepTask(id: 'eggs', title: 'Boil eggs', minutes: 15)];
    final tasks = buildSessionTasks(
      kind: 'friday',
      sessionDay: fri,
      planned: [pd('bf', mon, bf, slot: 'breakfast'), pd('bf', mon.add(const Duration(days: 1)), bf, slot: 'breakfast')],
    );
    expect(tasks.map((e) => e.key), ['bf:eggs']);
  });

  test('full realistic week schedules without violations and she does no cooking', () {
    final planned = [
      for (var i = 0; i < 7; i++)
        pd('d$i', fri.add(Duration(days: i)), [
          const PrepTask(id: 'mix', title: 'Mix marinade', who: 'her', minutes: 10),
          const PrepTask(id: 'rest', title: 'Marinate', kind: 'passive', minutes: 40, dependsOn: ['mix']),
          const PrepTask(id: 'cook', title: 'Roast', when: 'cook_day', who: 'him', kind: 'oven', minutes: 35),
        ]),
    ];
    final r = scheduleSession(buildSessionTasks(kind: 'friday', sessionDay: fri, planned: planned));
    expect(r.unscheduled, isEmpty);
    expect(r.makespan, lessThan(210));
    expect(r.tasks.where((s) => s.who == 'her' && (s.kind == 'oven' || s.kind == 'burner')), isEmpty);
  });

  test('pack key round trip', () {
    expect(packTaskId(mon), 'pack-20261214');
    final p = parsePackKey('dish-a1:pack-20261214')!;
    expect(p.dishId, 'dish-a1');
    expect(p.cookDay, mon);
    expect(parsePackKey('dish-a1:mix'), isNull);
  });

  group('reminders', () {
    test('session start reminder is 30 min before, one id per weekday, none in the past', () {
      final start = DateTime(2026, 12, 11, 17);
      final r = planSessionStartReminder(start, 'friday', DateTime(2026, 12, 11, 9))!;
      expect(r.at, DateTime(2026, 12, 11, 16, 30));
      expect(r.id, inInclusiveRange(prepStartFirstId, prepStartLastId));
      expect(planSessionStartReminder(start, 'friday', DateTime(2026, 12, 11, 16, 45)), isNull);
    });

    test('marinade heads-up the evening before for dishes with day_before tasks', () {
      final list = planMarinadeReminders([pd('sat', sat, marinade), pd('mon', mon, marinade.take(3).toList())], DateTime(2026, 12, 10, 9));
      expect(list.length, 1);
      expect(list.single.at, DateTime(2026, 12, 11, 20));
      expect(list.single.id, inInclusiveRange(marinadeFirstId, marinadeLastId));
      expect(list.single.body, contains('Salt the fish'));
      expect(planMarinadeReminders([pd('sat', sat, marinade)], DateTime(2026, 12, 11, 21)), isEmpty);
    });
  });
}
