// Round 3: the auto-plan over 8 consecutive weeks (history carried in the database), three starting seeds.
// Run: bash tool/check.sh test test/round3/r3_autoplan_test.dart
@Timeout(Duration(minutes: 12))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/fridge_life.dart';
import '../scenarios/harness.dart';

final w = World();

void main() {
  setUpAll(() => w.init(clock: DateTime(2026, 12, 17)));
  tearDownAll(() => w.close());

  for (final base in [11, 40, 77]) {
    test('8 consecutive auto weeks, seed base $base', () async {
      await w.reset();
      final start = DateTime(2026, 12, 18);
      final byWeek = <int, Map<DateTime, String>>{};
      final problems = <String>[];
      for (var k = 0; k < 8; k++) {
        final fri = DateTime(start.year, start.month, start.day + 7 * k);
        planClock = () => DateTime(fri.year, fri.month, fri.day - 1);
        final draft = await draftWeek(w.db, fri, seed: base + k, today: DateTime(fri.year, fri.month, fri.day - 1));
        final dinners = <DateTime, String>{};
        for (final c in draft) {
          await w.db.into(w.db.planEntries).insert(c.copyWith(id: Value(newId())));
          if (c.slot.value == 'dinner' && c.dishId.value != null) dinners[dateOnly(c.day.value)] = c.dishId.value!;
        }
        byWeek[k] = dinners;
        final label = 'week ${DateFormat('d MMM').format(fri)}';
        if (dinners.length != 7) problems.add('$label: ${dinners.length} dinners');
        var chicken = 0, red = 0, sea = 0;
        for (final e in dinners.entries) {
          final d = w.dishes[e.value]!;
          switch ((d.proteinType ?? '').toLowerCase()) {
            case 'chicken':
              chicken++;
            case 'beef' || 'lamb':
              red++;
            case 'fish' || 'shrimp' || 'seafood':
              sea++;
          }
          if (!fridgeLifeOk(d, e.key, fri)) problems.add('$label: ${d.name} (fridge only) on ${DateFormat('EEE').format(e.key)}');
          if (d.status == 'rejected' || d.status == 'retired') problems.add('$label: ${d.name} has status ${d.status}');
        }
        if (chicken != 3 || red != 2 || sea != 2) problems.add('$label: rhythm chicken $chicken red $red seafood $sea (${dinners.entries.map((e) => '${DateFormat('E').format(e.key)}:${(w.dishes[e.value]!.proteinType)}').join(' ')})');
        if (dinners.values.toSet().length != dinners.length) problems.add('$label: a dish twice in the week');
        if (k > 0) {
          final prev = byWeek[k - 1]!.values.toSet();
          final rep = dinners.values.where(prev.contains).toList();
          if (rep.isNotEmpty) problems.add('$label: repeats last week: ${rep.map((i) => w.dishes[i]!.name).join(', ')}');
        }
      }
      planClock = today;
      expect(problems, isEmpty, reason: problems.take(14).join('\n'));
    });
  }
}
