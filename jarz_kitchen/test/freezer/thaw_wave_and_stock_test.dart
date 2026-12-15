import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';

import '../w3/w3_helpers.dart';

FreezerBag _bag({
  required String id,
  String? dishId = 'd1',
  String? protein = 'Chicken',
  String label = 'Chicken · Shish',
  String? treatment = 'Shish',
  DateTime? cookDay,
  DateTime? packedOn,
  DateTime? useBy,
  String location = 'freezer',
  String status = 'frozen',
  bool buffer = false,
  bool deleted = false,
}) =>
    FreezerBag(
      id: id,
      updatedAt: DateTime(2026, 12, 1),
      deleted: deleted,
      dishId: dishId,
      label: label,
      protein: protein,
      treatment: treatment,
      cookDay: cookDay,
      packedOn: packedOn ?? DateTime(2026, 12, 10),
      useBy: useBy ?? DateTime(2027, 3, 1),
      location: location,
      status: status,
      emergencyBuffer: buffer,
    );

PlanEntry _dinner(DateTime day, String dishId, {String status = 'planned'}) => PlanEntry(
      id: 'pe-$dishId-${day.toIso8601String()}',
      updatedAt: DateTime(2026, 12, 1),
      deleted: false,
      day: day,
      slot: 'dinner',
      dishId: dishId,
      carbDay: false,
      status: status,
    );

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  final today = DateTime(2026, 12, 11); // Friday

  group('commissary stock predicates & counts', () {
    test('isCommissaryStockBag identifies active non-buffer unscheduled frozen bags with dishId', () {
      expect(isCommissaryStockBag(_bag(id: 'stock')), isTrue);
      expect(isCommissaryStockBag(_bag(id: 'buf', buffer: true)), isFalse);
      expect(isCommissaryStockBag(_bag(id: 'dated', cookDay: DateTime(2026, 12, 14))), isFalse);
      expect(isCommissaryStockBag(_bag(id: 'fridge', location: 'fridge', status: 'thawing')), isFalse);
      expect(isCommissaryStockBag(_bag(id: 'used', status: 'used')), isFalse);
      expect(isCommissaryStockBag(_bag(id: 'del', deleted: true)), isFalse);
      expect(isCommissaryStockBag(_bag(id: 'manual', dishId: null)), isFalse);
    });

    test('countCommissaryStockByDish groups counts by dishId', () {
      final counts = countCommissaryStockByDish([
        _bag(id: 's1', dishId: 'd1'),
        _bag(id: 's2', dishId: 'd1'),
        _bag(id: 's3', dishId: 'd2'),
        _bag(id: 'buf', dishId: 'd2', buffer: true),
        _bag(id: 'dated', dishId: 'd1', cookDay: DateTime(2026, 12, 14)),
      ]);
      expect(counts, {'d1': 2, 'd2': 1});
    });
  });

  group('planThawWave (TTC-safe 2-3 day thaw rotation)', () {
    test('separates moveNow vs holdForNightBefore consistently with thawedUseBy', () {
      final bags = [
        // Raw seafood: day+1 moves now; day+2 and day+3 hold for night before (TTC 1-day max)
        _bag(id: 'fish1', protein: 'Fish', cookDay: DateTime(2026, 12, 12)),
        _bag(id: 'shrimp2', protein: 'Shrimp', cookDay: DateTime(2026, 12, 13)),
        _bag(id: 'seafood3', protein: 'Seafood', cookDay: DateTime(2026, 12, 14)),
        // Chicken: day+1 and day+2 move now; day+3 holds
        _bag(id: 'chk2', protein: 'Chicken', cookDay: DateTime(2026, 12, 13)),
        _bag(id: 'chk3', protein: 'Chicken', cookDay: DateTime(2026, 12, 14)),
        // Red meat (raw): day+2 moves now; day+3 holds so thawedUseBy (2d) never expires before dinner
        _bag(id: 'beef2', protein: 'Beef', cookDay: DateTime(2026, 12, 13)),
        _bag(id: 'lamb3', protein: 'Lamb', cookDay: DateTime(2026, 12, 14)),
        // Cooked braise: thawedUseBy is 3 days, so day+3 moves now
        _bag(id: 'cooked3', protein: 'Beef', label: 'Cooked beef braise', cookDay: DateTime(2026, 12, 14)),
        // Outside window or not frozen/scheduled: ignored
        _bag(id: 'today0', protein: 'Chicken', cookDay: DateTime(2026, 12, 11)),
        _bag(id: 'far4', protein: 'Chicken', cookDay: DateTime(2026, 12, 15)),
        _bag(id: 'stock', protein: 'Chicken', cookDay: null),
        _bag(id: 'fridge1', protein: 'Chicken', cookDay: DateTime(2026, 12, 12), location: 'fridge', status: 'thawing'),
      ];

      final wave = planThawWave(bags, today);
      expect(wave.moveNow.map((b) => b.id).toSet(), {'fish1', 'chk2', 'beef2', 'cooked3'});
      expect(wave.holdForNightBefore.map((b) => b.id).toSet(), {'shrimp2', 'seafood3', 'chk3', 'lamb3'});

      // Every moveNow bag has no thawWarning on today
      for (final b in wave.moveNow) {
        expect(thawWarning(b, today), isNull, reason: '${b.id} should move cleanly without warning');
      }
    });
  });

  group('planBagFixes commissary stock claiming', () {
    test('claims oldest packed commissary stock bag for open planned dinner when enabled', () {
      final tue = DateTime(2026, 12, 15);
      final wed = DateTime(2026, 12, 16);
      final older = _bag(id: 's-old', dishId: 'd1', packedOn: DateTime(2026, 12, 1));
      final newer = _bag(id: 's-new', dishId: 'd1', packedOn: DateTime(2026, 12, 5));

      final fixes = planBagFixes([newer, older], [_dinner(tue, 'd1')], today: today);
      expect(fixes.length, 1);
      expect((fixes.single.bagId, fixes.single.newCookDay, fixes.single.fromSpare), ('s-old', tue, false));

      // Disabled when claimCommissaryStock: false
      expect(planBagFixes([newer, older], [_dinner(tue, 'd1')], today: today, claimCommissaryStock: false), isEmpty);

      // Spares from plan edits still claim before commissary stock
      final spare = _bag(id: 'sp', dishId: 'd1', buffer: true, packedOn: DateTime(2026, 12, 8));
      final withSpare = planBagFixes(
        [spare, older],
        [_dinner(tue, 'd1'), _dinner(wed, 'd1')],
        today: today,
        spareFrom: {'sp': tue},
      );
      expect(withSpare.map((f) => (f.bagId, f.newCookDay, f.fromSpare)).toList(), [
        ('sp', tue, true),
        ('s-old', wed, false),
      ]);
    });
  });

  group('FreezerRepository wave & stock counts', () {
    late AppDatabase db;
    late FreezerRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = FreezerRepository(db);
    });
    tearDown(() => db.close());

    test('moveWaveToFridge moves eligible bags and commissaryStockCounts counts unscheduled bags', () async {
      final id1 = await repo.insertNew(NewBag(
        dishId: 'd1',
        label: 'Chicken · Shish',
        protein: 'Chicken',
        treatment: 'Shish',
        cookDay: DateTime(2026, 12, 12),
        packedOn: today,
        useBy: DateTime(2027, 3, 1),
        location: 'freezer',
        status: 'frozen',
      ));
      final id2 = await repo.insertNew(NewBag(
        dishId: 'd2',
        label: 'Fish · Grilled',
        protein: 'Fish',
        treatment: 'Grilled',
        cookDay: DateTime(2026, 12, 12),
        packedOn: today,
        useBy: DateTime(2027, 3, 1),
        location: 'freezer',
        status: 'frozen',
      ));
      // Commissary stock bag (no cookDay)
      await repo.insertNew(NewBag(
        dishId: 'd1',
        label: 'Chicken · Shish',
        protein: 'Chicken',
        treatment: 'Shish',
        cookDay: null,
        packedOn: today,
        useBy: DateTime(2027, 3, 1),
        location: 'freezer',
        status: 'frozen',
      ));

      expect(await repo.commissaryStockCounts(), {'d1': 1});
      final moved = await repo.moveWaveToFridge([id1, id2], now: today);
      expect(moved, 2);
      final b1 = (await repo.byId(id1))!;
      final b2 = (await repo.byId(id2))!;
      expect((b1.location, b1.status), ('fridge', 'thawing'));
      expect((b2.location, b2.status), ('fridge', 'thawing'));
    });
  });

  group('FreezerScreen thaw wave card & commissary chip', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    });
    tearDown(() => db.close());

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 120));
      }
    }

    testWidgets('shows thaw rotation card, TTC hold note, commissary chip, and moves wave on tap', (t) async {
      await t.runAsync(() async {
        await db.into(db.dishes).insert(DishesCompanion.insert(
              id: 'd-chk',
              name: 'Shish tawook',
              nameAr: const Value('شيش طاووق'),
              mealType: 'dinner',
              proteinType: const Value('chicken'),
            ));
        await db.into(db.dishes).insert(DishesCompanion.insert(
              id: 'd-fish',
              name: 'Grilled sea bream',
              nameAr: const Value('دنيس مشوي'),
              mealType: 'dinner',
              proteinType: const Value('fish'),
            ));
        await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
              id: 'b-chk',
              dishId: const Value('d-chk'),
              label: 'Chicken · Shish tawook',
              protein: const Value('Chicken'),
              treatment: const Value('Shish tawook'),
              cookDay: Value(DateTime(2026, 12, 12)),
              packedOn: today,
              useBy: Value(DateTime(2027, 3, 1)),
            ));
        await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
              id: 'b-fish-hold',
              dishId: const Value('d-fish'),
              label: 'Fish · Grilled sea bream',
              protein: const Value('Fish'),
              treatment: const Value('Grilled sea bream'),
              cookDay: Value(DateTime(2026, 12, 13)),
              packedOn: today,
              useBy: Value(DateTime(2027, 3, 1)),
            ));
        await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
              id: 'b-stock',
              dishId: const Value('d-chk'),
              label: 'Chicken · Shish tawook (stock)',
              protein: const Value('Chicken'),
              treatment: const Value('Shish tawook'),
              cookDay: const Value(null),
              packedOn: today,
              useBy: Value(DateTime(2027, 3, 1)),
            ));
      });

      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 11, 12), size: const Size(420, 1800));
      await settle(t);

      expect(find.byIcon(Icons.inventory_2_outlined), findsWidgets);
      expect(find.byKey(const Key('thaw-wave-card')), findsOneWidget);
      expect(find.text('2-3 Day Thaw Rotation'), findsOneWidget);
      expect(find.text('Move wave to fridge (1)'), findsOneWidget);
      expect(find.textContaining('Raw seafood thaws the night before only'), findsOneWidget);
      expect(find.text('Commissary stock'), findsOneWidget);

      await t.tap(find.byKey(const Key('move-wave-to-fridge')));
      await settle(t);

      final chk = await (db.select(db.freezerBags)..where((b) => b.id.equals('b-chk'))).getSingle();
      final fish = await (db.select(db.freezerBags)..where((b) => b.id.equals('b-fish-hold'))).getSingle();
      expect((chk.location, chk.status), ('fridge', 'thawing'));
      expect((fish.location, fish.status), ('freezer', 'frozen'));
      await unmountAll(t);
    });

    testWidgets('Arabic mode thaw wave card and commissary chip contain no Latin letters', (t) async {
      await t.runAsync(() async {
        await db.into(db.dishes).insert(DishesCompanion.insert(
              id: 'd-chk',
              name: 'Shish tawook',
              nameAr: const Value('شيش طاووق'),
              mealType: 'dinner',
              proteinType: const Value('chicken'),
            ));
        await db.into(db.dishes).insert(DishesCompanion.insert(
              id: 'd-fish',
              name: 'Grilled sea bream',
              nameAr: const Value('دنيس مشوي'),
              mealType: 'dinner',
              proteinType: const Value('fish'),
            ));
        await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
              id: 'b-chk',
              dishId: const Value('d-chk'),
              label: 'Chicken · Shish tawook',
              protein: const Value('Chicken'),
              treatment: const Value('Shish tawook'),
              cookDay: Value(DateTime(2026, 12, 12)),
              packedOn: today,
              useBy: Value(DateTime(2027, 3, 1)),
            ));
        await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
              id: 'b-fish-hold',
              dishId: const Value('d-fish'),
              label: 'Fish · Grilled sea bream',
              protein: const Value('Fish'),
              treatment: const Value('Grilled sea bream'),
              cookDay: Value(DateTime(2026, 12, 13)),
              packedOn: today,
              useBy: Value(DateTime(2027, 3, 1)),
            ));
        await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
              id: 'b-stock',
              dishId: const Value('d-chk'),
              label: 'Chicken · Shish tawook',
              protein: const Value('Chicken'),
              treatment: const Value('Shish tawook'),
              cookDay: const Value(null),
              packedOn: today,
              useBy: Value(DateTime(2027, 3, 1)),
            ));
      });

      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 11, 12), arabic: true, size: const Size(420, 1800));
      await settle(t);

      final latin = RegExp(r'[A-Za-z]{2,}');
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        final s = w.data ?? w.textSpan?.toPlainText() ?? '';
        expect(latin.hasMatch(s), isFalse, reason: 'Unexpected Latin text in Arabic mode: $s');
      }
      await unmountAll(t);
    });
  });
}
