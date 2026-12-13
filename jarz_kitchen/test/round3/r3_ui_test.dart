// Round 3 UI audit follow-ups on the real engine (R3-U1, U3, U4).
// Run: bash tool/check.sh test test/round3/r3_ui_test.dart
@Timeout(Duration(minutes: 10))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';
import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => addDays(fri, i);

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  group('R3-U4 Tuesday session after a plan edit', () {
    for (final seed in [3, 7, 11]) {
      test('seed $seed: replacing Thursday\'s dinner after Friday prep keeps the Tuesday cap and the banner matches the list', () async {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final repo = PrepRepository(w.db);
        final before = await w.buildAll(fri);
        for (final t in before['friday']!.result.tasks) {
          await repo.setDone(before['friday']!.row, t.key, true);
        }
        await PlanRepository(w.db).setSlot(day(6), 'dinner', 'dish-lib-main-093');
        final mid = await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: day(1));
        final list = await repo.computePrepList(fri);
        final planned = await repo.plannedForWeek(fri);
        final cap = midweekCapFor(planned, day(4));
        final hands = mid.result.tasks.where((t) => t.kind == 'hands').fold<int>(0, (a, t) => a + (t.endMin - t.startMin));
        final summary = summarizeHands(mid.result.tasks);
        expect(summary, lessThanOrEqualTo(cap + 15), reason: 'Tuesday hands-on $summary min (hands rows $hands) over the cap $cap; moved: ${list.moved.map((m) => '${m.name}->${m.to}').join(', ')}; hints: ${list.hints.keys}');
        // every batch the banner says moved is not in the Tuesday list any more
        final tueKeys = {for (final t in mid.result.tasks) t.key};
        for (final m in list.moved.where((m) => m.from == 'midweek')) {
          final inTue = list.forSession('midweek').where((b) => b.name == m.name && tueKeys.contains(b.taskKey));
          expect(inTue, isEmpty, reason: '"${m.name}" is said to move from midweek to ${m.to} but is still in the Tuesday list');
        }
      });
    }
  });
}

int summarizeHands(List<ScheduledTask> tasks) => tasks.fold<int>(0, (m, t) => m + attentionOf(t));
