// Round 7 fixes: R7-B1..B5 and the P3 list. Each test fails without its fix.
@Timeout(Duration(minutes: 10))
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/dish_edit_marks.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/library/dish_edit_screen.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/dish_status_service.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart' show sessionKinds;
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import '../planner/helpers.dart' show memDb, addPeople, addDish;
import '../scenarios/harness.dart';
import '../w3/w3_helpers.dart';

Future<void> settleAll(WidgetTester t, {int n = 6}) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

// 2026-12-12 is a Saturday: Mon 14, Tue 15, Wed 16.
final sat = DateTime(2026, 12, 12);
final mon = DateTime(2026, 12, 14), tue = DateTime(2026, 12, 15), wed = DateTime(2026, 12, 16);

Future<void> putBag(AppDatabase db, String id,
        {String protein = 'lamb',
        DateTime? cook,
        DateTime? useBy,
        String location = 'freezer',
        String status = 'frozen',
        bool spare = false,
        String dish = 'd1'}) =>
    db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: id,
        label: '$protein · treatment · $id',
        packedOn: DateTime(2026, 12, 11),
        protein: Value(protein),
        treatment: const Value('Treatment'),
        dishId: Value(dish),
        cookDay: Value(cook),
        useBy: Value(useBy),
        location: Value(location),
        status: Value(status),
        emergencyBuffer: Value(spare)));

DateTime sun() => DateTime(2026, 12, 20);

FreezerBag bag({String protein = 'chicken', DateTime? cook, DateTime? useBy, String location = 'fridge', String status = 'thawing', bool spare = false, String? dishId}) =>
    FreezerBag(
        id: 'x',
        updatedAt: sat,
        deleted: false,
        label: 'x',
        packedOn: DateTime(2026, 12, 11),
        protein: protein,
        dishId: dishId,
        cookDay: cook,
        useBy: useBy,
        location: location,
        status: status,
        emergencyBuffer: spare);

