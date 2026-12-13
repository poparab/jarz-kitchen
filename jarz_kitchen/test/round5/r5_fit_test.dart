// Round 5: the carry fitter's choice when one job (a dish task) alone clears the overrun but two small jars would too.
@Timeout(Duration(minutes: 5))
library;

import 'package:flutter_test/flutter_test.dart';
import '../scenarios/harness.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';

final fri = DateTime(2026, 12, 18);

PlannedBatch jar(String id, int min) => PlannedBatch(
    key: '$id@midweek', componentId: id, name: 'Sauce $id', session: 'midweek', needQty: 100, qty: 100, unit: 'g', scale: 1, activeMin: min, useBy: DateTime(2026, 12, 30), firstNeedDay: 5, lastNeedDay: 6);

void main() {
  final w = World();
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('R5: the dish task that makes a dinner survives; small garnish jars go first', () {
    final jars = [for (final id in ['a', 'b', 'c', 'd', 'e']) jar(id, 6)];
    final list = PrepList(jars, const []);
    final task = SessionTask('dish-x', PrepTask(id: 'bag', title: 'Coat the chicken and bag it', who: 'him', when: 'friday', kind: 'hands', minutes: 22));
    final fit = fitCarry(kind: 'midweek', weekStart: fri, midweekIndex: 4, planned: const [], list: list, extra: [task], components: const {}, today: DateTime(2026, 12, 21));
    final kept = fit.extra.map((t) => t.task.title).toList();
    final hands = summarizeSession(scheduleWeekSession(kind: 'midweek', sessionDay: DateTime(2026, 12, 22), planned: const [], list: fit.list, extra: fit.extra).tasks).handsMin;
    // ignore: avoid_print
    print('kept dish tasks: $kept; jars kept: ${fit.list.forSession('midweek').length}; too much: ${fit.tooMuch.map((m) => '${m.name} ${m.minutes}').toList()}; hands $hands');
    expect(kept, contains('Coat the chicken and bag it'), reason: 'a dish task was dropped while ${fit.list.forSession('midweek').length} jars stayed; too much: ${fit.tooMuch.map((m) => m.name)}');
  });

  test('R5-B3: the coat task and its marinade jar are pinned; other jars go, never a jar whose consumer was dropped', () {
    final marinade = w.comps.values.firstWhere((c) => c.role == 'marinade').id;
    final jars = [jar(marinade, 6), for (final id in ['a', 'b', 'c', 'd', 'e']) jar(id, 6)];
    final list = PrepList(jars, const []);
    final coat = PrepTask(id: 'bag', title: 'Coat the chicken in the marinade and bag it', who: 'him', when: 'friday', kind: 'hands', minutes: 22);
    final planned = [PlannedDish(dishId: 'dish-x', name: 'X', slot: 'dinner', day: DateTime(2026, 12, 23), tasks: [coat], componentIds: [marinade])];
    final fit = fitCarry(kind: 'midweek', weekStart: fri, midweekIndex: 4, planned: planned, list: list, extra: [SessionTask('dish-x', coat)], components: w.comps, today: DateTime(2026, 12, 21));
    expect(fit.extra.map((t) => t.task.title), contains(coat.title));
    expect(fit.list.forSession('midweek').map((b) => b.componentId), contains(marinade), reason: 'the marinade jar of a kept coating job was dropped');
    expect(fit.tooMuch.map((m) => m.name), isNot(contains('Sauce $marinade')));
    expect(fit.tooMuch, isNotEmpty, reason: 'overflow is named, not hidden');
    // and the other way round: nothing is left over a cap that pinned work cannot fix
    final hands = summarizeSession(scheduleWeekSession(kind: 'midweek', sessionDay: DateTime(2026, 12, 22), planned: planned, list: fit.list, extra: fit.extra).tasks).handsMin;
    expect(hands, lessThanOrEqualTo(midweekCapFor(planned, DateTime(2026, 12, 22))));
  });
}
