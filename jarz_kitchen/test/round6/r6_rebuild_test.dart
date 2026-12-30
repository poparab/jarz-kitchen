// Round 6, R5-U1 / R5-U2: a rebuild re-fits the whole week, and the "Plan changed, rebuild?" chip clears afterwards.
@Timeout(Duration(minutes: 10))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';

import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);

/// Every batch job of the fitted week is in exactly one saved session, and no saved job is outside the plan.
Future<List<String>> jobsNotInOneSession(PrepRepository repo, DateTime friday) async {
  final list = await repo.computePrepList(friday);
  final mi = await repo.midweekIndex();
  final byKey = <String, List<String>>{};
  for (final k in sessionKinds) {
    final row = await repo.sessionFor(sessionDayOf(friday, k, mi), k);
    if (row == null) continue;
    for (final t in decodeList(row.timelineJson, ScheduledTask.fromJson)) {
      if (batchKeyOfTask(t.key) != null) (byKey[t.key] ??= []).add(k);
    }
  }
  final bad = <String>[];
  final expected = <String>{};
  for (final b in list.batches) {
    if (b.atThaw) continue;
    expected.add(b.taskKey);
    final where = byKey[b.taskKey] ?? const <String>[];
    if (where.length == 1) continue;
    // a freezer part is shown inside its fridge batch's task
    if (b.frozen && where.isEmpty && list.batches.any((o) => !o.frozen && o.componentId == b.componentId && o.session == b.session)) continue;
    bad.add('${b.name} (${b.session}) is in ${where.isEmpty ? 'no session' : where.join(' and ')}');
  }
  for (final e in byKey.entries) {
    if (e.value.length > 1) bad.add('${e.key} is listed in ${e.value.join(' and ')}');
    if (!expected.contains(e.key) && !e.key.contains('~frozen') && !e.key.endsWith(topUpSuffix)) bad.add('${e.key} (in ${e.value.join(', ')}) is not in the plan');
  }
  return bad;
}

/// Changes the plan after the week was built: other dishes on three nights.
Future<void> editPlan(DateTime friday, int seed) async {
  final plan = PlanRepository(w.db);
  final dins = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get()
    ..sort((a, b) => a.day.compareTo(b.day));
  final used = {for (final d in dins) d.dishId};
  final fresh = [
    for (final d in w.dishes.values)
      if (d.mealType == 'dinner' && d.status == 'active' && !used.contains(d.id) && decodeList(d.componentsJson, DishComponentRef.fromJson).length >= 2) d
  ]..sort((a, b) => a.id.compareTo(b.id));
  for (var i = 0; i < 3 && i < dins.length - 1; i++) {
    await plan.setSlot(dins[i + 1].day, 'dinner', fresh[(seed * 3 + i) % fresh.length].id);
  }
}

void main() {
  setUpAll(() => w.init(clock: DateTime(2026, 12, 17, 18)));
  tearDownAll(() => w.close());

  test('R5-U1: rebuilding Friday after a plan edit also rebuilds Saturday and mid-week (job_in_exactly_one_session_after_rebuild)', () async {
    final repo = PrepRepository(w.db);
    final before = addDays(fri, -1);
    var sawStale = false;
    for (var seed = 1; seed <= 6; seed++) {
      await w.reset();
      await w.autoWeek(fri, seed);
      await w.buildAll(fri, now: before);
      expect(await jobsNotInOneSession(repo, fri), isEmpty, reason: 'seed $seed: fresh build');
      await editPlan(fri, seed);
      // rebuild Friday only (what the Prep screen's button does)
      await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: before);
      final bad = await jobsNotInOneSession(repo, fri);
      expect(bad, isEmpty, reason: 'seed $seed after a plan edit and a Friday rebuild:\n${bad.join('\n')}');
      sawStale = true;
    }
    expect(sawStale, isTrue);
  });

  test('R5-U1: the later sessions keep their ticks through the cascade', () async {
    final repo = PrepRepository(w.db);
    final before = addDays(fri, -1);
    // the first week whose Saturday session holds a real job (with few house sauces some weeks have none)
    late BuiltSession sat;
    for (var seed = 0; ; seed++) {
      expect(seed, lessThan(20), reason: 'no drafted week gives Saturday a job');
      await w.reset();
      await w.autoWeek(fri, seed);
      sat = (await w.buildAll(fri, now: before))['saturday']!;
      if (sat.result.tasks.any((t) => !t.key.startsWith('session:'))) break;
    }
    final first = sat.result.tasks.firstWhere((t) => !t.key.startsWith('session:'));
    await repo.setDone(sat.row, first.key, true);
    await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: before);
    final row = (await repo.sessionFor(sat.row.day, 'saturday'))!;
    expect(decodeDone(row.doneJson)[first.key], isTrue, reason: 'the Saturday tick survived the cascade');
  });

  test('R5-U1: a session that is already past is not rebuilt by the cascade', () async {
    final repo = PrepRepository(w.db);
    await w.reset();
    await w.autoWeek(fri, 2);
    final built = await w.buildAll(fri, now: addDays(fri, -1));
    final stamp = built['saturday']!.row.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // today is Sunday: Saturday is gone
    await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: addDays(fri, 2));
    final row = (await repo.sessionFor(built['saturday']!.row.day, 'saturday'))!;
    expect(row.updatedAt, stamp);
  });

  test('R5-U2: "Plan changed, rebuild?" shows after an edit and clears after the rebuild', () async {
    final repo = PrepRepository(w.db);
    final before = addDays(fri, -1);
    await w.reset();
    await w.autoWeek(fri, 4);
    await w.buildAll(fri, now: before);
    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
    addTearDown(c.dispose);
    final sub = c.listen(prepPlanChangedProvider((fridayOfWeek: fri, kind: 'friday')), (_, __) {});
    addTearDown(sub.close);
    final key = (fridayOfWeek: fri, kind: 'friday');
    Future<bool> read() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return c.read(prepPlanChangedProvider(key).future);
    }

    expect(await read(), isFalse);
    await editPlan(fri, 4);
    expect(await read(), isTrue, reason: 'the plan changed');
    await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: before);
    expect(await read(), isFalse, reason: 'the rebuild saved the new fingerprint, no provider refresh by hand');
    for (final k in ['saturday', 'midweek']) {
      expect(await c.read(prepPlanChangedProvider((fridayOfWeek: fri, kind: k)).future), isFalse, reason: '$k was rebuilt with Friday');
    }
  });
}
