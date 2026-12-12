import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/discover/import_draft.dart';
import 'package:jarz_kitchen/features/discover/import_review_screen.dart';

void main() {
  testWidgets('Save as want to try, tapped twice, saves one dish and closes once (W4-03)', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (c, s) => const Scaffold(body: Text('discover home'))),
      GoRoute(path: '/review', builder: (c, s) => ImportReviewScreen(draft: ImportDraft(name: 'Lemon chicken'))),
    ]);
    await t.pumpWidget(ProviderScope(overrides: [dbProvider.overrideWithValue(db)], child: MaterialApp.router(routerConfig: router)));
    router.push('/review');
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.ensureVisible(find.text('Save as want to try'));
    await t.tap(find.text('Save as want to try'));
    await t.tap(find.text('Save as want to try'), warnIfMissed: false);
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 300));
    }
    final dishes = (await t.runAsync(() => db.select(db.dishes).get()))!;
    expect(dishes.where((d) => d.name == 'Lemon chicken').length, 1);
    expect(find.text('discover home'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
