// The stocked example week (every dinner a commissary bag), real seed: what the freshness sessions make and what Today says.
@Timeout(Duration(minutes: 8))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/commissary/commissary_repository.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import '../scenarios/harness.dart';

const _dinners = <int, String>{
  8: 'dish-a5',
  9: 'dish-c-short-ribs',
  10: 'dish-c-seabass-herb-butter',
  11: 'dish-a3',
  12: 'dish-scout-kofta-el-hati',
  13: 'dish-a4',
  14: 'dish-c-moroccan-chicken-chickpea',
};

void main() {
  final w = World();
  final week = DateTime(2027, 1, 8);
  setUpAll(() => w.init(clock: DateTime(2027, 1, 7)));
  tearDownAll(() => w.close());

  late Map<String, BuiltSession> built;
  late PrepRepository repo;
  setUpAll(() async {
    await w.reset();
    for (final e in _dinners.entries) {
      await w.entry(DateTime(2027, 1, e.key), 'dinner', e.value);
      await CommissaryRepository(w.db).packDishBag(w.dishes[e.value]!, packedOn: DateTime(2027, 1, 1));
    }
    for (var d = 8; d <= 14; d++) {
      await w.entry(DateTime(2027, 1, d), 'breakfast', d.isEven ? 'dish-bf-halloumi-sogo' : 'dish-bf-quraish-spiced-beef');
    }
    await FreezerRepository(w.db).reconcileWithPlan(today: DateTime(2027, 1, 7));
    repo = PrepRepository(w.db, clock: () => DateTime(2027, 1, 8));
    built = {
      for (final k in sessionKinds) k: await repo.buildAndSave(weekStart: week, kind: k, reminders: false, now: DateTime(2027, 1, 7)),
    };
  });

  test('every dinner is stocked and the sessions are freshness sessions', () async {
    expect(await repo.stockedDishIdsForWeek(week), _dinners.values.toSet());
    for (final k in const ['friday', 'midweek']) {
      final snap = MiseSnapshot.decode(await _snap(w, built[k]!));
      expect(snap.freshness, isTrue, reason: k);
    }
  });

  test('no marinade, rub or paste is made for a protein that is already in its bag; no broth for stocked braises', () {
    final keys = [for (final b in built.values) ...b.result.tasks.map((t) => t.key)];
    for (final id in const ['shish-tawook-marinade', 'peri-peri-paste', 'ras-el-hanout-rub', 'kebab-spice', 'bone-broth']) {
      expect(keys.where((k) => k.contains(id)), isEmpty, reason: '$id must not be made: it is already in the bag');
    }
    // the sauces, kits and pickles of the week are still made
    expect(keys.any((k) => k.contains('greens-kit')), isTrue);
    expect(keys.any((k) => k.contains('pickled-turnips')), isTrue);
    expect(keys.any((k) => k.contains('garlic-yogurt')), isTrue);
  });

  test('Friday carries the thaw wave, no stray "Make ... (freeze)" and no over-the-window warning; Tuesday stays short', () {
    final fri = built['friday']!.result.tasks;
    expect(fri.any((t) => t.key == 'session:thaw-wave'), isTrue);
    expect(fri.any((t) => RegExp(r'\(freeze\)').hasMatch(t.title) && t.title.contains('marinade')), isFalse);
    for (final k in const ['friday', 'midweek']) {
      expect(overrunMinOf(k, summarizeSession(built[k]!.result.tasks), freshness: true), 0, reason: '$k: a guide, never a red warning');
    }
    // honest estimate: the long passive jobs are not in the hands-on total, and Tuesday is about an hour
    expect(summarizeSession(built['midweek']!.result.tasks).handsMin, lessThanOrEqualTo(75));
    expect(summarizeSession(fri).makespanMin, lessThan(240));
  });

  test('a job a session that is not done yet will make is "planned", a ticked or unscheduled one is not', () async {
    final sat = DateTime(2027, 1, 9);
    final planned = await repo.scheduledBatchDays(sat, now: DateTime(2027, 1, 8));
    expect(planned.keys, contains('cmp-shatta'));
    expect(planned.keys, contains('cmp-baladi-dressing'));
    expect(planned['cmp-shatta']!.isAfter(sat), isFalse);
    // after the session is ticked the jars exist: nothing is planned any more
    final fri = built['friday']!;
    for (final t in fri.result.tasks) {
      await repo.setDone(fri.row, t.key, true);
    }
    final after = await repo.scheduledBatchDays(sat, now: DateTime(2027, 1, 8));
    expect(after.keys, isNot(contains('cmp-shatta')));
  });

  testWidgets('pull line: planned later is neutral, nothing planned stays red', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    const item = PullItem(componentId: 'cmp-shatta', text: 'Shatta');
    final later = pullStockLine(ctx, item, null, need: PullNeed.plannedLater, plannedOn: DateTime(2027, 1, 9))!;
    expect(later.missing, isFalse);
    expect(later.text, contains('Planned'));
    expect(pullStockLine(ctx, item, null, need: PullNeed.fromPrep)!.missing, isTrue);
  });
}

Future<String?> _snap(World w, BuiltSession b) async {
  final row = await (w.db.select(w.db.settings)..where((t) => t.key.equals(miseSettingKey(b.row.id)))).getSingleOrNull();
  return row?.value;
}
