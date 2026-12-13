import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/rules/portions.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/plates.dart';

import 'helpers.dart';
import 'swipe_deck_test.dart' show mk;

Dish nums(Dish d, double kcal, double protein, {List<String> tags = const []}) =>
    d.copyWith(kcalPerPortion: Value(kcal), proteinPerPortion: Value(protein), tagsJson: jsonEncode(tags));

PlanEntry e(DateTime day, String slot, String dishId, {String status = 'planned', bool carb = false}) =>
    PlanEntry(id: '$slot-$dishId-${day.day}', updatedAt: DateTime(2026), deleted: false, day: day, slot: slot, dishId: dishId, carbDay: carb, status: status);

Person person(String id, {int? kcalMin, int? kcalMax, int? proteinMin}) => Person(
    id: id, updatedAt: DateTime(2026), deleted: false, name: id, portionFactor: id == 'him' ? 2 : 1, exclusionsJson: '[]', ttcSafety: id == 'her', kcalMin: kcalMin, kcalMax: kcalMax, proteinMinG: proteinMin);

void main() {
  final mon = DateTime(2026, 12, 14);
  final him = person('him', kcalMax: 2200, proteinMin: 170);
  final her = person('her', kcalMin: 1650, proteinMin: 90);
  final bf = nums(mk('bf', mealType: 'breakfast', protein: 'eggs'), 350, 25);
  final bfHim = nums(mk('bfHim', mealType: 'breakfast', protein: 'eggs'), 400, 30, tags: ['him_only']);
  final dn = nums(mk('dn', protein: 'chicken'), 450, 40);
  final byId = {for (final d in [bf, bfHim, dn]) d.id: d};

  group('dayTotals (W4-06 / I12)', () {
    test('his plate is 2 portions, hers 1; skipped and eaten-out entries do not count', () {
      final day = [e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn', status: 'skipped')];
      expect(dayTotals(day, byId, him).kcal, 700);
      expect(dayTotals(day, byId, her).kcal, 350);
      final eatenOut = [e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn', status: 'eaten_out')];
      expect(dayTotals(eatenOut, byId, her).kcal, 350);
    });

    test('a him-only dish does not count for her', () {
      final day = [e(mon, 'breakfast', 'bfHim'), e(mon, 'dinner', 'dn')];
      expect(dayTotals(day, byId, her).kcal, 450);
      expect(dayTotals(day, byId, him).kcal, 800 + 900);
    });

    test('her measured carb side counts on a carb-day dinner, his does not change', () {
      final plain = [e(mon, 'dinner', 'dn')];
      final carb = [e(mon, 'dinner', 'dn', carb: true)];
      expect(dayTotals(carb, byId, her).kcal - dayTotals(plain, byId, her).kcal, carbSideKcal);
      expect(dayTotals(carb, byId, him).kcal, dayTotals(plain, byId, him).kcal);
    });

    test('her under-1,650 hint: a Reem day of about 1,000 kcal is flagged, a full one is not (V7)', () {
      final day = [e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn')]; // 800 kcal
      expect(kcalUnder(day, byId, her), closeTo(850, 0.01));
      final partial = [e(mon, 'dinner', 'dn')];
      expect(kcalUnder(partial, byId, her), isNull, reason: 'incomplete days are not judged');
      final big = nums(mk('big', protein: 'beef'), 1700, 60);
      expect(kcalUnder([e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'big')], {...byId, 'big': big}, her), isNull);
    });

    test('his day above 2,200 gets the over note', () {
      final big = nums(mk('big', protein: 'beef'), 800, 60);
      expect(kcalOver([e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'big')], {...byId, 'big': big}, him), closeTo(100, 0.01)); // 700 + 1600 - 2200
      expect(kcalOver([e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn')], byId, him), isNull);
    });

    test('R2-C11: a day whose dinner is eaten out or skipped is not judged (no protein or kcal warning)', () {
      for (final st in ['eaten_out', 'skipped']) {
        final day = [e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn', status: st)];
        for (final p in [him, her]) {
          expect(proteinShortfall(day, byId, p), isNull, reason: '$st ${p.id}');
        }
        expect(kcalUnder(day, byId, her), isNull, reason: st);
        expect(kcalOver(day, byId, him), isNull, reason: st);
        expect(proteinIssues(day, byId, [him, her]), isEmpty, reason: st);
      }
      // the same day with the dinner planned is still judged
      expect(proteinShortfall([e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn')], byId, him), isNotNull);
    });

    test('C39: the protein warning names the person as renamed in Settings', () {
      final day = [e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn')];
      final renamed = person('her', kcalMin: 1650, proteinMin: 90).copyWith(name: 'Mona');
      final msg = proteinIssues(day, byId, [renamed]).single;
      expect(msg.message, contains('Mona'));
      expect(msg.messageAr, contains('Mona'));
    });

    test('R2-U2: the protein alert and the day card use one figure (card total + the reserve snack when none is planned)', () {
      final day = [e(mon, 'breakfast', 'bf'), e(mon, 'dinner', 'dn')];
      for (final p in [him, her]) {
        final j = judgedProtein(day, byId, p);
        expect(j.reserveSnack, isTrue);
        expect(j.proteinG, dayTotals(day, byId, p).proteinG + snackReserveProteinG[p.id]!);
        final expected = p.proteinMinG! - j.proteinG;
        expect(proteinShortfall(day, byId, p), expected > 0.5 ? closeTo(expected, 1e-9) : isNull);
        if (expected > 0.5) expect(proteinIssues(day, byId, [p]).single.message, contains('${expected.round()} g short'));
      }
      // with a snack planned the card total is the judged total, no reserve
      final withSnack = [...day, e(mon, 'snack', 'bf')];
      expect(judgedProtein(withSnack, byId, him).reserveSnack, isFalse);
      expect(judgedProtein(withSnack, byId, him).proteinG, dayTotals(withSnack, byId, him).proteinG);
    });
  });

  group('variants never twice in a week (W4-31)', () {
    late AppDatabase db;
    setUp(() async {
      db = memDb();
      await addPeople(db);
      await seedPool(db);
      // two chicken dishes are one idea in two versions
      for (final id in ['chk0', 'chk1']) {
        await db.customStatement("UPDATE dishes SET tags_json = '[\"variant:tandoori\"]' WHERE id = '$id'");
      }
    });
    tearDown(() => db.close());

    test('over 40 seeded drafts a week never holds both', () async {
      for (var seed = 0; seed < 40; seed++) {
        final draft = await draftWeek(db, DateTime(2026, 12, 11), seed: seed, today: DateTime(2026, 12, 1));
        final dinners = {for (final c in draft) if (c.slot.value == 'dinner') c.dishId.value};
        expect(dinners.contains('chk0') && dinners.contains('chk1'), isFalse, reason: 'seed $seed');
      }
    });
  });

  group('auto-plan runs the Fix loop (W4-08)', () {
    late AppDatabase db;
    setUp(() async {
      db = memDb();
      await addPeople(db);
      await db.customStatement('UPDATE people SET protein_min_g = 170 WHERE id = \'him\'');
      await db.customStatement('UPDATE people SET protein_min_g = 90 WHERE id = \'her\'');
      await seedPool(db);
      // every dish is light on protein, but a strong snack exists: the draft must add it
      await db.customStatement('UPDATE dishes SET kcal_per_portion = 400, protein_per_portion = 25');
      await addDish(db, 'snBig', mealType: 'snack');
      await db.customStatement("UPDATE dishes SET kcal_per_portion = 180, protein_per_portion = 40 WHERE id = 'snBig'");
    });
    tearDown(() => db.close());

    test('short days get a protein snack instead of a leftover warning', () async {
      final draft = await draftWeek(db, DateTime(2026, 12, 11), today: DateTime(2026, 12, 1));
      final snacks = draft.where((c) => c.slot.value == 'snack').toList();
      expect(snacks, isNotEmpty);
      expect(snacks.every((c) => c.dishId.value == 'snBig'), isTrue);
    });
  });
}
