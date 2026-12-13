// R2-U7: Sprint 02 starts by itself when Sprint 01 has ended.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/coach/sprint_repository.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.people).insert(PeopleCompanion.insert(id: 'him', name: 'Him', startKg: const Value(148)));
    await db.into(db.people).insert(PeopleCompanion.insert(id: 'her', name: 'Her', startKg: const Value(74)));
  });
  tearDown(() => db.close());

  test('nothing starts while Sprint 01 is running, including its last day', () async {
    expect(await autoStartNextSprint(db, DateTime(2026, 12, 15)), isNull);
    expect((await loadSprints(db)).length, 1);
  });

  test('on 16 Dec Sprint 02 starts: start 16 Dec, goals from the latest weigh-in (him -13, her -3 from start weight)', () async {
    await db.into(db.weighIns).insert(WeighInsCompanion.insert(id: 'w1', person: 'him', day: DateTime(2026, 12, 14), kg: 146.5));
    final s = await autoStartNextSprint(db, DateTime(2026, 12, 16));
    expect(s, isNotNull);
    expect(s!.name, 'Sprint 02');
    expect(s.start, DateTime(2026, 12, 16));
    expect(s.goalHimKg, 133.5);
    expect(s.goalHerKg, 71.0);
    final all = await loadSprints(db);
    expect(all.map((x) => x.id), ['s01', 's02']);
    // the card logic now sees a running sprint: no "ended" review card, no "start next"
    expect(sprintTodayCard(DateTime(2026, 12, 22), all).kind, SprintCardKind.none);
    // a second call (second phone, resume) adds nothing
    expect(await autoStartNextSprint(db, DateTime(2026, 12, 22)), isNull);
    expect((await loadSprints(db)).length, 2);
  });
}
