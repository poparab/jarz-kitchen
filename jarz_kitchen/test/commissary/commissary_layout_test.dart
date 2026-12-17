import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:jarz_kitchen/core/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/commissary/commissary_logic.dart';
import 'package:jarz_kitchen/features/commissary/commissary_repository.dart';
import 'package:jarz_kitchen/features/commissary/commissary_screen.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(
          id: 'd1',
          name: 'Peri-peri chicken thighs with a very long dish name',
          nameAr: const Value('فراخ بيري بيري مشوية بصوص طويل جداً جداً'),
          mealType: 'dinner',
          proteinType: const Value('chicken'),
        ));
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'd2', name: 'Fish dish', mealType: 'dinner', proteinType: const Value('fish')));
  });
  tearDown(() => db.close());

  for (final width in [360.0, 390.0]) {
    for (final ar in [false, true]) {
      testWidgets('commissary dish card and month card do not overflow at $width px (${ar ? 'AR' : 'EN'})', (t) async {
        t.view.physicalSize = Size(width, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
        addTearDown(c.dispose);
        await CommissaryRepository(db).saveWaveSelection(CommissaryWave.chicken, const WaveSelection(dishes: {'d1': 12}));
        await t.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            locale: Locale(ar ? 'ar' : 'en'),
            supportedLocales: supportedAppLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const CommissaryScreen(),
          ),
        ));
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        await t.drag(find.byType(ListView).first, const Offset(0, 3000));
        await t.pump(const Duration(milliseconds: 200));
        // a month-card protein label stays on one line (never "Chic/ken")
        expect(t.getSize(find.byWidgetPredicate((w) => w is Text && w.data == (ar ? 'فراخ' : 'Chicken'), skipOffstage: false).first).height, lessThan(28));
        await t.ensureVisible(find.byType(ChoiceChip).at(2));
        await t.pump();
        t.widget<ChoiceChip>(find.byType(ChoiceChip).at(2)).onSelected!(true); // red meat, braise, chicken
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        final pack = find.text(ar ? 'تعبئة كيس للفريزر' : 'Pack 1 bag to freezer');
        for (var i = 0; i < 12 && pack.evaluate().isEmpty; i++) {
          await t.drag(find.byType(ListView).first, const Offset(0, -300));
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(pack, findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(minutes: 10));
      });
    }
  }

  testWidgets('seafood toggle is shared setting, seafood wave chip hides when off', (t) async {
    t.view.physicalSize = const Size(390, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    await t.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: CommissaryScreen())));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Fish'), findsWidgets);
    await CommissaryRepository(db).setIncludeSeafood(false);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('Seafood · weekly fresh'), findsOneWidget);
    expect(find.text('Seafood'), findsNothing); // the wave chip
    final row = await (db.select(db.settings)..where((s) => s.key.equals(monthSeafoodSettingKey))).getSingle();
    expect(row.value, '0');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 10));
  });
}
