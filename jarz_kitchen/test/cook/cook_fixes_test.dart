import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/cook_dedupe.dart';
import 'package:jarz_kitchen/features/cook/doneness.dart';

import '../mise/fixtures.dart';

Dish _dish(Map<String, dynamic> m) => dishFx(m['id'] as String, name: m['name'] as String, protein: m['proteinType'] as String?).copyWith(
      safetyJson: jsonEncode(m['safety'] ?? {}),
    );

void main() {
  final dishes = (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();

  group('doneness rest wording', () {
    test('whole-cut card says "at least 3 min", so a longer rest in a step never contradicts it', () {
      final lamb = dishes.firstWhere((d) => d['id'] == 'dish-b2');
      final done = donenessFor(_dish(lamb))!;
      expect(done.text, contains('at least 3 min'));
      expect(done.text, isNot(contains('plus a 3 min')));
      expect(done.textFor(arabic: true), contains('3 دقايق على الأقل'));
    });

    test('every seed whole-cut dish: each rest its steps state is at least 3 min', () {
      final rest = RegExp(r'\brest\w*\b[^.;]*?(\d+)\s*min', caseSensitive: false);
      for (final m in dishes) {
        final d = _dish(m);
        if (!isWholeRedMeatCut(d) || donenessFor(d) == null) continue;
        for (final s in (m['steps'] as List)) {
          final t = (s as Map)['text'] as String;
          if (t.toLowerCase().contains('marinade') || t.toLowerCase().contains('chimichurri') || t.toLowerCase().contains('parsley')) continue;
          for (final x in rest.allMatches(t)) {
            expect(int.parse(x.group(1)!), greaterThanOrEqualTo(3), reason: '${m['id']}: $t');
          }
        }
      }
    });
  });

  group('chicken doneness wording', () {
    test('no chicken dish implies only her portion is cooked to 74 C', () {
      final bad = RegExp(r'(\bher\b|\bhers\b)[^.;]*74|74[^.;]*\b(for her|for hers)\b', caseSensitive: false);
      for (final m in dishes.where((d) => d['proteinType'] == 'chicken')) {
        final texts = <String>[
          (m['safety'] as Map?)?['note'] as String? ?? '',
          (m['service'] as Map?)?['herNote'] as String? ?? '',
          for (final s in (m['steps'] as List? ?? [])) (s as Map)['text'] as String,
          for (final s in ((m['service'] as Map?)?['fire'] as List? ?? [])) (s as Map)['text'] as String,
        ];
        for (final t in texts) {
          // reheating of a cooked leftover, and an egg note for her, are not a chicken-temperature split
          if (t.toLowerCase().contains('reheat') || t.toLowerCase().contains('steaming') || t.toLowerCase().contains('egg')) continue;
          expect(bad.hasMatch(t), isFalse, reason: '${m['id']}: $t');
        }
      }
    });

    test('Shish tawook card reads as one temperature for both', () {
      final d = dishes.firstWhere((d) => d['id'] == 'dish-a3');
      expect(((d['service'] as Map)['herNote'] as String), contains('same for both'));
      expect(donenessFor(_dish(d))!.text, contains('same for both'));
    });
  });

  group('mergeIngredientLines', () {
    IngredientLine l(String? id, String name, double? q, String? u, {String? note, String? group}) =>
        IngredientLine(ingredientId: id, name: name, qty: q, unit: u, note: note, group: group);

    test('same ingredient in two groups becomes one row with the summed quantity', () {
      final out = mergeIngredientLines([
        l('ing-parsley', 'Parsley (flat-leaf)', 30, 'g', group: 'Kofta'),
        l('ing-salt', 'Salt', 9, 'g', group: 'Kofta'),
        l('ing-lemon-juice', 'Lemon juice', 10, 'g', group: 'Labneh sauce'),
        l('ing-parsley', 'Parsley (flat-leaf)', 20, 'g', group: 'Salad'),
        l('ing-lemon-juice', 'Lemon juice', 25, 'g', group: 'Salad'),
        l('ing-salt', 'Salt', 1, 'g', group: 'Labneh sauce'),
      ]);
      expect(out.map((e) => e.name), ['Parsley (flat-leaf)', 'Salt', 'Lemon juice']);
      expect(out.map((e) => e.qty), [50, 10, 35]);
    });

    test('to-taste rows are absorbed by a quantity row, either order', () {
      final a = mergeIngredientLines([l('ing-salt', 'Salt', 3, 'g'), l('ing-salt', 'Salt', null, 'to_taste')]);
      expect(a.length, 1);
      expect(a.single.qty, 3);
      final b = mergeIngredientLines([l('ing-salt', 'Salt', null, 'to_taste'), l('ing-salt', 'Salt', 3, 'g')]);
      expect(b.length, 1);
      expect(b.single.qty, 3);
      final c = mergeIngredientLines([l('ing-salt', 'Salt', null, 'to_taste'), l('ing-salt', 'Salt', null, 'to_taste')]);
      expect(c.length, 1);
      expect(c.single.unit, 'to_taste');
    });

    test('different units stay apart, notes join once, names without id merge by name', () {
      final out = mergeIngredientLines([
        l('ing-x', 'Thing', 2, 'pc', note: 'halved'),
        l('ing-x', 'Thing', 5, 'g'),
        l('ing-x', 'Thing', 1, 'pc', note: 'halved'),
        l(null, 'Fresh mint', 5, 'g'),
        l(null, 'fresh mint', 3, 'g'),
      ]);
      expect(out.length, 3);
      expect(out[0].qty, 3);
      expect(out[0].note, 'halved');
      expect(out[2].qty, 8);
    });
  });

  group('ingredientMentioned (Finish bullets vs the dish finish lines)', () {
    const finish = ['Dice the tomato, cucumber and onion small, add the parsley, and dress with 40 g of the dressing.'];
    test('covers an ingredient by its main word', () {
      expect(ingredientMentioned(finish, 'Parsley (flat-leaf)'), isTrue);
      expect(ingredientMentioned(finish, 'White / yellow onion'), isTrue);
      expect(ingredientMentioned(finish, 'Tomato'), isTrue);
    });
    test('does not hide an ingredient that is not mentioned', () {
      expect(ingredientMentioned(finish, 'Lemon juice'), isFalse);
      expect(ingredientMentioned(finish, 'Salt'), isFalse);
    });
    test('an earlier bullet covers the same ingredient from a second component', () {
      expect(ingredientMentioned([...finish, 'Lemon juice'], 'Lemon juice'), isTrue);
    });
    test('stepMentioned skips a step the dish already states', () {
      expect(stepMentioned(finish, 'Dice the tomato, cucumber and onion small, add the parsley, and dress with 40 g of the dressing.'), isTrue);
      expect(stepMentioned(finish, 'Loosen with a spoon of ice water.'), isFalse);
    });
  });
}
