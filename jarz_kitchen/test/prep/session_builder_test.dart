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
    // Saturday's dinner has two last tasks of Reem's (rub, day-before salting): the pack rides on one
    expect(keys, isNot(contains('sat:dayb')));
    final satPack = tasks.firstWhere((e) => e.key == 'sat:pack-20261212').task;
    expect(satPack.title, 'Salt the fish + pack & label');
    expect(satPack.dependsOn, contains('rub'));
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

  test('pack merges into the dish\'s last hands task, whoever owns it', () {
    // two final tasks of hers: the pack rides on the last one and still waits for the other
    final two = [
      const PrepTask(id: 'a', title: 'A', who: 'her', minutes: 5),
      const PrepTask(id: 'b', title: 'B', who: 'her', minutes: 5),
    ];
    final tasks = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, two)]);
    final keys = tasks.map((e) => e.key).toList();
    expect(keys.where((k) => k.startsWith('mon:')).length, 2);
    final pack = tasks.firstWhere((e) => e.key == 'mon:pack-20261214').task;
    expect(pack.title, 'B + pack & label');
    expect(pack.dependsOn, ['a']);
    expect(pack.minutes, 5 + 8);
    // "either" is merged too
    final either = [const PrepTask(id: 'e', title: 'Portion', who: 'either', minutes: 6)];
    final te = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, either)]);
    expect(te.map((e) => e.key), isNot(contains('mon:e')));
    expect(te.firstWhere((e) => e.key == 'mon:pack-20261214').task.title, 'Portion + pack & label');
    // Reem's task first, then his coat-and-bag step last: the pack is merged into HIS step (no separate
    // Reem "Pack & label" task), keeps the pack key, and takes his name and the extra minutes
    final chain = [
      const PrepTask(id: 'mix', title: 'Mix', who: 'her', minutes: 5),
      const PrepTask(id: 'bag', title: 'Coat and bag', who: 'him', minutes: 8, dependsOn: ['mix']),
    ];
    final tc = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, chain)]);
    expect(tc.map((e) => e.key), containsAll(['mon:mix', 'mon:pack-20261214']));
    expect(tc.map((e) => e.key), isNot(contains('mon:bag')));
    expect(tc.where((e) => e.task.title.startsWith('Pack & label')), isEmpty);
    final merged = tc.firstWhere((e) => e.key == 'mon:pack-20261214').task;
    expect(merged.title, 'Coat and bag + pack & label');
    expect(merged.who, 'him');
    expect(merged.kind, 'hands');
    expect(merged.minutes, 8 + 8);
    expect(merged.dependsOn, ['mix']);
    // his only task: merged as well
    final him = [const PrepTask(id: 'slice', title: 'Slice', who: 'him', minutes: 15)];
    final t2 = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, him)]);
    expect(t2.map((e) => e.key).toSet(), {'mon:pack-20261214', 'session:greens'});
    final slice = t2.firstWhere((e) => e.key == 'mon:pack-20261214').task;
    expect(slice.title, 'Slice + pack & label');
    expect(slice.who, 'him');
    // a dish with no hands task in this session keeps a separate Pack & label for Reem
    final none = [const PrepTask(id: 'cook', title: 'Grill', when: 'cook_day', who: 'him', kind: 'burner', minutes: 15)];
    final t3 = buildSessionTasks(kind: 'friday', sessionDay: fri, planned: [pd('mon', mon, none)]);
    final lone = t3.firstWhere((e) => e.key == 'mon:pack-20261214').task;
    expect(lone.title, startsWith('Pack & label'));
    expect(lone.who, 'her');
    expect(lone.dependsOn, isEmpty);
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
    // the same "Make toum" job of two dishes is done once and names both
    expect(keys, contains('sat:sauce'));
    expect(keys, isNot(contains('mon:sauce')));
    expect(tasks.firstWhere((e) => e.key == 'sat:sauce').task.title, 'Make toum (for Dish sat, Dish mon)');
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
