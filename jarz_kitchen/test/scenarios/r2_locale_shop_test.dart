// Round 2: Arabic locale of prep / shop / at-thaw text, shopping quantities against the 3-portion table
// standard, and an independent re-check of round-1 M10, M13, M14, M15.
@Timeout(Duration(minutes: 15))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/planner/rules/plates.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/shop/shop_aisles.dart';
import 'package:jarz_kitchen/features/shop/shop_format.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';
import 'harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);
final latinWord = RegExp(r'[A-Za-z]{3,}');
final rawId = RegExp(r'\b(?:cmp|dish|ing)-[a-z0-9-]+');

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  group('Arabic locale', () {
    test('R2-M7 at-thaw text in Arabic has no English ingredient names (every dish x every cook day)', () {
      final bad = <String>{};
      for (final d in w.dishes.values.where((d) => d.mealType == 'dinner')) {
        for (var i = 1; i < 7; i++) {
          final items = atThawItemsFor(
              dishId: d.id,
              proteinType: d.proteinType,
              refs: decodeList(d.componentsJson, DishComponentRef.fromJson),
              tasks: decodeList(d.prepTasksJson, PrepTask.fromJson),
              freezer: FreezerInfo.parse(d.freezerJson),
              components: w.comps,
              cookDay: day(i),
              sessionDay: fri,
              ingredientNamesAr: {for (final i in w.ings.values) if ((i.nameAr ?? '').isNotEmpty) i.id: i.nameAr!});
          for (final it in items) {
            final ar = it.text(true);
            if (latinWord.hasMatch(ar) || rawId.hasMatch(ar)) bad.add('${d.id}: $ar');
          }
        }
      }
      final dishes = {for (final b in bad) b.split(':').first};
      expect(bad, isEmpty, reason: '${bad.length} distinct Arabic strings in ${dishes.length} dishes (${dishes.join(', ')}). First: ${bad.take(2).join(' | ')}');
    });

    test('prep tasks and the Arabic shopping text: no English words, no raw ids, only known unit words', () async {
      final problems = <String>[];
      final namesAr = {for (final i in w.ings.values) if ((i.nameAr ?? '').isNotEmpty) i.id: i.nameAr!};
      for (var seed = 0; seed < 14; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final built = await w.buildAll(fri);
        for (final b in built.values) {
          for (final t in b.result.tasks) {
            final ar = t.titleAr;
            if (ar == null || ar.isEmpty) {
              problems.add('seed $seed task "${t.title}" has no Arabic title');
            } else if (rawId.hasMatch(ar) || rawId.hasMatch(t.title)) {
              problems.add('seed $seed raw id in "${t.title}" / "$ar"');
            } else if (latinWord.hasMatch(ar.replaceAll(RegExp(r'\b(?:min|kg|ml)\b'), ''))) {
              problems.add('seed $seed English in Arabic task title: $ar');
            }
          }
        }
        await ShopRepository(w.db).regenerate(fri);
        final rows = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get();
        final text = buildShareAll(
            byShop: {for (final s in shopKeys) s: [for (final r in rows) if (r.shop == s) r]}, weekStart: fri, arabic: true, namesAr: namesAr);
        for (final line in text.split('\n')) {
          if (rawId.hasMatch(line)) problems.add('seed $seed raw id in shop text: $line');
          final body = line.replaceAll(RegExp(r'\d+(\.\d+)?'), '');
          if (latinWord.hasMatch(body)) problems.add('seed $seed English in Arabic shop line: $line');
        }
        for (final r in rows) {
          if (!{'g', 'ml', 'pc', 'tbsp', 'tsp', null}.contains(r.unit)) problems.add('seed $seed unit "${r.unit}" has no Arabic word in formatQty (${r.name})');
        }
      }
      expect(problems, isEmpty, reason: '${problems.length} problems. First:\n${problems.take(8).join('\n')}');
    });
  });

  group('shopping quantities against the 3-portion table standard', () {
    test('every active dinner buys 750 g boneless / ~1.4 kg bone-in chicken / 1.5 kg bone-in lamb / ~1.7 kg whole fish', () {
      final bad = <String>[];
      for (final d in w.dishes.values.where((d) => d.mealType == 'dinner' && const {'active', 'keep', 'tweak'}.contains(d.status))) {
        var g = 0.0;
        final names = <String>[];
        for (final l in expandDishLines(d, w.compRows)) {
          final ing = l.ingredientId == null ? null : w.ings[l.ingredientId];
          if (ing == null || !const {'red_meat', 'poultry', 'seafood'}.contains(ing.category) || l.qty == null) continue;
          final (u, f) = normUnit(l.unit);
          if (u != 'g') continue;
          g += l.qty! * f;
          names.add(l.name);
        }
        // 1100 g = the seafood soup: 600 g fish and calamari + 500 g shrimp in the shell (about 300 g peeled)
        if (g == 0) continue; // assembly dish: its protein is a component batch
        final ok = const [750, 1400, 1500, 1700, 900, 1100].contains(g.round());
        if (!ok) bad.add('${d.id} ${d.name}: ${g.round()} g of ${names.join(' + ')}');
      }
      expect(bad, isEmpty, reason: bad.join('\n'));
    });

    test('the weekly shopping list covers the sum of the dishes protein and never forgets a dinner', () async {
      final bad = <String>[];
      for (var seed = 0; seed < 12; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        await ShopRepository(w.db).regenerate(fri);
        final rows = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get();
        final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false))).get();
        final want = <String, double>{};
        for (final e in entries) {
          final d = w.dishes[e.dishId];
          if (d == null) continue;
          for (final l in expandDishLines(d, w.compRows)) {
            final ing = l.ingredientId == null ? null : w.ings[l.ingredientId];
            if (ing == null || !const {'red_meat', 'poultry', 'seafood'}.contains(ing.category) || l.qty == null) continue;
            final (u, f) = normUnit(l.unit);
            if (u == 'g') want[ing.id] = (want[ing.id] ?? 0) + l.qty! * f;
          }
        }
        for (final k in want.keys) {
          final got = rows.where((r) => r.ingredientId == k).fold<double>(0, (a, r) => a + (r.qty ?? 0));
          if (got + 0.5 < want[k]!) bad.add('seed $seed ${w.ings[k]!.nameEn}: need ${want[k]!.round()} g, list has ${got.round()} g');
        }
      }
      expect(bad, isEmpty, reason: bad.take(6).join('\n'));
    });
  });

  group('round-1 recheck, independent', () {
    test('M13/M14 aisles and one row per ingredient', () async {
      final bad = <String>[];
      final lookup = CategoryLookup(w.ings.values);
      for (var seed = 0; seed < 10; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        await ShopRepository(w.db).regenerate(fri);
        final rows = await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false))).get();
        final seen = <String, String>{};
        for (final r in rows) {
          if (lookup.aisle(r) == Aisle.other) bad.add('seed $seed aisle Other: ${r.name}');
          final k = r.ingredientId ?? normName(r.name);
          if (seen.containsKey(k)) bad.add('seed $seed ${r.name} twice: ${seen[k]} and ${r.qty} ${r.unit}');
          seen[k] = '${r.qty} ${r.unit}';
        }
      }
      expect(bad, isEmpty, reason: bad.take(6).join('\n'));
    });

    test('M10 shared light-plate jobs appear once', () async {
      await w.reset();
      for (var i = 0; i < 3; i++) {
        await w.entry(day(i), 'dinner', const ['dish-lib-light-002', 'dish-lib-light-003', 'dish-lib-light-004'][i]);
      }
      final built = await w.buildAll(fri);
      final titles = [for (final t in built['friday']!.result.tasks) t.title.toLowerCase()];
      final dup = {for (final t in titles) if (RegExp(r'^(boil|make|roast \d+ kg|blend|mix|whisk)').hasMatch(t) && titles.where((x) => x.split(' (for ').first == t.split(' (for ').first).length > 1) t};
      expect(dup, isEmpty);
    });

    test('M15 protein floors in the auto-plan, 140 seeds', () async {
      var short = 0;
      for (var seed = 0; seed < 140; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed);
        final entries = await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false))).get();
        if (proteinIssues(entries, w.dishes, w.people).isNotEmpty) short++;
      }
      expect(short, 0, reason: '$short of 140 auto weeks leave a protein-shortfall warning');
    });
  });
}
