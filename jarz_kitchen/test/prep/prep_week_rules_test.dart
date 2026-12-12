import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';

import '../mise/fixtures.dart';
import 'session_fit_test.dart' show comp, need, week;

void main() {
  group('long passive rests do not count as session time', () {
    final pickle = MiseComponent(
      id: 'cmp-pickled-turnips',
      name: 'Pink pickled turnips',
      role: 'pickle',
      keepsDays: 21,
      yieldQty: 500,
      yieldUnit: 'g',
      prep: const ComponentPrep(activeMin: 15, passiveMin: 4320, resource: 'hands', who: 'her'),
    );

    test('a Friday with a 3-day pickle is bound by the hands-on work, not the rest', () {
      final comps = {
        'cmp-pickled-turnips': pickle,
        for (final id in ['chimi', 'toum', 'tahini']) id: comp(id, keeps: 7, active: 12),
        'bulgogi': comp('bulgogi', keeps: 3, freezable: true, role: 'marinade', active: 8),
      };
      final needs = [
        need('cmp-pickled-turnips', 3, 150),
        for (final id in ['chimi', 'toum', 'tahini']) need(id, 1, 100),
        need('bulgogi', 1, 269),
        need('bulgogi', 4, 269),
      ];
      final fit = fitPrepList(weekStart: fri, needs: needs, components: comps, planned: week());
      final r = fit.results['friday']!;
      // the pickle task is there, ticks like any other, and shows it rests beyond the session
      final rest = r.tasks.where((t) => t.key.endsWith('~rest') && t.key.contains('pickled-turnips')).single;
      expect(rest.after, isTrue);
      expect(rest.endMin - rest.startMin, 4320);
      expect(continuesAfterSession(rest), isTrue);
      // the session ends with the last hands-on / attention step: inside 17:00-20:30
      expect(r.makespan, lessThanOrEqualTo(fridayWindowMin));
      expect(r.makespan, lessThan(300));
      expect(r.overrunMin(fridayWindowMin), 0);
      final handsEnd = r.tasks.where((t) => !t.after).fold<int>(0, (m, t) => t.endMin > m ? t.endMin : m);
      expect(r.makespan, handsEnd);
      expect(sessionLengthMin(r.tasks), r.makespan);
      // finish clock stays before 20:30 when the session starts at 17:00
      final finish = DateTime(2026, 12, 4, 17).add(Duration(minutes: r.makespan));
      expect(finish.isAfter(DateTime(2026, 12, 4, 20, 30)), isFalse);
      // labelling does not wait for the rest
      final labels = r.tasks.firstWhere((t) => t.key == 'component:cmp-labels');
      expect(labels.endMin, lessThanOrEqualTo(r.makespan));
    });

    test('a wait someone depends on still counts (oven and simmer are inside the session)', () {
      final r = scheduleSession(const [
        SessionTask('d', PrepTask(id: 'brine', title: 'Brine', kind: 'passive', minutes: 90)),
        SessionTask('d', PrepTask(id: 'cook', title: 'Roast', kind: 'oven', minutes: 40, dependsOn: ['brine'])),
        SessionTask('d', PrepTask(id: 'soak', title: 'Marinate overnight', kind: 'passive', minutes: 4320)),
      ], config: const SchedulerConfig(shopWalkMin: 0));
      expect(r.tasks.firstWhere((t) => t.key == 'd:brine').after, isFalse);
      expect(r.tasks.firstWhere((t) => t.key == 'd:soak').after, isTrue);
      expect(r.makespan, 130);
    });

    test('older saved timelines: a passive wait of 4 h or more is treated as continuing after the session', () {
      const old = ScheduledTask(key: 'component:cmp-x~rest', dishId: 'component', title: 'Rest', who: 'her', kind: 'passive', startMin: 40, endMin: 4360);
      const hands = ScheduledTask(key: 'a:b', dishId: 'a', title: 'B', who: 'her', kind: 'hands', startMin: 0, endMin: 100);
      expect(sessionLengthMin([old, hands]), 100);
    });
  });

  group('one batch per component across the week (real seed)', () {
    final comps = <String, MiseComponent>{
      for (final c in (jsonDecode(File('assets/seed/components.json').readAsStringSync()) as List).whereType<Map>())
        c['id'] as String: MiseComponent(
          id: c['id'] as String,
          name: c['name'] as String,
          nameAr: c['nameAr'] as String?,
          role: c['role'] as String? ?? 'sauce',
          keepsDays: (c['keepsDays'] as num?)?.toInt(),
          freezable: c['freezable'] as bool? ?? false,
          freezerDays: (c['freezerDays'] as num?)?.toInt(),
          yieldQty: (c['yieldQty'] as num?)?.toDouble(),
          yieldUnit: c['yieldUnit'] as String?,
          prep: ComponentPrep.fromJson(Map<String, dynamic>.from((c['prep'] as Map?) ?? const {})),
        ),
    };
    final dishes = (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).whereType<Map>().toList();

    test('every component needed on Fri, Sun and Wed is made once on Friday (frozen portion when needed)', () {
      expect(comps.length, greaterThan(50));
      var checked = 0;
      for (final c in comps.values) {
        final users = [
          for (final d in dishes)
            for (final r in (d['components'] as List? ?? const []).whereType<Map>())
              if (r['componentId'] == c.id) (d['id'] as String, (r['qty'] as num?)?.toDouble() ?? c.yieldQty ?? 100.0),
        ];
        if (users.isEmpty) continue;
        final needs = [
          for (var i = 0; i < 3; i++)
            MiseNeed(
              componentId: c.id,
              day: dayAt(const [0, 2, 5][i]),
              qty: users[i % users.length].$2,
              unit: c.yieldUnit,
              dishId: users[i % users.length].$1,
              dishName: users[i % users.length].$1,
            ),
        ];
        final l = buildPrepList(weekStart: fri, needs: needs, components: comps);
        // an at-thaw marinade is mixed on the cook day: no prep task, not a "second batch"
        final own = l.batches.where((b) => b.componentId == c.id && !b.atThaw).toList();
        checked++;
        if (own.isEmpty) {
          if (l.batches.any((b) => b.componentId == c.id && b.atThaw)) continue; // all mixed on the cook day
          expect(l.flags.where((f) => f.componentId == c.id), isNotEmpty, reason: c.id);
          continue;
        }
        if (c.freezable || isRawComponent(c)) {
          // cooked / mixed once on Friday; later use days come from a frozen portion of the same session
          expect(own.map((b) => b.session).toSet(), {'friday'}, reason: '${c.id} (keeps ${c.fridgeDays} d, freezable)');
          expect(own.where((b) => !b.frozen).length, lessThanOrEqualTo(1), reason: c.id);
          expect(own.where((b) => b.frozen).length, lessThanOrEqualTo(1), reason: c.id);
        } else {
          // shelf life forces a later batch: it is the mid-week one (Saturday only when mid-week cannot
          // reach the need), and it says why
          expect(own.first.session, 'friday', reason: c.id);
          expect(own.first.why, isNull, reason: c.id);
          for (final b in own.skip(1)) {
            expect(b.why, isNotNull, reason: '${c.id} second batch needs a reason');
            if (c.fridgeDays >= 2) expect(b.session, 'midweek', reason: '${c.id} (keeps ${c.fridgeDays} d)');
          }
          expect(own.length, lessThanOrEqualTo(c.fridgeDays >= 2 ? 2 : 3), reason: c.id);
        }
      }
      expect(checked, greaterThan(40));
    });

    test('shawarma chicken (cooked protein, keeps 3 d, freezable) is made once on Friday for Fri, Sun and Wed', () {
      final c = comps['cmp-shawarma-chicken']!;
      expect(c.freezable, isTrue);
      final l = buildPrepList(
        weekStart: fri,
        needs: [for (final d in const [0, 2, 5]) MiseNeed(componentId: c.id, day: dayAt(d), qty: 300, unit: 'g', dishName: 'Shawarma')],
        components: {c.id: c},
      );
      expect(l.batches.map((b) => b.session).toSet(), {'friday'});
      expect(l.batches.map((b) => b.key).toSet(), {'${c.id}@friday', '${c.id}@friday~frozen'});
      expect(l.batches.firstWhere((b) => b.frozen).firstNeedDay, 5);
      // still no Saturday / Tuesday batch with Friday's batch ticked into stock
      final stock = [
        for (final b in l.batches) StockBatch(id: b.key, componentId: b.componentId, qtyLeft: b.qty, useBy: b.useBy, location: b.location),
      ];
      final later = buildPrepList(
        weekStart: fri,
        needs: [for (final d in const [0, 2, 5]) MiseNeed(componentId: c.id, day: dayAt(d), qty: 300, unit: 'g', dishName: 'Shawarma')],
        components: {c.id: c},
        stock: stock,
      );
      expect(later.batches, isEmpty);
    });
  });
}
