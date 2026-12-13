// W3-05 (single-shot save) and W3-09 (no default verdict) on the Cook finish page.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
import 'package:jarz_kitchen/features/cook/cook_mode_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  Future<AppDatabase> pumpFinish(WidgetTester t) async {
    SerialQueue.resetAll(); // global queue: a finished test's tail never completes in the next test's zone
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'd1', name: 'Bulgogi', mealType: 'dinner'));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: today(), slot: 'dinner', dishId: const Value('d1')));
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('home'))),
      GoRoute(path: '/cook/:id', builder: (_, s) => CookModeScreen(dishId: s.pathParameters['id']!)),
    ]);
    t.view.physicalSize = const Size(400, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [dbProvider.overrideWithValue(db)],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    router.push('/cook/d1');
    await t.pumpAndSettle();
    return db;
  }

  testWidgets('no verdict is pre-selected and Save with nothing chosen saves no rating', (t) async {
    final db = await pumpFinish(t);
    expect(find.text('Skip rating'), findsOneWidget);
    for (final sb in t.widgetList<SegmentedButton<String>>(find.byType(SegmentedButton<String>))) {
      expect(sb.selected, isEmpty);
    }
    await t.tap(find.text('Skip rating'));
    await t.pumpAndSettle();
    expect(await db.select(db.ratings).get(), isEmpty);
    // the dinner itself is still marked cooked, and the screen closed once
    expect((await db.select(db.planEntries).get()).single.status, 'cooked');
    expect(find.text('home'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  testWidgets('one person chosen saves one rating', (t) async {
    final db = await pumpFinish(t);
    await t.tap(find.text('Keep').first);
    await t.pump();
    await t.tap(find.text('Save ratings'));
    await t.pumpAndSettle();
    final rows = await db.select(db.ratings).get();
    expect(rows.length, 1);
    expect(rows.single.person, 'him');
    expect(rows.single.verdict, 'keep');
    expect(find.text('home'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });

  // R2-C8: the rating id is deterministic, so two submits still leave one row; the tweak note is the
  // part that would be appended twice. Without the _saving guard (or if it reopens while the route
  // animates out) the note appears on two lines.
  testWidgets('two quick taps on Save write the tweak note once', (t) async {
    final db = await pumpFinish(t);
    await t.tap(find.text('Tweak').first);
    await t.pump();
    await t.enterText(find.byType(TextField).first, 'more heat');
    await t.pump();
    final save = find.text('Save ratings');
    await t.tap(save);
    await t.tap(save, warnIfMissed: false); // no frame between the taps: only the _saving flag stops it
    await t.pump(const Duration(milliseconds: 30)); // route still animating out

    await t.tap(save, warnIfMissed: false);
    await t.pumpAndSettle();
    final dish = await (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle();
    expect('more heat'.allMatches(dish.tweakNotes ?? '').length, 1);
    expect(find.text('home'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });
}
