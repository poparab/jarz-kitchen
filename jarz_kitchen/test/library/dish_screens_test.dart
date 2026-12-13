import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:jarz_kitchen/core/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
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
      GoRoute(path: '/library', builder: (c, s) => const Scaffold(body: Text('library page'))),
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
    // R7-B5: a saved dish carries the edited marker, nothing else of the service card changes
    expect(jsonDecode(after.serviceJson!), {...(jsonDecode(before.serviceJson!) as Map), 'userEdited': true});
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

  testWidgets('R4-B1: a dish page opened by its address (empty stack) can Save and Delete without a pop error', (t) async {
    SerialQueue.resetAll();
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // Save on the editor opened directly: goes to the dish page
    await t.pumpWidget(app('/library/edit/d1'));
    await settle(t);
    expect(router.canPop(), isFalse);
    await t.tap(find.text('Save'));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(find.text('Cook now'), findsOneWidget, reason: 'after Save the dish page opens');
    await dispose(t);
    // Delete on the dish page opened directly: goes to the library
    await t.pumpWidget(app('/library/dish/d1'));
    await settle(t);
    expect(router.canPop(), isFalse);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(OutlinedButton, 'Delete'));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(find.text('library page'), findsOneWidget);
    await dispose(t);
  });

  testWidgets('R4-B2/B3: editing keeps every field the editor does not show; Arabic goes with an edited English text', (t) async {
    SerialQueue.resetAll();
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() => (db.update(db.dishes)..where((d) => d.id.equals('d1'))).write(DishesCompanion(
          safetyJson: Value(jsonEncode({'herTargetTempC': 63, 'note': 'rest 3 min', 'wholeCut': true, 'hisMinC': 52, 'hisMaxC': 54, 'futureField': {'a': 1}})),
          freezerJson: Value(jsonEncode({'freezable': true, 'acidAtThaw': false, 'keepsDaysFridge': 2, 'futureFreezer': 'x'})),
          ingredientsJson: Value(jsonEncode([
            {'ingredientId': 'i1', 'name': 'Chicken thigh', 'nameAr': 'فراخ ورك', 'qty': 750, 'unit': 'g', 'futureLine': 7},
            {'name': 'Salt', 'nameAr': 'ملح', 'qty': 5, 'unit': 'g'},
          ])),
          stepsJson: Value(jsonEncode([
            {'text': 'Sear 6 min', 'textAr': 'حمّر 6 دقايق', 'minutes': 6, 'timerLabel': 'Sear', 'timerLabelAr': 'تحمير', 'makes': 'cmp-x', 'futureStep': true},
            {'text': 'Rest', 'textAr': 'ريّح'},
          ])),
          prepTasksJson: Value(jsonEncode([
            {'id': 't1', 'title': 'Marinate 10 min', 'titleAr': 'متّل 10 دقايق', 'who': 'him', 'when': 'friday', 'kind': 'hands', 'minutes': 10, 'futureTask': 1},
          ])),
        )));
    final before = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle()))!;
    await t.pumpWidget(app('/library/dish/d1'));
    await settle(t);
    unawaited(router.push('/library/edit/d1'));
    await settle(t);
    // 1. a plain save changes nothing in the JSON the editor does not own
    await t.tap(find.text('Save'));
    await settle(t);
    var after = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle()))!;
    Map<String, dynamic> m(String j) => Map<String, dynamic>.from(jsonDecode(j) as Map);
    List<Map<String, dynamic>> l(String j) => [for (final x in jsonDecode(j) as List) Map<String, dynamic>.from(x as Map)];
    expect(m(after.safetyJson), m(before.safetyJson));
    expect(m(after.freezerJson), m(before.freezerJson));
    expect(l(after.ingredientsJson), l(before.ingredientsJson));
    expect(l(after.stepsJson), l(before.stepsJson));
    expect(l(after.prepTasksJson), l(before.prepTasksJson));
    // 2. edit the English of the first line, step and task: their Arabic goes, the other rows keep theirs
    unawaited(router.push('/library/edit/d1'));
    await settle(t);
    Finder field(String text) => find.widgetWithText(TextField, text);
    await t.enterText(field('Chicken thigh'), 'Chicken breast');
    await t.enterText(field('Sear 6 min'), 'Sear 8 min');
    await t.enterText(field('Marinate 10 min'), 'Marinate 20 min');
    await t.pump();
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await settle(t);
    after = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle()))!;
    final ing = l(after.ingredientsJson), st = l(after.stepsJson), tk = l(after.prepTasksJson);
    expect(ing[0]['name'], 'Chicken breast');
    expect(ing[0].containsKey('nameAr'), isFalse, reason: 'stale Arabic "فراخ ورك" kept for a changed ingredient');
    expect(ing[0]['futureLine'], 7);
    expect(ing[1]['nameAr'], 'ملح');
    expect(st[0]['text'], 'Sear 8 min');
    expect(st[0].containsKey('textAr'), isFalse);
    expect(st[0].containsKey('timerLabelAr'), isFalse);
    expect(st[0]['makes'], 'cmp-x');
    expect(st[0]['futureStep'], true);
    expect(st[1]['textAr'], 'ريّح');
    expect(tk[0]['title'], 'Marinate 20 min');
    expect(tk[0].containsKey('titleAr'), isFalse);
    expect(tk[0]['futureTask'], 1);
    expect(m(after.safetyJson), m(before.safetyJson));
    await dispose(t);
  });

  testWidgets('R4-B2: a real seed steak saved unchanged keeps wholeCut and his pull temperature', (t) async {
    SerialQueue.resetAll();
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await db.close();
      db = memDb();
      await seedIfEmpty(db, loader: (f) async => File('assets/seed/$f').readAsString());
    });
    final rows = (await t.runAsync(() => db.select(db.dishes).get()))!;
    final steak = rows.firstWhere((d) => d.safetyJson.contains('hisMinC') && d.safetyJson.contains('wholeCut'));
    await t.pumpWidget(app('/library/dish/${steak.id}'));
    await settle(t);
    unawaited(router.push('/library/edit/${steak.id}'));
    await settle(t);
    await t.tap(find.text('Save'));
    await settle(t);
    final after = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals(steak.id))).getSingle()))!;
    Map<String, dynamic> m(String j) => Map<String, dynamic>.from(jsonDecode(j) as Map);
    expect(m(after.safetyJson), m(steak.safetyJson), reason: steak.name);
    expect(m(after.freezerJson), m(steak.freezerJson));
    expect(jsonDecode(after.ingredientsJson), jsonDecode(steak.ingredientsJson));
    expect(jsonDecode(after.stepsJson), jsonDecode(steak.stepsJson));
    expect(jsonDecode(after.prepTasksJson), jsonDecode(steak.prepTasksJson));
    expect(jsonDecode(after.componentsJson), jsonDecode(steak.componentsJson));
    await dispose(t);
  });
}
