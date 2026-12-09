import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';

PrepTask t(String id, {String who = 'either', String kind = 'hands', int min = 10, List<String> deps = const [], int? wait, String? title}) =>
    PrepTask(id: id, title: title ?? 'Task $id', who: who, kind: kind, minutes: min, dependsOn: deps, maxWaitMin: wait);

List<SessionTask> dish(String d, List<PrepTask> ts) => [for (final x in ts) SessionTask(d, x)];

ScheduledTask by(ScheduleResult r, String key) => r.tasks.firstWhere((x) => x.key == key);

/// Person-busy intervals [start, end) including shop walk, using attention minutes.
List<(int, int, String)> personIntervals(ScheduleResult r) => [
      for (final s in r.tasks)
        if (s.kind != 'passive') (s.startMin, s.startMin + (r.attention[s.key] ?? 0), s.who),
    ];

void main() {
  group('scheduler', () {
    test('shop walk first: both people, 30 min, everything else after it', () {
      final r = scheduleSession(dish('a', [t('x'), t('y', kind: 'passive', min: 20)]));
      final walks = r.tasks.where((s) => s.title == 'Shop walk').toList();
      expect(walks.map((w) => w.who).toSet(), {'him', 'her'});
      expect(walks.every((w) => w.startMin == 0 && w.endMin == 30), isTrue);
      for (final s in r.tasks.where((s) => s.title != 'Shop walk')) {
        expect(s.startMin, greaterThanOrEqualTo(30));
      }
    });

    test('dependencies are respected', () {
      final r = scheduleSession([
        ...dish('a', [t('a1', min: 15), t('a2', kind: 'passive', min: 30, deps: ['a1']), t('a3', min: 10, deps: ['a2'])]),
      ]);
      expect(by(r, 'a:a2').startMin, greaterThanOrEqualTo(by(r, 'a:a1').endMin));
      expect(by(r, 'a:a3').startMin, greaterThanOrEqualTo(by(r, 'a:a2').endMin));
      expect(r.unscheduled, isEmpty);
    });

    test('dependency on a task outside the session is ignored', () {
      final r = scheduleSession(dish('a', [t('a1', deps: ['missing'])]));
      expect(r.unscheduled, isEmpty);
    });

    test('dependency cycle ends up unscheduled instead of hanging', () {
      final r = scheduleSession(dish('a', [t('a1', deps: ['a2']), t('a2', deps: ['a1']), t('a3')]));
      expect(r.unscheduled.toSet(), {'a:a1', 'a:a2'});
      expect(by(r, 'a:a3').startMin, 30);
    });

    test('nobody is double-booked, oven holds one task at a time', () {
      final tasks = <SessionTask>[];
      for (var d = 0; d < 7; d++) {
        tasks.addAll(dish('d$d', [
          t('cut', min: 8),
          t('mix', who: 'him', min: 6, deps: ['cut']),
          t('marinate', kind: 'passive', min: 30, deps: ['mix']),
          t('roast', who: 'him', kind: d.isEven ? 'oven' : 'burner', min: 25, deps: ['marinate']),
          t('pack', who: 'her', min: 8, deps: ['mix']),
        ]));
      }
      final r = scheduleSession(tasks);
      expect(r.unscheduled, isEmpty);
      final iv = personIntervals(r);
      for (final p in const ['him', 'her']) {
        final mine = iv.where((e) => e.$3 == p && e.$2 > e.$1).toList()..sort((a, b) => a.$1.compareTo(b.$1));
        for (var i = 1; i < mine.length; i++) {
          expect(mine[i].$1, greaterThanOrEqualTo(mine[i - 1].$2), reason: '$p double-booked');
        }
      }
      final oven = r.tasks.where((s) => s.resource == 'oven').toList()..sort((a, b) => a.startMin.compareTo(b.startMin));
      for (var i = 1; i < oven.length; i++) {
        expect(oven[i].startMin, greaterThanOrEqualTo(oven[i - 1].endMin));
      }
    });

    test('oven capacity is 1: three 30-min oven tasks run back to back', () {
      final r = scheduleSession([
        ...dish('a', [t('o1', who: 'him', kind: 'oven', min: 30)]),
        ...dish('b', [t('o2', who: 'him', kind: 'oven', min: 30)]),
        ...dish('c', [t('o3', who: 'him', kind: 'oven', min: 30)]),
      ]);
      expect(r.makespan, 30 + 90);
    });

    test('burners are limited and use distinct resources while concurrent', () {
      final tasks = [for (var i = 0; i < 6; i++) ...dish('d$i', [t('b', who: 'him', kind: 'burner', min: 40, title: 'Simmer base')])];
      final r = scheduleSession(tasks, config: const SchedulerConfig(burners: 4));
      final b = r.tasks.where((s) => s.kind == 'burner').toList();
      for (final s in b) {
        // at the instant s starts, at most 4 burner tasks run and each on its own burner
        final running = b.where((o) => o.startMin <= s.startMin && s.startMin < o.endMin).toList();
        expect(running.length, lessThanOrEqualTo(4));
        expect(running.map((o) => o.resource).toSet().length, running.length);
      }
      expect(b.map((s) => s.resource).every((r) => r!.startsWith('burner')), isTrue);
    });

    test('she never gets burner or oven work, even when it says her', () {
      final r = scheduleSession([
        ...dish('a', [t('o', who: 'her', kind: 'oven', min: 20), t('b', who: 'her', kind: 'burner', min: 20), t('c', who: 'her')]),
      ]);
      for (final s in r.tasks.where((s) => s.kind == 'oven' || s.kind == 'burner')) {
        expect(s.who, 'him');
      }
      expect(by(r, 'a:c').who, 'her');
    });

    test('oven task needs him only for the first 5 min; hands work can overlap', () {
      final r = scheduleSession([
        ...dish('a', [t('roast', who: 'him', kind: 'oven', min: 40, title: 'Roast the chicken')]),
        ...dish('b', [t('chop', who: 'him', min: 20)]),
      ]);
      expect(r.attention['a:roast'], 5);
      // chop runs while the roast is in the oven (oven first by priority, then him free after 5).
      expect(by(r, 'b:chop').startMin, lessThan(by(r, 'a:roast').endMin));
    });

    test('attention words keep him on the task for its whole length', () {
      final r = scheduleSession(dish('a', [t('s', who: 'him', kind: 'burner', min: 12, title: 'Sear the steaks')]));
      expect(r.attention['a:s'], 12);
    });

    test('maxWaitMin is honored even when him is busy with other work', () {
      final tasks = <SessionTask>[
        ...dish('main', [
          t('mix', who: 'him', min: 10),
          t('rest', kind: 'passive', min: 20, deps: ['mix']),
          t('cook', who: 'him', kind: 'oven', min: 30, deps: ['rest'], wait: 3),
        ]),
        for (var i = 0; i < 8; i++) ...dish('x$i', [t('chop', who: 'him', min: 15)]),
      ];
      final r = scheduleSession(tasks);
      expect(r.maxWaitViolations, isEmpty);
      expect(by(r, 'main:cook').startMin - by(r, 'main:rest').endMin, lessThanOrEqualTo(3));
    });

    test('critical path goes first: the long chain starts before short loose work', () {
      final r = scheduleSession([
        ...dish('long', [t('l1', who: 'him', min: 10), t('l2', kind: 'passive', min: 90, deps: ['l1'])]),
        ...dish('short', [t('s1', who: 'him', min: 10)]),
      ]);
      expect(by(r, 'long:l1').startMin, lessThan(by(r, 'short:s1').startMin));
    });

    test('either-tasks prefer her and spill to him when she is busy', () {
      final r = scheduleSession(dish('a', [t('a1', min: 20), t('a2', min: 20)]));
      expect({by(r, 'a:a1').who, by(r, 'a:a2').who}, {'her', 'him'});
    });

    test('makespan, busy and idle add up', () {
      final r = scheduleSession(dish('a', [t('a1', who: 'her', min: 30)]));
      expect(r.makespan, 60);
      expect(r.busyMin['her'], 60);
      expect(r.idleMin['her'], 0);
      expect(r.idleMin['him'], 30);
      expect(r.overrunMin(50), 10);
      expect(r.overrunMin(210), 0);
    });

    test('deterministic: same output twice and for shuffled input', () {
      final tasks = <SessionTask>[
        for (var d = 0; d < 5; d++)
          ...dish('d$d', [
            t('a', min: 7 + d),
            t('b', who: 'him', kind: 'burner', min: 15, deps: ['a'], title: 'Simmer'),
            t('c', kind: 'passive', min: 20, deps: ['a']),
            t('e', who: 'him', kind: 'oven', min: 20 + d, deps: ['c']),
          ]),
      ];
      String run(List<SessionTask> l) => jsonEncode(scheduleSession(l).tasks.map((e) => e.toJson()).toList());
      final first = run(tasks);
      expect(run(tasks), first);
      expect(run(tasks.reversed.toList()), first);
    });

    test('empty input is just the shop walk', () {
      final r = scheduleSession(const []);
      expect(r.tasks.length, 2);
      expect(r.makespan, 30);
    });
  });
}