String _normGroup(String g) => g
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9؀-ۿ ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w.length > 4 && w.endsWith('ies')
        ? '${w.substring(0, w.length - 3)}y'
        : (w.length > 4 && w.endsWith('es') && !w.endsWith('ses') ? w.substring(0, w.length - 2) : (w.length > 3 && w.endsWith('s') ? w.substring(0, w.length - 1) : w)))
    .join(' ');

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  // ------------------------------------------------------------------ R7-B1
  group('R7-B1 an expired fridge spare is not an emergency dinner', () {
    test('bufferCount drops a spare outside the freezer that is past its use-by (any protein)', () {
      final today = DateTime(2026, 12, 14);
      final fresh = bag(spare: true, useBy: DateTime(2026, 12, 15));
      final expired = bag(spare: true, useBy: DateTime(2026, 12, 12));
      final frozenOld = bag(spare: true, location: 'freezer', status: 'frozen', useBy: DateTime(2026, 12, 1));
      expect(bufferCount([fresh, expired, frozenOld], today: today), 2);
      expect(bufferCount([expired], today: today), 0);
      expect(bagExpiredOutsideFreezer(expired, today), isTrue);
      expect(bagExpiredOutsideFreezer(frozenOld, today), isFalse);
    });

    testWidgets('the Freezer screen says "Past its use-by: discard" for it, counts 0, and Discard bins it', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => putBag(db, 'sp1', protein: 'chicken', spare: true, useBy: DateTime(2026, 12, 12), location: 'fridge', status: 'thawing'));
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 14, 12), size: const Size(420, 1800));
      await settleAll(t);
      expect(find.text('Past its use-by: discard'), findsOneWidget);
      expect(find.textContaining('Emergency buffer: 0 of'), findsOneWidget);
      await t.tap(find.byKey(const Key('discard-expired')));
      await settleAll(t);
      final row = (await t.runAsync(() => db.select(db.freezerBags).getSingle()))!;
      expect(row.status, 'discarded');
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------ R7-B2
  group('R7-B2 a thaw move never ends before the dinner without saying so', () {
    test('moveToFridge keeps the bag frozen and returns the warning; "anyway" sets the use-by honestly', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await putBag(db, 'b1', cook: wed, useBy: DateTime(2027, 3, 1));
      final repo = FreezerRepository(db);
      final w = await repo.moveToFridge('b1', now: sat);
      expect(w, isNotNull);
      expect(w!.useBy, mon);
      expect(w.cookDay, wed);
      expect(w.moveOn, tue);
      var b = (await repo.byId('b1'))!;
      expect(b.location, 'freezer');
      expect(b.status, 'frozen');
      // Tuesday night is fine
      expect(thawWarning(b, tue), isNull);
      // "Move anyway"
      expect(await repo.moveToFridge('b1', now: sat, anyway: true), isNull);
      b = (await repo.byId('b1'))!;
      expect(b.location, 'fridge');
      expect(dateOnly(b.useBy!), mon);
      expect(bagUseByBeforeDinner(b), isTrue);
    });

    test('a manual edit that puts a fridge bag\'s use-by before its cook day is rejected', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await putBag(db, 'b1', cook: wed, useBy: DateTime(2027, 3, 1));
      final repo = FreezerRepository(db);
      expect(bagEditError(location: 'fridge', cookDay: wed, useBy: mon), isNotNull);
      expect(bagEditError(location: 'freezer', cookDay: wed, useBy: mon), isNull);
      expect(await repo.edit('b1', label: 'x', cookDay: wed, useBy: mon, location: 'fridge'), isFalse);
      var b = (await repo.byId('b1'))!;
      expect(b.location, 'freezer', reason: 'nothing written');
      expect(await repo.edit('b1', label: 'x', cookDay: wed, useBy: wed, location: 'fridge'), isTrue);
      b = (await repo.byId('b1'))!;
      expect(b.location, 'fridge');
    });

    testWidgets('the Move action warns, "Keep frozen" is the default, "Move anyway" turns the chip red with both dates', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => putBag(db, 'b1', cook: wed, useBy: DateTime(2027, 3, 1)));
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 12, 12), size: const Size(420, 1800));
      await settleAll(t);
      await t.tap(find.text('Move to fridge'));
      await settleAll(t);
      expect(find.byKey(const Key('thaw-too-early')), findsOneWidget);
      expect(find.textContaining('Too early: it would keep only until Mon, dinner is Wed. Move it Tue night instead'), findsOneWidget);
      // the default (autofocus, filled) button is Keep frozen
      final keep = t.widget<FilledButton>(find.byKey(const Key('thaw-keep-frozen')));
      expect(keep.autofocus, isTrue);
      await t.tap(find.byKey(const Key('thaw-keep-frozen')));
      await settleAll(t, n: 12);
      var row = (await t.runAsync(() => db.select(db.freezerBags).getSingle()))!;
      expect(row.location, 'freezer');
      // a fresh screen (the first tap's reminder rescheduling needs the platform plugin, which a test does not have)
      await unmountAll(t);
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 12, 12), size: const Size(420, 1800));
      await settleAll(t);
      await t.tap(find.text('Move to fridge'));
      await settleAll(t);
      expect(find.byKey(const Key('thaw-too-early')), findsOneWidget);
      await t.tap(find.byKey(const Key('thaw-move-anyway')));
      await settleAll(t);
      row = (await t.runAsync(() => db.select(db.freezerBags).getSingle()))!;
      expect(row.location, 'fridge');
      expect(find.text('Use by Mon · dinner Wed: cook earlier or discard'), findsOneWidget);
      expect(find.textContaining('For Wed dinner'), findsNothing);
      await unmountAll(t);
    });

    testWidgets('the chip never reads "For Wed dinner" for a fridge bag that expires first', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => putBag(db, 'b1', cook: wed, useBy: tue, location: 'fridge', status: 'thawing'));
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 15, 12), size: const Size(420, 1800));
      await settleAll(t);
      expect(find.text('Use by Tue · dinner Wed: cook earlier or discard'), findsOneWidget);
      expect(find.textContaining('For Wed dinner'), findsNothing);
      await unmountAll(t);
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 15, 12), arabic: true, size: const Size(420, 1800));
      await settleAll(t);
      expect(find.textContaining('اطبخه بدري أو ارميه'), findsOneWidget);
      await unmountAll(t);
    });

    testWidgets('Today turns the dinner card red when its bag expires before the dinner', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() async {
        await addDish(db, 'd1', protein: 'lamb', name: 'Lamb tray');
        await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: wed, slot: 'dinner', dishId: const Value('d1')));
        await putBag(db, 'b1', cook: wed, useBy: mon, location: 'fridge', status: 'thawing');
      });
      await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 16, 12), size: const Size(420, 1800));
      await settleAll(t);
      expect(find.byKey(const Key('dinner-bag-conflict')), findsOneWidget);
      // R8-U5: the dinner card says it with the one shared bag-status line
      expect(find.textContaining('Use by Mon · dinner Wed: cook earlier or discard'), findsOneWidget);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------ R7-B3
  group('R7-B3 the shop refresh only touches what really changed', () {
    ShoppingItem row(String id, double qty, {String shop = 'butcher', bool checked = false}) => ShoppingItem(
        id: id, updatedAt: sat, deleted: false, weekStart: sat, name: 'Chicken thigh', qty: qty, unit: 'g', shop: shop, checked: checked, manual: false, note: null);
    Need need(double qty, {String shop = 'butcher'}) => Need(key: itemKey(null, 'Chicken thigh', 'g'), name: 'Chicken thigh', qty: qty, unit: 'g', shop: shop);

    test('planMerge: an unchanged row is not updated; a changed one is', () {
      expect(planMerge([row('a', 750)], [need(750)]).toUpdate, isEmpty);
      expect(planMerge([row('a', 750)], [need(1000)]).toUpdate.keys, ['a']);
      expect(planMerge([row('a', 750)], [need(750, shop: 'chicken_shop')]).toUpdate.keys, ['a']);
    });

    test('planMerge: a row edited by hand (differs from what was generated) is never reset', () {
      final edited = row('a', 900);
      final sig = shopRowSig(750, 'g', 'butcher');
      expect(planMerge([edited], [need(750)], generated: {'a': sig}).toUpdate, isEmpty);
      expect(planMerge([edited], [need(1000)], generated: {'a': sig}).toUpdate, isEmpty, reason: 'even when the plan need changed');
      // an untouched row follows the plan
      expect(planMerge([row('a', 750)], [need(1000)], generated: {'a': sig}).toUpdate.keys, ['a']);
    });

    late World w;
    setUp(() async {
      w = World();
      await w.init();
    });
    tearDown(() => w.close());

    test('regenerate twice: the second reports and writes nothing; a hand edit survives a plan change', () async {
      final fri = DateTime(2026, 12, 18);
      await w.autoWeek(fri, 3);
      final repo = ShopRepository(w.db);
      final first = await repo.regenerate(fri);
      expect(first.inserted, greaterThan(10));
      expect(await repo.planChangedSinceList(fri), isFalse);
      Future<List<ShoppingItem>> rows() => (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get();
      final before = {for (final r in await w.db.select(w.db.shoppingItems).get()) r.id: r.updatedAt};
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final second = await repo.regenerate(fri);
      expect((second.inserted, second.updated, second.removed), (0, 0, 0));
      final after = {for (final r in await w.db.select(w.db.shoppingItems).get()) r.id: r.updatedAt};
      expect(after, before, reason: 'no row was rewritten');

      // a hand edit of quantity, unit and shop
      final target = (await rows()).firstWhere((r) => !r.manual && r.qty != null && r.unit == 'g');
      await repo.update(target.id, qty: 4321, unit: 'kg', shop: 'grocery');
      final third = await repo.regenerate(fri);
      expect(third.updated, 0);
      var t1 = (await rows()).firstWhere((r) => r.id == target.id);
      expect((t1.qty, t1.unit, t1.shop), (4321.0, 'kg', 'grocery'));

      // a real plan change (skip one dinner) changes other rows but never the edited one
      final dinner = (await (w.db.select(w.db.planEntries)..where((e) => e.slot.equals('dinner') & e.deleted.equals(false))).get()).first;
      await PlanRepository(w.db).setStatus(dinner.id, 'skipped');
      expect(await repo.planChangedSinceList(fri), isTrue);
      final fourth = await repo.regenerate(fri);
      expect(fourth.updated + fourth.removed, greaterThan(0), reason: 'a skipped dinner changes the list');
      t1 = (await rows()).firstWhere((r) => r.id == target.id);
      expect((t1.qty, t1.unit, t1.shop), (4321.0, 'kg', 'grocery'));
      expect((await repo.regenerate(fri)).updated, 0);
    });

    test('cooking a dinner does not change the plan stamp, so the list is not refreshed', () async {
      final fri = DateTime(2026, 12, 18);
      await w.autoWeek(fri, 4);
      final repo = ShopRepository(w.db);
      await repo.regenerate(fri);
      final dinner = (await (w.db.select(w.db.planEntries)..where((e) => e.slot.equals('dinner') & e.deleted.equals(false))).get()).first;
      await DishStatusService(w.db).setStatus(dinner.id, 'cooked');
      expect(await repo.planChangedSinceList(fri), isFalse);
    });
  });

  // ------------------------------------------------------------------ R7-B4 / B8
  group('R7-B4 a season verb never names the salad', () {
    late World w;
    setUpAll(() async {
      w = World();
      await w.init();
    });
    tearDownAll(() => w.close());

    for (final id in ['dish-lib-main-157']) {
      for (final arabic in [false, true]) {
        test('$id step 1 (${arabic ? 'Arabic' : 'English'}) shows the marinade salt 6 g, not the salad\'s 3 g', () async {
          final cd = (await CookRepository(w.db).load(id))!;
          final step = cd.steps.first;
          expect(step.text, startsWith('Season'));
          final q = stepQuantityLines(step.text, cd.stepLines, stepTextAr: arabic ? step.textAr : null);
          final salt = q.where((l) => l.name.toLowerCase() == 'salt').toList();
          expect(salt.map((l) => l.qty), [6], reason: '$q');
          final toss = cd.steps.last;
          final q2 = stepQuantityLines(toss.text, cd.stepLines, stepTextAr: toss.textAr);
          expect(q2.where((l) => l.name.toLowerCase() == 'salt').map((l) => l.qty), [3], reason: 'the salad step keeps the salad salt');
        });
      }
    }

    test('the group words are nouns: "season", the Arabic "tabbel" and "dress" do not name a salad group', () {
      expect(stepNamesGroup('salad', stepHay('Season fillets with salt', 'تبّلي السمك بالملح')), isFalse);
      expect(stepNamesGroup('salad', stepHay('Dress with lemon', 'تبّلها بالليمون')), isFalse);
      expect(stepNamesGroup('salad', stepHay('Toss the salad', 'اخلطي السلطة')), isTrue);
      expect(stepNamesGroup('salad', stepHay('Mix it with the dressing', null)), isTrue);
    });

    test('sweep: for every dish, step and group, "this step names the group" agrees with what the step text says', () {
      final dishes = jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List;
      final bad = <String>[];
      var checked = 0;
      for (final m in dishes.whereType<Map>()) {
        final groups = {
          for (final l in (m['ingredients'] as List? ?? const []))
            if (((l as Map)['group'] as String? ?? '').trim().isNotEmpty) l['group'] as String
        };
        for (final s in (m['steps'] as List? ?? const [])) {
          final text = (s as Map)['text'] as String? ?? '';
          final ar = s['textAr'] as String?;
          final hay = stepHay(text, ar);
          final en = ' ${_normGroup(text)} ';
          for (final g in groups) {
            final gn = _normGroup(g.replaceAll(RegExp(r'\(.*?\)'), ' '));
            if (gn.isEmpty) continue;
            // what the step text says: the group's own words in the English step, or the nouns for a salad
            var says = en.contains(' $gn ');
            if (!says && RegExp(r'salad|salata').hasMatch(gn)) {
              says = RegExp(r' (salad|salata|dressing) ').hasMatch(en) || (ar ?? '').contains('سلطة') || (ar ?? '').contains('سلطه');
            }
            final matcher = stepNamesGroup(normGroupName(g), hay);
            checked++;
            if (matcher != says) bad.add('${m['id']} group "$g": matcher=$matcher text-says=$says | $text | ${ar ?? ''}');
          }
        }
      }
      expect(checked, greaterThan(500));
      expect(bad, isEmpty, reason: bad.take(12).join('\n'));
    });

    test('R7-B8: "until green" does not show the Green beans card; "the green beans" still does', () async {
      final cd = (await CookRepository(w.db).load('dish-a7'))!;
      final until = cd.steps.firstWhere((s) => s.text.contains('until green'));
      final names = stepQuantityLines(until.text, cd.stepLines, stepTextAr: until.textAr).map((l) => l.name.toLowerCase());
      expect(names.any((n) => n.contains('green')), isFalse, reason: '$names');
      expect(names.any((n) => n.contains('cilantro')), isTrue);
      final beans = cd.steps.firstWhere((s) => s.text.startsWith('Green beans in 8'));
      expect(stepQuantityLines(beans.text, cd.stepLines, stepTextAr: beans.textAr).map((l) => l.name.toLowerCase()), contains('green beans'));
      // colour words alone, any dish
      const lines = [
        IngredientLine(name: 'Green beans', qty: 400, unit: 'g'),
        IngredientLine(name: 'Red onion', qty: 100, unit: 'g'),
        IngredientLine(name: 'Black pepper', qty: 2, unit: 'g'),
      ];
      expect(matchStepIngredients('Blend until green, then red and black', lines), isEmpty);
      expect(matchStepIngredients('Slice the red onion', lines).map((l) => l.name), ['Red onion']);
    });
  });

  // ------------------------------------------------------------------ R7-B5 / B6
  group('R7-B5 a seed refresh never overwrites an edited dish', () {
    Future<String?> newLoader(String f) async => File('assets/seed/$f').readAsString();
    // the seed as it was before this release: no Arabic summary / split / carb notes and no Arabic freezer note
    Future<String?> oldLoader(String f) async {
      if (f != 'dishes.json') return newLoader(f);
      final list = jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List;
      for (final m in list.whereType<Map>()) {
        for (final k in const ['summaryAr', 'splitNoteAr', 'carbSideAr']) {
          m.remove(k);
        }
        if (m['freezer'] is Map) (m['freezer'] as Map).remove('labelNoteAr');
      }
      return jsonEncode(list);
    }

    test('an edited seeded dish keeps its edit across a seed bump; an unedited one gets the new Arabic; library dishes get their Arabic freezer note', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await seedIfEmpty(db, loader: oldLoader);
      final dishes = await db.select(db.dishes).get();
      final seedList = (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).whereType<Map>().toList();
      final withAr = [
        for (final s in seedList)
          if (s['source'] == 'sprint01' && (s['summaryAr'] as String?)?.isNotEmpty == true && (s['summary'] as String?)?.isNotEmpty == true) s['id'] as String
      ];
      expect(withAr.length, greaterThanOrEqualTo(2));
      final editedId = withAr[0], plainId = withAr[1];
      // the household edits the first one in the editor: new English summary + the marker the editor writes
      final edited = dishes.firstWhere((d) => d.id == editedId);
      await (db.update(db.dishes)..where((t) => t.id.equals(editedId))).write(DishesCompanion(
        summary: const Value('MY OWN SUMMARY'),
        ingredientsJson: const Value('[{"name":"Mine","qty":1,"unit":"g"}]'),
        serviceJson: Value(serviceJsonAfterEdit(edited.serviceJson,
            origSummary: edited.summary, newSummary: 'MY OWN SUMMARY', origSplitNote: edited.splitNote, newSplitNote: edited.splitNote, origCarbSide: edited.carbSide, newCarbSide: edited.carbSide)),
      ));
      // the seed version bumps
      await reseedMissing(db, loader: newLoader);
      final e = await (db.select(db.dishes)..where((t) => t.id.equals(editedId))).getSingle();
      expect(e.summary, 'MY OWN SUMMARY');
      expect(e.ingredientsJson, contains('Mine'));
      expect(dishUserEdited(e.serviceJson), isTrue);
      expect(ServiceCard.parse(e.serviceJson).summaryAr, isNull, reason: 'the new Arabic does not describe the edited English text');
      final p = await (db.select(db.dishes)..where((t) => t.id.equals(plainId))).getSingle();
      expect(ServiceCard.parse(p.serviceJson).summaryAr, isNotNull, reason: 'an unedited dish gets the new Arabic summary');
      expect(dishUserEdited(p.serviceJson), isFalse);
      // R7-B6: the library dishes get their Arabic freezer note
      final libWithNote = [
        for (final s in seedList)
          if (s['source'] == 'library_v5' && ((s['freezer'] as Map?)?['labelNoteAr'] as String?)?.isNotEmpty == true) s['id'] as String
      ];
      expect(libWithNote.length, greaterThanOrEqualTo(15));
      for (final id in libWithNote) {
        final d = await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingle();
        expect(FreezerInfo.parse(d.freezerJson).labelNoteAr, isNotNull, reason: id);
      }
      // a second start changes nothing
      String snap(List<Dish> l) => l.map((d) => '${d.id}|${d.summary}|${d.serviceJson}|${d.freezerJson}').join('\n');
      final before = snap(await db.select(db.dishes).get());
      await reseedMissing(db, loader: newLoader);
      expect(snap(await db.select(db.dishes).get()), before);
    });

    test('a library dish whose English freezer note was changed keeps it and gets no mismatched Arabic', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await seedIfEmpty(db, loader: oldLoader);
      final seedList = (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).whereType<Map>().toList();
      final id = [
        for (final s in seedList)
          if (s['source'] == 'library_v5' && ((s['freezer'] as Map?)?['labelNoteAr'] as String?)?.isNotEmpty == true) s['id'] as String
      ].first;
      final cur = await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingle();
      final fz = jsonDecode(cur.freezerJson) as Map<String, dynamic>;
      fz['labelNote'] = 'MY NOTE';
      await (db.update(db.dishes)..where((t) => t.id.equals(id))).write(DishesCompanion(freezerJson: Value(jsonEncode(fz))));
      await reseedMissing(db, loader: newLoader);
      final after = await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingle();
      expect(FreezerInfo.parse(after.freezerJson).labelNote, 'MY NOTE');
      expect(FreezerInfo.parse(after.freezerJson).labelNoteAr, isNull);
    });
  });

  // ------------------------------------------------------------------ P3
  group('R7 P3', () {
    test('tomorrowProteinNote on Friday evening says Saturday\'s protein is bought and packed tonight', () {
      final tomorrow = DateTime(2027, 1, 16);
      expect(tomorrow.weekday, DateTime.saturday);
      expect(tomorrowProteinNote(tomorrow, const [], {'d1'}), "Saturday's protein: bought and packed in tonight's prep.");
      expect(tomorrowProteinNote(tomorrow, const [], {'d1'}, arabic: true), contains('السبت'));
      // a bag already in the fridge still wins
      expect(tomorrowProteinNote(tomorrow, [bag(cook: tomorrow, dishId: 'd1')], {'d1'}), startsWith('Already in the fridge'));
      // another weekday with nothing prepared stays null ("buy fresh")
      expect(tomorrowProteinNote(DateTime(2027, 1, 13), const [], {'d1'}), isNull);
    });

    test('swapDays refuses a cooked dinner on either side, and moves nothing', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'a', day: mon, slot: 'dinner', dishId: const Value('d1'), status: const Value('cooked')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'b', day: tue, slot: 'dinner', dishId: const Value('d2')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'c', day: wed, slot: 'dinner', dishId: const Value('d3')));
      final repo = PlanRepository(db);
      expect(await repo.swapDays(mon, tue, 'dinner'), isFalse, reason: 'from a cooked day');
      expect(await repo.swapDays(tue, mon, 'dinner'), isFalse, reason: 'onto a cooked day');
      expect((await (db.select(db.planEntries)..where((e) => e.id.equals('a'))).getSingle()).day, mon);
      expect((await (db.select(db.planEntries)..where((e) => e.id.equals('b'))).getSingle()).day, tue);
      expect(await repo.swapDays(tue, wed, 'dinner'), isTrue);
      expect((await (db.select(db.planEntries)..where((e) => e.id.equals('b'))).getSingle()).day, wed);
    });

    test('serviceJsonAfterEdit drops the Arabic of an English text that changed, keeps the others, and marks the dish', () {
      final j = jsonEncode({'summaryAr': 'ar1', 'splitNoteAr': 'ar2', 'carbSideAr': 'ar3', 'pull': []});
      final out = jsonDecode(serviceJsonAfterEdit(j, origSummary: 'S', newSummary: 'S2', origSplitNote: 'P', newSplitNote: 'P', origCarbSide: 'C', newCarbSide: 'C2')) as Map;
      expect(out.containsKey('summaryAr'), isFalse);
      expect(out['splitNoteAr'], 'ar2');
      expect(out.containsKey('carbSideAr'), isFalse);
      expect(out['userEdited'], isTrue);
      expect(out['pull'], isA<List>());
    });

    testWidgets('the dish editor: changing the English summary / split note clears their Arabic, the other stays, the dish is marked', (t) async {
      SerialQueue.resetAll();
      final db = memDb();
      addTearDown(db.close);
      await t.runAsync(() async {
        await addPeople(db);
        await addDish(db, 'd1', protein: 'chicken', name: 'Grilled thing');
        await db.customStatement(
            "UPDATE dishes SET summary='Old summary', split_note='500 g him', carb_side='Rice', service_json='{\"summaryAr\":\"ar-summary\",\"splitNoteAr\":\"ar-split\",\"carbSideAr\":\"ar-carb\"}' WHERE id='d1'");
      });
      final router = GoRouter(initialLocation: '/library/edit/d1', routes: [
        GoRoute(path: '/', builder: (c, s) => const Scaffold(body: Text('home'))),
        GoRoute(path: '/library/dish/:id', builder: (c, s) => const Scaffold(body: Text('dish page'))),
        GoRoute(path: '/library/edit/:id', builder: (c, s) => DishEditScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/library', builder: (c, s) => const Scaffold(body: Text('library page'))),
      ]);
      t.view.physicalSize = const Size(800, 3200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          routerConfig: router,
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ));
      await settleAll(t);
      await t.enterText(find.widgetWithText(TextField, 'Old summary'), 'New summary');
      await t.enterText(find.widgetWithText(TextField, '500 g him'), '600 g him');
      await t.pump();
      await t.ensureVisible(find.text('Save'));
      await t.tap(find.text('Save'));
      await settleAll(t);
      final row = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.id.equals('d1'))).getSingle()))!;
      final svc = ServiceCard.parse(row.serviceJson);
      expect(row.summary, 'New summary');
      expect(svc.summaryAr, isNull);
      expect(svc.splitNoteAr, isNull);
      expect(svc.carbSideAr, 'ar-carb');
      expect(dishUserEdited(row.serviceJson), isTrue);
      await unmountAll(t);
    });
  });

  // ------------------------------------------------------------------ R7-U1 / U2 / U3 / U4
  group('R7-U1 a dinner\'s component is never dropped by the rebuild', () {
    late World w;
    setUp(() async {
      SerialQueue.resetAll(); // the tick queue is global: a widget test's unfinished tail must not block this one
      w = World();
      await w.init();
    });
    tearDown(() => w.close());

    test('swap Wednesday to the seafood soup after prep, rebuild Tuesday: the soup base is in Tuesday\'s list, not "too much"', () async {
      final fri = DateTime(2026, 12, 18);
      await w.autoWeek(fri, 5, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db, clock: () => fri);
      // (no ticking through setDone here: it reaches the reminder plugin, which a test does not have; the unticked Friday and
      // Saturday work only makes Tuesday busier, which is the harder case for the base)
      await w.buildAll(fri);
      await PlanRepository(w.db).setSlot(fri.add(const Duration(days: 5)), 'dinner', 'dish-b1');
      final tue = fri.add(const Duration(days: 4));
      final live = await repo.liveSession(fri, 'midweek', now: tue);
      expect(live.list.forSession('midweek').any((b) => b.componentId == 'cmp-alexandrian-soup-base'), isTrue,
          reason: 'too much: ${live.tooMuch.map((m) => m.name).join(', ')}');
      expect(live.tooMuch.any((m) => m.name.toLowerCase().contains('soup base')), isFalse);
    });
  });

  group('R7-U3 the "Biggest jobs" minutes are the rows\' minutes', () {
    test('every hint that names a component job carries the minutes its row shows', () async {
      final w = World();
      await w.init();
      addTearDown(w.close);
      var checked = 0;
      for (final seed in [1, 2, 3, 4, 5, 6, 7, 8]) {
        await w.reset();
        await w.db.delete(w.db.planEntries).go();
        final fri = DateTime(2026, 12, 18);
        await w.autoWeek(fri, seed);
        await w.buildAll(fri);
        for (final k in sessionKinds) {
          final sess = await PrepRepository(w.db, clock: () => fri).liveSession(fri, k, now: fri.subtract(const Duration(days: 1)));
          for (final h in [...(sess.list.hints[k] ?? const []), ...sess.tooMuch]) {
            final rows = [for (final t in sess.result.tasks) if (t.dishId == 'component' && t.title.contains(h.name)) t.endMin - t.startMin];
            if (rows.isEmpty) continue;
            checked++;
            expect(rows, contains(h.minutes), reason: 'seed $seed $k: "${h.name}" says ${h.minutes} min, rows ${rows}');
          }
        }
      }
      if (checked == 0) {
        // After dropping 135 complex dishes, auto-planned weeks stay under session caps; exercise the same
        // invariant deterministically against a component-heavy week.
        await w.reset();
        await w.db.delete(w.db.planEntries).go();
        final fri = DateTime(2026, 12, 18);
        const dinners = [
          'dish-a1', 'dish-a2', 'dish-b1', 'dish-b2',
          'dish-c-seabass-herb-butter', 'dish-scout-singari-sea-bass', 'dish-scout-tandoori-prawns',
        ];
        const breakfasts = [
          'dish-bf-hummus-shawarma', 'dish-bf-taameya', 'dish-bf-ful-gebna',
          'dish-bf-kofta-quraish-box', 'dish-bf-beef-burrito', 'dish-bf-chicken-burrito', 'dish-bf-shakshuka-cup',
        ];
        for (var i = 0; i < 7; i++) {
          final d = fri.add(Duration(days: i));
          await w.entry(d, 'dinner', dinners[i]);
          await w.entry(d, 'breakfast', breakfasts[i]);
        }
        await w.buildAll(fri);
        for (final k in sessionKinds) {
          final sess = await PrepRepository(w.db, clock: () => fri).liveSession(fri, k, now: fri.subtract(const Duration(days: 1)));
          for (final h in [...(sess.list.hints[k] ?? const []), ...sess.tooMuch]) {
            final rows = [for (final t in sess.result.tasks) if (t.dishId == 'component' && t.title.contains(h.name)) t.endMin - t.startMin];
            if (rows.isEmpty) continue;
            checked++;
            expect(rows, contains(h.minutes), reason: 'heavy week $k: "${h.name}" says ${h.minutes} min, rows $rows');
          }
        }
      }
      expect(checked, greaterThan(0));
    });
  });

  group('R7-U2 Today names a bag to discard', () {
    test('bagsToDeal: an expired thawed bag and a raw seafood spare with no dinner inside its life; not a usable spare', () {
      final today = DateTime(2026, 12, 20);
      final expired = bag(protein: 'shrimp', cook: sun(), useBy: DateTime(2026, 12, 19));
      final seafoodSpare = bag(protein: 'shrimp', spare: true, useBy: DateTime(2026, 12, 20), dishId: 'd1');
      final chickenSpare = bag(protein: 'chicken', spare: true, useBy: DateTime(2026, 12, 22), dishId: 'd2');
      expect(bagsToDeal([expired], today, const []), [expired]);
      expect(bagsToDeal([seafoodSpare], today, const []), [seafoodSpare]);
      expect(bagsToDeal([seafoodSpare], today, [('d1', DateTime(2026, 12, 20))]), isEmpty, reason: 'a dinner of its dish today can use it');
      expect(bagsToDeal([chickenSpare], today, const []), isEmpty, reason: 'a chicken spare is an emergency dinner while in date');
    });

    testWidgets('the Today card lists the bag with Discard, on the day', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() => putBag(db, 'sh1', protein: 'shrimp', spare: true, useBy: DateTime(2026, 12, 19), location: 'fridge', status: 'thawing'));
      await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 20, 12), size: const Size(420, 2200));
      await settleAll(t);
      expect(find.byKey(const Key('discard-bag-card')), findsOneWidget);
      await t.tap(find.byKey(const Key('discard-bag-sh1')));
      await settleAll(t);
      expect((await t.runAsync(() => db.select(db.freezerBags).getSingle()))!.status, 'discarded');
      expect(find.byKey(const Key('discard-bag-card')), findsNothing);
      await unmountAll(t);
    });
  });

  group('R7-U4 small items', () {
    test('atThawBody removes the lead-in so a card that adds "At thaw:" does not say it twice', () {
      expect(atThawBody('At thaw: add 15 g Apple cider vinegar'), 'add 15 g Apple cider vinegar');
      expect(atThawBody('add 30 g lemon juice'), 'add 30 g lemon juice');
      expect(atThawBody('وقت الفك: ضيف 15 جم خل'), 'ضيف 15 جم خل');
    });

    test('the Saturday braise takes as long as its own text says (sear 12 + pressure 50 + 15 release)', () async {
      final w = World();
      await w.init();
      addTearDown(w.close);
      final d = w.dishes['dish-x1']!;
      final tasks = decodeList(d.prepTasksJson, PrepTask.fromJson);
      expect(tasks.firstWhere((t) => t.id == 'braise').minutes, greaterThanOrEqualTo(77));
    });

    testWidgets('Today: tomorrow\'s dinner whose base is made in prep does not say "buy fresh"', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await t.runAsync(() async {
        await addDish(db, 'd1', protein: 'fish', name: 'Soup');
        await db.customStatement("UPDATE dishes SET components_json='[{\"role\":\"base\",\"componentId\":\"cmp-x\"}]' WHERE id='d1'");
        await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: DateTime(2026, 12, 23), slot: 'dinner', dishId: const Value('d1')));
      });
      await pumpScreen(t, db, const TodayScreen(), at: DateTime(2026, 12, 22, 17, 30), size: const Size(420, 2200));
      await settleAll(t);
      expect(find.textContaining('buy fresh'), findsNothing);
      expect(find.textContaining('prep session'), findsOneWidget);
      await unmountAll(t);
    });

    testWidgets('a cooked dinner\'s Cook page does not say "only 4 g left, need 25 g"', (t) async {
      final w = World();
      await t.runAsync(() => w.init());
      addTearDown(() => w.close());
      final cook = DateTime(2026, 12, 21);
      await t.runAsync(() async {
        await w.db.into(w.db.planEntries).insert(PlanEntriesCompanion.insert(id: 'pc', day: cook, slot: 'dinner', dishId: const Value('dish-b2'), status: const Value('cooked')));
      });
      final cd = (await t.runAsync(() => CookRepository(w.db).load('dish-b2', day: cook)))!;
      expect(cd.needQty, isEmpty);
    });

    test('swipe: a breakfast card does not say "His dinner share"', () {
      final src = File('lib/features/planner/swipe/swipe_screen.dart').readAsStringSync();
      expect(src, contains("dish.mealType == 'dinner' ? 'His dinner share' : 'His share'"));
    });
  });
}
