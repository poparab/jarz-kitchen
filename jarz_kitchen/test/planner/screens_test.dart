import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/library/dish_detail_screen.dart';
import 'package:jarz_kitchen/features/library/library_screen.dart';
import 'package:jarz_kitchen/features/planner/planner_screen.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = memDb();
    await addPeople(db);
    await seedPool(db);
  });
  tearDown(() async {
    planClock = today;
    await db.close();
  });

  Widget app(Widget child) => ProviderScope(overrides: [dbProvider.overrideWithValue(db)], child: MaterialApp(home: child));

  testWidgets('planner shows 7 days, banner and a drafted dish', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    planClock = () => planningWeekStart(today()); // no day of the viewed week is past: all 7 get drafted
    await tester.pumpWidget(app(const PlannerScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Draft week'), findsOneWidget);
    expect(find.textContaining('chicken'), findsWidgets);
    await tester.tap(find.text('Draft week'));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    // W4-11: the draft is previewed first, nothing is written until it is applied
    expect(find.text('Apply draft'), findsOneWidget);
    await tester.tap(find.text('Apply draft'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('3/3 chicken'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('library lists dishes and detail renders', (tester) async {
    // Cards carry a photo thumbnail now, so give the lazily built grid room for every fixture dish.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const LibraryScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('chk0'), findsOneWidget);
    await tester.pumpWidget(app(const DishDetailScreen(id: 'chk0')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cook now'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
