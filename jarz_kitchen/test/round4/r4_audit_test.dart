// Round 4 code audit (R4-B1..B8): each test goes through the real code path, not a hand-made summary.
// Run: bash tool/check.sh test test/round4/r4_audit_test.dart
@Timeout(Duration(minutes: 12))
library;

import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/features/coach/sprint_screen.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart' show PlannedDish;
import 'package:jarz_kitchen/features/prep/session_fit.dart';
import 'package:jarz_kitchen/features/today/mise_cards.dart' show showMidweekPrepCard;
import 'package:jarz_kitchen/features/today/today_logic.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import '../scenarios/harness.dart';
import '../w3/w3_helpers.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

FreezerBagsCompanion bagRow(String id, {DateTime? cookDay, String? dish, String protein = 'Chicken', bool buffer = false, String location = 'freezer', String status = 'frozen', DateTime? useBy, DateTime? packed}) =>
    FreezerBagsCompanion.insert(
        id: id,
        label: '$protein · $id',
        packedOn: packed ?? DateTime(2026, 12, 18),
        dishId: Value(dish),
        protein: Value(protein),
        cookDay: Value(cookDay),
        emergencyBuffer: Value(buffer),
        location: Value(location),
        status: Value(status),
        useBy: Value(useBy));

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  // a fresh database per test: a widget test leaves its queries in a finished fake-async zone, and the next test would wait on them
  setUp(() async {
    SerialQueue.resetAll(); // the global queues keep a finished test's tail, which never completes in this test's zone
    await w.init();
  });
  tearDown(() => w.close());
  quietDrift();

  // ------------------------------------------------------------------------------ R4-B1
  testWidgets('R4-B1: the new-sprint page opened by its address (empty stack) saves and leaves for the Coach page', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final router = GoRouter(initialLocation: '/coach/sprint-new', routes: [
      GoRoute(path: '/coach', builder: (_, __) => const Scaffold(body: Text('coach page'))),
      GoRoute(path: '/coach/sprint-new', builder: (_, __) => const SprintFormScreen()),
    ]);
    t.view.physicalSize = const Size(400, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(overrides: [dbProvider.overrideWithValue(db)], child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router)));
    await t.pumpAndSettle();
    expect(router.canPop(), isFalse);
    await t.tap(find.text('Start sprint'));
    for (var i = 0; i < 200 && find.text('coach page').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    expect(find.text('coach page'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  // ------------------------------------------------------------------------------ R4-B4
  test('R4-B4: the spare\'s original day reaches the other phone through the shared-settings mirror, and goes when the bag is used', () async {
    final a = AppDatabase.forTesting(NativeDatabase.memory());
    final b = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(a.close);
    addTearDown(b.close);
    final tue = DateTime(2026, 12, 22);
    final today = DateTime(2026, 12, 19);
    await a.into(a.freezerBags).insert(bagRow('b1', cookDay: tue, dish: 'd1'));
    await a.into(a.planEntries).insert(PlanEntriesCompanion.insert(id: 'e0', day: tue, slot: 'dinner', dishId: const Value('zzz')));
    // phone A: the dinner is gone from Tuesday: the bag becomes a spare and remembers Tuesday
    expect(await FreezerRepository(a).reconcileWithPlan(today: today), 1);
    expect((await FreezerRepository(a).byId('b1'))!.emergencyBuffer, isTrue);
    expect(isSharedSettingKey(spareFromKey('b1')), isTrue);
    // the sync: A's bag row and A's shared-setting rows reach B, B applies them
    Future<void> sync(AppDatabase from, AppDatabase to) async {
      for (final r in await from.select(from.freezerBags).get()) {
        await to.into(to.freezerBags).insertOnConflictUpdate(r);
      }
      for (final r in await from.select(from.coachNotes).get()) {
        await to.into(to.coachNotes).insertOnConflictUpdate(r);
      }
      await applySharedSettings(to);
    }

    await sync(a, b);
    expect(await getSetting(b, spareFromKey('b1')), isNotNull, reason: 'the other phone does not know where the spare came from');
    // phone B: the dinner comes back on Tuesday: B re-links the bag (it never made the spare itself)
    await b.into(b.planEntries).insert(PlanEntriesCompanion.insert(id: 'e1', day: tue, slot: 'dinner', dishId: const Value('d1')));
    expect(await FreezerRepository(b).reconcileWithPlan(today: today), 1);
    final onB = (await FreezerRepository(b).byId('b1'))!;
    expect((onB.emergencyBuffer, onB.cookDay), (false, tue));
    expect(await getSetting(b, spareFromKey('b1')), isNull, reason: 're-link cleans the key');
    // cleanup travels too: using the spare on A removes the key on B
    await FreezerRepository(a).markUsed('b1');
    expect(await getSetting(a, spareFromKey('b1')), isNull);
    await sync(a, b);
    expect(await getSetting(b, spareFromKey('b1')), isNull);
  });

  test('R4-B4: a key written before this round (local, old name) is still read', () async {
    final a = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(a.close);
    final tue = DateTime(2026, 12, 22);
    await a.into(a.freezerBags).insert(bagRow('b1', dish: 'd1', buffer: true));
    await setSetting(a, 'freezer.spareFrom.b1', tue.toIso8601String());
    await a.into(a.planEntries).insert(PlanEntriesCompanion.insert(id: 'e1', day: tue, slot: 'dinner', dishId: const Value('d1')));
    expect(await FreezerRepository(a).reconcileWithPlan(today: DateTime(2026, 12, 19)), 1);
    expect((await FreezerRepository(a).byId('b1'))!.cookDay, tue);
  });

  // ------------------------------------------------------------------------------ R4-B5
  test('R4-B5: every seeded dish that coats, kneads, threads or brines with a marinade or rub pins that jar to its session', () async {
    await w.reset();
    const ids = [
      'dish-a5', 'dish-a6', 'dish-b5', 'dish-scout-bulgogi', 'dish-scout-adana-kebab', 'dish-scout-kabab-koobideh',
      'dish-scout-kofta-el-hati', 'dish-scout-momo-yakitori', 'dish-scout-teba-shio', 'dish-a3', 'dish-b3'
    ];
    var i = 1;
    for (final id in ids) {
      expect(w.dishes.containsKey(id), isTrue, reason: id);
      await w.entry(day(1 + (i++ % 6)), 'dinner', id);
    }
    final planned = await PrepRepository(w.db).plannedForWeek(fri);
    final idx = consumerSessionIndex(planned, w.comps);
    for (final c in ['cmp-peri-peri-paste', 'cmp-kebab-spice', 'cmp-bulgogi-marinade', 'cmp-shichimi-mix', 'cmp-shish-tawook-marinade', 'cmp-joojeh-marinade']) {
      expect(idx[c], 0, reason: '$c is not pinned to Friday (${idx[c]})');
    }
    // and the fitted list keeps them on Friday
    final list = await PrepRepository(w.db).computePrepList(fri);
    for (final b in list.batches.where((b) => idx.containsKey(b.componentId) && !b.frozen && !b.atThaw)) {
      expect(sessionKinds.indexOf(b.session), lessThanOrEqualTo(idx[b.componentId]!), reason: '${b.name} made in ${b.session}');
    }
    // the guard is read from data: a made-up dish with a friday coat task under a new id is pinned too
    final custom = PlannedDish(
        dishId: 'x',
        name: 'X',
        slot: 'dinner',
        day: day(3),
        tasks: const [PrepTask(id: 'zzz', title: 'Coat the lamb in the new rub', who: 'her', when: 'saturday', kind: 'hands', minutes: 5)],
        componentIds: const ['cmp-kebab-spice']);
    expect(consumerSessionIndex([custom], w.comps)['cmp-kebab-spice'], 1);
    final cookOnly = PlannedDish(
        dishId: 'y',
        name: 'Y',
        slot: 'dinner',
        day: day(3),
        tasks: const [PrepTask(id: 'cook', title: 'Fire dinner: kebab', who: 'him', when: 'cook_day', kind: 'burner', minutes: 5), PrepTask(id: 'thaw', title: 'Move the bag to the fridge', who: 'him', when: 'friday', kind: 'hands', minutes: 1)],
        componentIds: const ['cmp-kebab-spice']);
    expect(consumerSessionIndex([cookOnly], w.comps), isEmpty);
  });

  // ------------------------------------------------------------------------------ R4-B6
  group('R4-B6 one count of prep tasks', () {
    test('a saved session with a passive rest row: ticking every listed job is "all done" in the real summary provider, and no catch-up card', () async {
      await w.reset();
      BuiltSession? pick;
      for (var seed = 1; seed <= 12 && pick == null; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final built = await w.buildAll(fri);
        for (final k in sessionKinds) {
          if (built[k]!.result.tasks.any((t) => t.kind == 'passive' && t.key.startsWith('component:'))) pick = built[k];
        }
      }
      expect(pick, isNotNull, reason: 'no seeded week has a passive rest row');
      final session = pick!;
      final kind = session.row.kind;
      final repo = PrepRepository(w.db);
      for (final t in session.result.tasks.where((t) => t.kind != 'passive')) {
        await repo.setDone(session.row, t.key, true);
      }
      final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db), clockProvider.overrideWith(() => FakeClock(DateTime(2026, 12, 23, 12)))]);
      addTearDown(c.dispose);
      final sub = c.listen(prepSummaryProvider((fridayOfWeek: fri, kind: kind)), (_, __) {});
      addTearDown(sub.close);
      PrepSummary? sum;
      for (var i = 0; i < 100 && sum == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        sum = c.read(prepSummaryProvider((fridayOfWeek: fri, kind: kind))).value;
      }
      expect(sum, isNotNull);
      expect(sum!.taskCount, greaterThan(0));
      expect(sum.doneCount, sum.taskCount, reason: 'rest rows count as undone: ${sum.doneCount} of ${sum.taskCount}');
      expect(showMidweekPrepCard(onMidweekDay: false, lateWindow: true, sum: sum, dinnersAhead: true), isFalse);
      // the header and the summary count the same jobs
      expect(countedTasks(session.result.tasks).length, sum.taskCount);
    });

    testWidgets('Today\'s Friday card reads "Prep is done" once every listed job is ticked (rest rows included in the session)', (t) async {
      final pick = await t.runAsync(() async {
        BuiltSession? pick;
        for (var seed = 1; seed <= 12 && pick == null; seed++) {
          await w.reset();
          await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
          final built = await w.buildAll(fri);
          final f = built['friday']!;
          if (f.result.tasks.any((t) => t.kind == 'passive')) pick = f;
        }
        if (pick == null) return null;
        final repo = PrepRepository(w.db);
        for (final x in pick.result.tasks.where((x) => x.kind != 'passive')) {
          await repo.setDone(pick.row, x.key, true);
        }
        return pick;
      });
      expect(pick, isNotNull);
      await pumpScreen(t, w.db, const TodayScreen(), at: DateTime(2026, 12, 18, 9));
      await settle(t);
      expect(find.textContaining('Prep is done'), findsOneWidget);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------------------ R4-B7
  group('R4-B7 Freeze it today', () {
    final today = DateTime(2026, 12, 19);
    FreezerBag bag({DateTime? cookDay, DateTime? useBy, String protein = 'Seafood', String location = 'fridge', String status = 'thawing'}) => FreezerBag(
        id: 'b', updatedAt: DateTime(2026, 12, 18), deleted: false, label: 'x', protein: protein, packedOn: DateTime(2026, 12, 18), cookDay: cookDay, useBy: useBy, location: location, status: status, emergencyBuffer: cookDay == null);

    test('rawSeafoodAction: freeze only a spare within its use-by; expired means discard; a bag with a dinner is not offered', () {
      expect(rawSeafoodAction(bag(useBy: DateTime(2026, 12, 19)), today), RawSeafoodAction.freeze);
      expect(rawSeafoodAction(bag(useBy: DateTime(2026, 12, 19)), DateTime(2026, 12, 20)), RawSeafoodAction.discard);
      expect(rawSeafoodAction(bag(cookDay: DateTime(2026, 12, 19), useBy: DateTime(2026, 12, 19)), today), RawSeafoodAction.none);
      expect(rawSeafoodAction(bag(cookDay: DateTime(2026, 12, 19), useBy: DateTime(2026, 12, 19)), DateTime(2026, 12, 21)), RawSeafoodAction.discard);
      expect(rawSeafoodAction(bag(protein: 'Chicken', useBy: DateTime(2026, 12, 19)), today), RawSeafoodAction.none);
      expect(rawSeafoodAction(bag(location: 'freezer', status: 'frozen'), today), RawSeafoodAction.none);
    });

    test('freezeNow on an expired tub changes nothing; reconcile tells an expired spare to be discarded', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.into(db.freezerBags).insert(bagRow('old', protein: 'Seafood', cookDay: DateTime(2026, 12, 19), dish: 'soup', location: 'fridge', status: 'thawing', useBy: DateTime(2026, 12, 19)));
      final repo = FreezerRepository(db);
      await repo.freezeNow('old', now: DateTime(2026, 12, 21));
      expect((await repo.byId('old'))!.location, 'fridge');
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'sk', day: DateTime(2026, 12, 19), slot: 'dinner', dishId: const Value('soup'), status: const Value('skipped')));
      // the dinner is skipped on Sunday: the 2-day-old tub becomes a spare that must be binned, not frozen
      expect(await repo.reconcileWithPlan(today: DateTime(2026, 12, 20)), 1);
      final spare = (await repo.byId('old'))!;
      expect(spare.atThaw, pastUseByNote);
    });

    testWidgets('Fridge & freezer: an expired raw tub says "Past its use-by: discard" and has no freeze button; a fresh spare has one', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.into(db.freezerBags).insert(bagRow('old', protein: 'Seafood', buffer: true, location: 'fridge', status: 'thawing', useBy: DateTime(2026, 12, 19)));
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 21, 10));
      await settle(t);
      expect(find.byKey(const Key('past-use-by-discard')), findsOneWidget);
      expect(find.byKey(const Key('freeze-it-today')), findsNothing);
      await unmountAll(t);
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 19, 10));
      await settle(t);
      expect(find.byKey(const Key('freeze-it-today')), findsOneWidget);
      expect(find.byKey(const Key('past-use-by-discard')), findsNothing);
      await unmountAll(t);
      await db.close();
    });
  });

  // ------------------------------------------------------------------------------ R4-B8
  group('R4-B8 "Not prepped: buy fresh"', () {
    Dish dish({String protein = 'chicken', List<Map<String, dynamic>>? lines, bool freezable = true}) => Dish(
        id: 'd',
        updatedAt: DateTime(2026, 12, 1),
        deleted: false,
        name: 'D',
        mealType: 'dinner',
        proteinType: protein,
        heat: 1,
        difficulty: 'easy',
        status: 'active',
        source: 'library',
        componentsJson: '[]',
        ingredientsJson: jsonEncode(lines ??
            [
              {'name': 'Tomatoes', 'qty': 500, 'unit': 'g'},
              {'name': 'Chicken thigh, boneless', 'qty': 750, 'unit': 'g'}
            ]),
        stepsJson: '[]',
        prepTasksJson: '[]',
        freezerJson: freezable ? '{"freezable":true}' : '{"freezable":false}',
        safetyJson: '{}',
        tagsJson: '[]');
    FreezerBag other(DateTime cook) =>
        FreezerBag(id: 'o', updatedAt: DateTime(2026, 12, 18), deleted: false, label: 'x', dishId: 'other', cookDay: cook, packedOn: DateTime(2026, 12, 18), location: 'freezer', status: 'frozen', emergencyBuffer: false);
    final today = DateTime(2026, 12, 18);

    test('never on the prep Friday itself (it cooks fresh during the prep and never gets a bag)', () {
      expect(notPreppedNote(dish(), [other(DateTime(2026, 12, 21))], fri, today), isNull);
      expect(notPreppedNote(dish(), [other(DateTime(2026, 12, 21))], DateTime(2026, 12, 22), today), startsWith('Not prepped'));
    });

    test('names the protein, not the vegetable listed before it', () {
      final n = notPreppedNote(dish(), [other(DateTime(2026, 12, 21))], DateTime(2026, 12, 22), today)!;
      expect(n, 'Not prepped: buy fresh, 750 g Chicken thigh, boneless');
      final fish = notPreppedNote(
          dish(protein: 'fish', lines: [
            {'name': 'Potatoes', 'qty': 600, 'unit': 'g'},
            {'name': 'Sea bass (قاروص), whole', 'qty': 1700, 'unit': 'g'}
          ]),
          [other(DateTime(2026, 12, 21))],
          DateTime(2026, 12, 22),
          today)!;
      expect(fish, contains('Sea bass'));
      expect(fish, isNot(contains('Potatoes')));
      // a dish whose only big lines are vegetables names no quantity at all
      final veg = notPreppedNote(dish(lines: [
        {'name': 'Tomatoes', 'qty': 500, 'unit': 'g'}
      ]), [other(DateTime(2026, 12, 21))], DateTime(2026, 12, 22), today)!;
      expect(veg, 'Not prepped: buy fresh');
    });

    testWidgets('Today on the prep Friday: the Chermoula sea bass dinner cooked that evening has no "buy fresh" line even after other bags exist', (t) async {
      final db = w.db;
      final fish = w.dishes.values.firstWhere((d) => d.mealType == 'dinner' && d.proteinType == 'fish' && FreezerInfo.parse(d.freezerJson).freezable);
      await t.runAsync(() async {
        await w.reset();
        await db.delete(db.freezerBags).go();
        await db.into(db.freezerBags).insert(bagRow('o1', dish: 'dish-b1', cookDay: DateTime(2026, 12, 21)));
        await w.entry(fri, 'dinner', fish.id);
      });
      await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 18, 15));
      await settle(t);
      expect(find.byKey(const Key('not-prepped-note')), findsNothing);
      await unmountAll(t);
      await t.runAsync(() => db.delete(db.freezerBags).go());
    });
  });
}
