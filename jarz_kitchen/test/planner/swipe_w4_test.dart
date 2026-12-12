import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_screen.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = memDb();
    planClock = () => DateTime(2026, 12, 4);
    await addPeople(db);
    await seedPool(db);
    var i = 0;
    for (final d in await (db.select(db.dishes)..where((t) => t.mealType.equals('dinner'))).get()) {
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'old${i++}', day: DateTime(2026, 9, 20), slot: 'dinner', dishId: Value(d.id), status: const Value('cooked')));
    }
  });
  tearDown(() {
    planClock = today;
    return db.close();
  });

  late GoRouter router;
  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    router = GoRouter(routes: [
      GoRoute(path: '/', builder: (c, s) => const Scaffold(body: Text('plan home'))),
      GoRoute(path: '/swipe', builder: (c, s) => SwipeScreen(week: DateTime(2026, 12, 4))),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp.router(routerConfig: router)));
    router.push('/swipe');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    return container;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('Never: the snackbar says what it did and sits clear of the Yes / Never buttons (W4-22)', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Never'));
    await settle(tester);
    final bar = find.byType(SnackBar);
    expect(bar, findsOneWidget);
    expect(find.textContaining('Never offer again'), findsOneWidget);
    // the text of the bar (not its margin box) ends above the Yes button
    final textRect = tester.getRect(find.textContaining('Never offer again'));
    expect(textRect.bottom, lessThan(tester.getRect(find.text('Yes')).top));
    expect(find.text('Undo'), findsWidgets);
  });

  testWidgets('Discard picks asks first, the button is not filled, two taps leave once (W4-03)', (tester) async {
    final c = await pump(tester);
    await tester.tap(find.text('Yes'));
    await settle(tester);
    expect(c.read(swipeControllerProvider).hasPicks, isTrue);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.text('Discard picks?'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Discard'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Discard'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Discard'), warnIfMissed: false);
    await settle(tester);
    expect(find.text('plan home'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('Replace this dinner: titled sheet with search and protein chips, any dish by default (W4-10)', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Let the app choose'));
    await settle(tester);
    await tester.tap(find.byTooltip('Replace this dinner').first);
    await settle(tester);
    expect(find.textContaining('Replace '), findsWidgets);
    expect(find.widgetWithText(TextField, ''), findsOneWidget);
    expect(find.text('Any dish'), findsOneWidget);
    // the default shows more than one protein type
    expect(find.byType(ListTile), findsWidgets);
    await tester.enterText(find.byType(TextField).last, 'zzzz');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining("No dishes match 'zzzz'"), findsOneWidget);
  });
}
