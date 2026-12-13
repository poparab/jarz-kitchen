import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/coach/sprint_repository.dart';
import 'package:jarz_kitchen/features/today/sprint_today_card.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final s01 = defaultSprintList.single;

  group('sprint list', () {
    test('missing, empty or broken value gives Sprint 01 defaults', () {
      for (final raw in [null, '', '   ', 'not json', '{}', '[]', '[{"id":"x"}]']) {
        final l = parseSprintList(raw);
        expect(l.single.id, 's01', reason: '$raw');
      }
      expect(s01.start, DateTime(2026, 9, 15));
      expect(s01.end, DateTime(2026, 12, 15));
      expect(s01.goalHimKg, 135);
      expect(s01.goalHerKg, 69);
    });

    test('parses the documented JSON and round-trips, sorted by start', () {
      const raw = '[{"id":"s02","name":"Sprint 02","start":"2026-12-16","end":"2027-03-16","goals":{"him":{"kg":128.5},"her":{}},"notes":"n"},'
          '{"id":"s01","name":"Sprint 01","start":"2026-09-15","end":"2026-12-15","goals":{"him":{"kg":135},"her":{"kg":69}},"notes":""}]';
      final l = parseSprintList(raw);
      expect(l.map((s) => s.id), ['s01', 's02']);
      expect(l[1].goalHimKg, 128.5);
      expect(l[1].goalHerKg, isNull);
      expect(l[1].notes, 'n');
      expect(parseSprintList(encodeSprintList(l)).map((s) => s.toJson().toString()), l.map((s) => s.toJson().toString()));
    });

    test('sprint.* is a shared setting and is saved through the settings mirror', () async {
      expect(isSharedSettingKey('sprint.list'), isTrue);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      expect((await loadSprints(db)).single.id, 's01');
      await addSprint(db, nextSprintDefaults(s01, [s01]));
      final l = await loadSprints(db);
      expect(l.map((s) => s.id), ['s01', 's02']);
      final mirror = await (db.select(db.coachNotes)..where((t) => t.id.equals('setting:sprint.list'))).getSingle();
      expect(mirror.kind, sharedSettingKind);
    });

    test('status', () {
      expect(sprintStatus(s01, DateTime(2026, 9, 14)), SprintStatus.next);
      expect(sprintStatus(s01, DateTime(2026, 9, 15)), SprintStatus.current);
      expect(sprintStatus(s01, DateTime(2026, 12, 15, 23)), SprintStatus.current);
      expect(sprintStatus(s01, DateTime(2026, 12, 16)), SprintStatus.ended);
    });
  });

  test('next sprint defaults: name, dates, goals from latest weight', () {
    final d = nextSprintDefaults(s01, [s01], latestHimKg: 142.4, latestHerKg: 71.5);
    expect(d.name, 'Sprint 02');
    expect(d.id, 's02');
    expect(d.start, DateTime(2026, 12, 16));
    expect(d.end, DateTime(2026, 12, 16).add(const Duration(days: 90)));
    expect(d.goalHimKg, 129.4);
    expect(d.goalHerKg, 68.5);
    final none = nextSprintDefaults(s01, [s01]);
    expect(none.goalHimKg, 135); // no weigh-in, no profile: previous sprint's goal
    expect(none.goalHerKg, 69);
    final profile = nextSprintDefaults(s01, [s01], startHimKg: 148, startHerKg: 74);
    expect(profile.goalHimKg, 135);
    expect(profile.goalHerKg, 71);
    final noGoalPrev = Sprint(id: 's09', name: 'Sprint 09', start: DateTime(2026, 1, 1), end: DateTime(2026, 4, 1));
    expect(nextSprintDefaults(noGoalPrev, [noGoalPrev], latestHerKg: 70).goalHerKg, 67);
    expect(nextSprintDefaults(d, [s01, d]).name, 'Sprint 03');
  });

  group('Today card window', () {
    SprintCardKind kind(DateTime now, [List<Sprint>? l]) => sprintTodayCard(now, l ?? [s01]).kind;
    test('shows from 3 days before the end until 7 days after', () {
      expect(kind(DateTime(2026, 12, 11)), SprintCardKind.none); // 4 days before, sprint running
      expect(kind(DateTime(2026, 12, 12)), SprintCardKind.ending);
      expect(kind(DateTime(2026, 12, 15)), SprintCardKind.ending);
      expect(kind(DateTime(2026, 12, 22)), SprintCardKind.ending);
      expect(kind(DateTime(2026, 12, 23)), SprintCardKind.startNext);
    });
    test('R3-B7: the review card stays 7 days after the end even when Sprint 02 has started; then it is gone', () {
      final s02 = nextSprintDefaults(s01, [s01]);
      expect(kind(DateTime(2026, 12, 16), [s01, s02]), SprintCardKind.ending);
      expect(sprintTodayCard(DateTime(2026, 12, 22), [s01, s02]).sprint!.id, 's01');
      expect(kind(DateTime(2026, 12, 23), [s01, s02]), SprintCardKind.none); // 8 days after, Sprint 02 running
      expect(kind(DateTime(2027, 4, 1), [s01, s02]), SprintCardKind.startNext);
    });
    test('R3-B7: a dismissed review card is gone', () {
      final s02 = nextSprintDefaults(s01, [s01]);
      expect(sprintTodayCard(DateTime(2026, 12, 16), [s01, s02], dismissed: {'s01'}).kind, SprintCardKind.none);
    });

    testWidgets('widget: ending card, start card, nothing', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      Future<void> show(DateTime now) async {
        await t.pumpWidget(ProviderScope(
          overrides: [dbProvider.overrideWithValue(db)],
          child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: SprintTodayCard(now: now))),
        ));
        await t.pump(const Duration(milliseconds: 100));
      }

      await show(DateTime(2026, 12, 13));
      expect(find.textContaining('Sprint 01 ends'), findsOneWidget);
      expect(find.textContaining('see your review'), findsOneWidget);
      await show(DateTime(2026, 12, 20));
      expect(find.textContaining('Sprint 01 ended'), findsOneWidget);
      await show(DateTime(2027, 1, 5));
      expect(find.text('Start your next sprint'), findsOneWidget);
      await show(DateTime(2026, 10, 5));
      expect(find.byType(Card), findsNothing);
      // R3-B7: closing the card hides it
      await show(DateTime(2026, 12, 16));
      expect(find.textContaining('Sprint 01 ended'), findsOneWidget);
      await t.tap(find.byIcon(Icons.close));
      await t.pump(const Duration(milliseconds: 200));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Sprint 01 ended'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 100));
      await db.close();
    });
  });
}
