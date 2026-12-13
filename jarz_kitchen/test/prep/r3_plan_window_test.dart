// R3-B4: "Plan changed, rebuild?" looks at the session's plan week [from, from+7) only: planning next week
// (or editing the Thursday before) does not mark this week's sessions as changed.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('fingerprint ignores the Thursday before and the next Friday, and sees every day of the week', () async {
    await w.reset();
    await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
    final repo = PrepRepository(w.db);
    final before = await repo.planFingerprint(fri);
    await w.entry(addDays(fri, 7), 'dinner', 'dish-b2'); // next Friday: planning next week
    await w.entry(addDays(fri, -1), 'dinner', 'dish-b2'); // the Thursday before
    expect(await repo.planFingerprint(fri), before, reason: 'entries outside [from, from+7) changed the fingerprint');
    await w.entry(addDays(fri, 6), 'snack', 'dish-b2'); // Thursday of this week: inside
    expect(await repo.planFingerprint(fri), isNot(before));
  });

  test('"Plan changed" provider stays false when next week is planned, and turns true for an edit in the week', () async {
    await w.reset();
    await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
    final repo = PrepRepository(w.db);
    await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: addDays(fri, -1));
    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
    addTearDown(c.dispose);
    final key = (fridayOfWeek: fri, kind: 'friday');
    expect(await c.read(prepPlanChangedProvider(key).future), isFalse);
    await w.entry(addDays(fri, 7), 'dinner', 'dish-b2');
    c.invalidate(prepPlanChangedProvider(key));
    expect(await c.read(prepPlanChangedProvider(key).future), isFalse, reason: 'planning next week marked this week "Plan changed"');
    await w.entry(addDays(fri, 5), 'dinner', 'dish-b2');
    c.invalidate(prepPlanChangedProvider(key));
    expect(await c.read(prepPlanChangedProvider(key).future), isTrue);
  });
}
