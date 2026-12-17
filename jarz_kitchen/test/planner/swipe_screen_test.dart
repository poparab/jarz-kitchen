import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_screen.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';

import 'helpers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = memDb();
    planClock = () => DateTime(2026, 12, 4); // the week under test has not started yet
    await addPeople(db);
    await seedPool(db);
    // every dinner was cooked long ago, so none counts as "new"
    var i = 0;
    for (final d in await (db.select(db.dishes)..where((t) => t.mealType.equals('dinner'))).get()) {
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'old${i++}', day: DateTime(2026, 9, 20), slot: 'dinner', dishId: Value(d.id), status: const Value('cooked')));
    }
  });
  tearDown(() {
    planClock = today;
    return db.close();
  });

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: SwipeScreen(week: DateTime(2026, 12, 4))),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    return container;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  testWidgets('a dish with unclaimed freezer stock is the first card and shows the In freezer marker', (tester) async {
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(id: 'fb-1', label: 'chk3 bag', packedOn: DateTime(2026, 12, 1), dishId: const Value('chk3')));
    final c = await pump(tester);
    final deck = c.read(swipeControllerProvider).deck!;
    expect(deck.currentDinner!.id, 'chk3');
    expect(find.text('In freezer · 1 bag'), findsOneWidget);
  });

  testWidgets('the three buttons and undo drive the deck', (tester) async {
    final c = await pump(tester);
    final deck = c.read(swipeControllerProvider).deck!;
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('Not this week'), findsOneWidget);
    expect(find.text('Never'), findsOneWidget);
    expect(deck.acceptedDinnerIds, isEmpty);

    await tester.tap(find.text('Yes'));
    await settle(tester);
    expect(deck.acceptedDinnerIds.length, 1);
    expect(find.text('Chicken 1/3'), findsOneWidget);

    final before = deck.currentDinner!.id;
    await tester.tap(find.text('Not this week'));
    await settle(tester);
    expect(deck.acceptedDinnerIds.length, 1);
    expect(deck.currentDinner!.id, isNot(before));

    final victim = deck.currentDinner!.id;
    await tester.tap(find.text('Never'));
    await settle(tester);
    expect(deck.neverIds, {victim});
    expect(find.textContaining('Never offer again'), findsOneWidget);

    await tester.tap(find.text('Undo').first);
    await settle(tester);
    expect(deck.neverIds, isEmpty);
    expect(deck.currentDinner!.id, victim);
  });

  testWidgets('dragging the card right accepts it', (tester) async {
    final c = await pump(tester);
    final deck = c.read(swipeControllerProvider).deck!;
    await tester.drag(find.byType(Card).first, const Offset(400, 0));
    await settle(tester);
    expect(deck.acceptedDinnerIds.length, 1);
  });

  testWidgets('"Let the app choose" fills the week and opens the review', (tester) async {
    final c = await pump(tester);
    await tester.tap(find.text('Let the app choose'));
    await settle(tester);
    expect(c.read(swipeControllerProvider).reviewing, isTrue);
    expect(c.read(swipeControllerProvider).dinners.length, 7);
    expect(find.text('Confirm week'), findsOneWidget);
  });
}
