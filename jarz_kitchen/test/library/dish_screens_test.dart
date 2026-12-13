import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:jarz_kitchen/core/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/library/dish_detail_screen.dart';
import 'package:jarz_kitchen/features/library/dish_edit_screen.dart';

import '../planner/helpers.dart';

class _Clock extends ClockNotifier {
  _Clock(this.t);
  final DateTime t;
  @override
  DateTime now() => t;
}

void main() {
  late AppDatabase db;
  setUpAll(() => initializeDateFormatting('ar'));
  setUp(() async {
    db = memDb();
    await addPeople(db);
    await addDish(db, 'd1', protein: 'chicken', name: 'Grilled thing');
  });
  tearDown(() => db.close());

  late GoRouter router;
  Widget app(String start, {Locale locale = const Locale('en'), List<Override> extra = const []}) {
    router = GoRouter(initialLocation: start, routes: [
      GoRoute(path: '/', builder: (c, s) => const Scaffold(body: Text('home'))),
      GoRoute(path: '/library/dish/:id', builder: (c, s) => DishDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/library/edit/:id', builder: (c, s) => DishEditScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/cook/:id', builder: (c, s) => const Scaffold(body: Text('cook'))),
    ]);
    return ProviderScope(
      overrides: [dbProvider.overrideWithValue(db), ...extra],
      child: MaterialApp.router(
        routerConfig: router,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    );
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> dispose(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('New dish: Save twice makes one dish and opens its page (W4-02)', (t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app('/library/edit/new'));
    await settle(t);
    await t.enterText(find.byType(TextFormField).first, 'My new dish');
    await t.pump();
    await t.tap(find.text('Save'));
    await t.tap(find.text('Save'), warnIfMissed: false);
    await settle(t);
    final all = (await t.runAsync(() => db.select(db.dishes).get()))!;
    expect(all.where((d) => d.name == 'My new dish').length, 1);
    expect(find.text('This dish was not found'), findsNothing);
    expect(find.text('Cook now'), findsOneWidget);
    await dispose(t);
  });

  testWidgets('Ingredients heading sits on its own line above full-width toggle at 360 px (W4-04)', (t) async {
    t.view.physicalSize = const Size(360, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final loc in [const Locale('en'), const Locale('ar')]) {
      await t.pumpWidget(app('/library/dish/d1', locale: loc));
      await settle(t);
      final heading = find.text(loc.languageCode == 'ar' ? 'المكونات' : 'Ingredients');
      expect(heading, findsOneWidget);
      final h = t.getRect(heading);
      expect(h.height, lessThan(30), reason: 'heading on one line');
      final seg = find.byType(SegmentedButton<PlateView>);
      expect(t.getRect(seg).top, greaterThanOrEqualTo(h.bottom));
      expect(t.getRect(seg).width, greaterThan(300));
      await dispose(t);
    }
  });

  testWidgets('R2-C14: steps and prep tasks show their Arabic text in Arabic, English in English', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await (t.runAsync(() => (db.update(db.dishes)..where((d) => d.id.equals('d1'))).write(DishesCompanion(
          stepsJson: Value(jsonEncode([
            {'text': 'Sear the chicken', 'textAr': 'حمّر الفراخ'}
          ])),
          prepTasksJson: Value(jsonEncode([
            {'id': 't1', 'title': 'Marinate it', 'titleAr': 'متّل الفراخ', 'who': 'him', 'when': 'friday', 'kind': 'hands', 'minutes': 10}
          ])),
        ))));
    await t.pumpWidget(app('/library/dish/d1', locale: const Locale('ar')));
    await settle(t);
    expect(find.text('حمّر الفراخ'), findsOneWidget);
    expect(find.text('متّل الفراخ'), findsOneWidget);
    expect(find.text('Sear the chicken'), findsNothing);
    await dispose(t);
    await t.pumpWidget(app('/library/dish/d1'));
    await settle(t);
    expect(find.text('Sear the chicken'), findsOneWidget);
    expect(find.text('Marinate it'), findsOneWidget);
    await dispose(t);
  });

  testWidgets('R3-B3: editing a dish and saving keeps Arabic text, timer labels, make-link, task title and line Arabic names', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final ing = [
      {'ingredientId': 'i1', 'name': 'Chicken thigh', 'nameAr': 'فراخ ورك', 'qty': 750, 'unit': 'g', 'group': 'Main', 'finisher': true}
    ];
    final steps = [
      {'text': 'Sear the chicken', 'textAr': 'حمّر الفراخ', 'minutes': 6, 'timerLabel': 'Sear', 'timerLabelAr': 'تحمير', 'tempC': 220, 'makes': 'cmp-x'}
    ];
    final prep = [
      {'id': 't1', 'title': 'Marinate it', 'titleAr': 'متّل الفراخ', 'who': 'him', 'when': 'friday', 'kind': 'hands', 'minutes': 10}
    ];
    final comps = [
      {'role': 'side', 'componentId': 'cmp-x'}
    ];
    await t.runAsync(() => (db.update(db.dishes)..where((d) => d.id.equals('d1'))).write(DishesCompanion(
          ingredientsJson: Value(jsonEncode(ing)),
          stepsJson: Value(jsonEncode(steps)),
          prepTasksJson: Value(jsonEncode(prep)),
          componentsJson: Value(jsonEncode(comps)),
          serviceJson: const Value('{"finish":[]}'),
        )));
    final before = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle()))!;
    await t.pumpWidget(app('/library/dish/d1'));
    await settle(t);
    unawaited(router.push('/library/edit/d1'));
    await settle(t);
    await t.tap(find.text('Save'));
    await settle(t);
    final after = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle()))!;
    List<Map<String, dynamic>> l(String j) => [for (final m in jsonDecode(j) as List) Map<String, dynamic>.from(m as Map)];
    expect(l(after.stepsJson), l(before.stepsJson));
    expect(l(after.prepTasksJson), l(before.prepTasksJson));
    expect(l(after.ingredientsJson).single['nameAr'], 'فراخ ورك');
    expect(l(after.componentsJson), l(before.componentsJson));
    expect(after.serviceJson, before.serviceJson);
    await dispose(t);
  });

  testWidgets('R2-S8: adding a fridge-only dish to a day beyond its fridge life shows a warning', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() => (db.update(db.dishes)..where((d) => d.id.equals('d1'))).write(DishesCompanion(
          freezerJson: Value(jsonEncode({'freezable': false, 'keepsDaysFridge': 2})),
        )));
    // Monday 21 Dec 2026 is three days after the prep Friday: beyond a 2-day life. The picker opens on today.
    final clock = _Clock(DateTime(2026, 12, 21, 9));
    await t.pumpWidget(app('/library/dish/d1', extra: [clockProvider.overrideWith(() => clock)]));
    await settle(t);
    await t.tap(find.text('Add to plan'));
    await t.pumpAndSettle();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fridge-life-warning')), findsOneWidget);
    expect(find.textContaining('not for the freezer'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await dispose(t);
  });

  testWidgets('Duplicate with two taps makes one copy (W4-16)', (t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app('/library/dish/d1'));
    await settle(t);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Duplicate'));
    await t.pump(); // second activation while the first runs
    await settle(t);
    final all = (await t.runAsync(() => db.select(db.dishes).get()))!;
    expect(all.where((d) => d.name.endsWith('(copy)')).length, 1);
    await dispose(t);
  });

  testWidgets('Delete asks first, is not a filled button, and Undo brings the dish back (W4-03)', (t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app('/'));
    router.push('/library/dish/d1');
    await settle(t);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(find.text('Delete this dish?'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Delete'), findsNothing);
    await t.tap(find.widgetWithText(OutlinedButton, 'Delete'));
    await t.tap(find.widgetWithText(OutlinedButton, 'Delete'), warnIfMissed: false);
    await settle(t);
    var row = await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle());
    expect(row!.deleted, isTrue);
    expect(find.text('Undo'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await settle(t);
    row = await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle());
    expect(row!.deleted, isFalse);
    await dispose(t);
  });
}
