import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';

import '../mise/fixtures.dart';

MiseComponent comp(
  String id, {
  int keeps = 4,
  bool freezable = false,
  int active = 20,
  String role = 'sauce',
  String resource = 'hands',
  String name = '',
}) =>
    MiseComponent(
      id: id,
      name: name.isEmpty ? id : name,
      role: role,
      keepsDays: keeps,
      freezable: freezable,
      freezerDays: 60,
      yieldQty: 200,
      yieldUnit: 'g',
      prep: ComponentPrep(activeMin: active, resource: resource, who: 'either'),
    );

MiseNeed need(String c, int day, double qty, {String dish = 'D'}) =>
    MiseNeed(componentId: c, day: dayAt(day), qty: qty, unit: 'g', dishId: dish, dishName: dish);

/// One dinner per day with a realistic dish-level Friday load: mix (Reem), rest (passive), slice (him)
/// and a cook-day task.
List<PlannedDish> week() => [
      for (var i = 0; i < 7; i++)
        PlannedDish(
          dishId: 'dish$i',
          name: 'Dinner $i',
          slot: 'dinner',
          day: dayAt(i),
          tasks: const [
            PrepTask(id: 'mix', title: 'Mix marinade', who: 'her', minutes: 10),
            PrepTask(id: 'rest', title: 'Marinate', kind: 'passive', minutes: 40, dependsOn: ['mix']),
            PrepTask(id: 'slice', title: 'Slice the meat', who: 'him', minutes: 12, dependsOn: ['mix']),
            PrepTask(id: 'setout', title: 'Set out', when: 'cook_day', minutes: 10),
            PrepTask(id: 'cook', title: 'Fire dinner', when: 'cook_day', who: 'him', kind: 'burner', minutes: 15, dependsOn: ['setout']),
          ],
        ),
    ];

void main() {
  final planned = week();

  test('Saturday is a morning prep window: no shop walk, no cook-day (Fire dinner) tasks', () {
    final sat = dayAt(1);
    final tasks = buildSessionTasks(kind: 'saturday', sessionDay: sat, planned: planned);
    expect(tasks.where((t) => t.task.when == 'cook_day'), isEmpty);
    final r = scheduleWeekSession(kind: 'saturday', sessionDay: sat, planned: planned, list: const PrepList([], []));
    expect(r.tasks.where((t) => t.title == 'Shop walk'), isEmpty);
    // Friday keeps its shop walk (once per person) and the dinner that cooks itself.
    final f = scheduleWeekSession(kind: 'friday', sessionDay: fri, planned: planned, list: const PrepList([], []));
    expect(f.tasks.where((t) => t.title == 'Shop walk').length, 2);
    expect(f.tasks.any((t) => t.key == 'dish0:cook'), isTrue);
  });

  test('a week that fits: Friday ends by 20:30, Saturday <= 60 min, nothing made twice', () {
    final comps = {
      for (final id in ['chimi', 'toum', 'pickle', 'tahini']) id: comp(id, keeps: 7, active: 12),
      'hawawshi': comp('hawawshi', keeps: 1, freezable: true, role: 'base', name: 'Hawawshi spiced beef (raw)', active: 15),
      'bulgogi': comp('bulgogi', keeps: 3, freezable: true, role: 'marinade', active: 8),
    };
    final needs = [
      for (final id in ['chimi', 'toum', 'pickle', 'tahini']) ...[need(id, 1, 100), need(id, 3, 100)],
      need('hawawshi', 1, 280), need('hawawshi', 3, 280), need('hawawshi', 4, 280),
      need('bulgogi', 1, 269), need('bulgogi', 4, 269),
    ];
    final fit = fitPrepList(weekStart: fri, needs: needs, components: comps, planned: planned);
    expect(fit.results['friday']!.makespan, lessThanOrEqualTo(210));
    expect(fit.results['saturday']!.makespan, lessThanOrEqualTo(60));
    expect(fit.results['midweek']!.makespan, lessThanOrEqualTo(120));
    // each component is made once, none re-made on Saturday or mid-week
    for (final id in comps.keys) {
      expect(fit.list.batches.where((b) => b.componentId == id && !b.frozen).length, lessThanOrEqualTo(1), reason: id);
    }
    final raw = fit.list.batches.where((b) => b.componentId == 'hawawshi').toList();
    expect(raw.length, 1);
    expect(raw.single.session, 'friday');
    expect(raw.single.frozen, isTrue);
    expect(raw.single.needQty, closeTo(840, 1e-6));
    // no duplicate shop walk across sessions
    final walks = [for (final k in ['saturday', 'midweek']) ...fit.results[k]!.tasks.where((t) => t.title == 'Shop walk')];
    expect(walks, isEmpty);
    // every session has its own jar-labelling task; everything else must be unique across sessions
    final keys = fit.results.values.expand((r) => r.tasks).map((t) => t.key).where((k) => k != 'component:cmp-labels').toList();
    expect(keys.toSet().length, keys.length);
  });

  test('a Friday that is too full moves a flexible batch to Saturday, then reports what is left', () {
    // Seven 3-day sauces, 30 min each: Friday alone would run far past 20:30.
    final comps = {for (var i = 0; i < 7; i++) 's$i': comp('s$i', keeps: 3, active: 30)};
    final needs = [for (var i = 0; i < 7; i++) ...[need('s$i', 1, 100), need('s$i', 3, 100)]];
    final plain = buildPrepList(weekStart: fri, needs: needs, components: comps);
    expect(plain.forSession('friday').length, 7); // the planner alone puts everything on Friday
    final fit = fitPrepList(weekStart: fri, needs: needs, components: comps, planned: planned);
    expect(fit.list.moved, isNotEmpty);
    // Friday got lighter, and no batch exists twice for the same need window
    expect(fit.list.forSession('friday').length, lessThan(7));
    expect(fit.results['friday']!.makespan, lessThan(scheduleWeekSession(kind: 'friday', sessionDay: fri, planned: planned, list: plain).makespan));
    // anything moved is still within its keepsDays for every need it covers
    for (final b in fit.list.batches) {
      final c = comps[b.componentId]!;
      final si = b.session == 'friday' ? 0 : (b.session == 'saturday' ? 1 : 4);
      expect(b.firstNeedDay, greaterThanOrEqualTo(si));
      expect(b.lastNeedDay - si, lessThanOrEqualTo(c.fridgeDays));
    }
  });

  test('work that cannot fit anywhere still reports the biggest jobs', () {
    final comps = {for (var i = 0; i < 12; i++) 's$i': comp('s$i', keeps: 0, active: 40)};
    final needs = [for (var i = 0; i < 12; i++) need('s$i', 0, 100)];
    final fit = fitPrepList(weekStart: fri, needs: needs, components: comps, planned: planned);
    expect(fit.results['friday']!.overrunMin(210), greaterThan(0));
    expect(fit.list.hints['friday'], isNotEmpty);
    expect(fit.list.hints['friday']!.first.minutes, greaterThan(0));
  });

  test('scheduleBest never does worse than the ranked schedule', () {
    final tasks = [
      ...buildSessionTasks(kind: 'friday', sessionDay: fri, planned: planned),
    ];
    final a = scheduleSession(tasks);
    final b = scheduleBest(tasks);
    expect(b.makespan, lessThanOrEqualTo(a.makespan));
    expect(b.unscheduled, isEmpty);
  });
}
