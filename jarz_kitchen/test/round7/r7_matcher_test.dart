import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';

void main() {
  test('salad group lines are not grabbed by other steps', () {
    final dishes = jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List;
    final out = StringBuffer();
    var n = 0, bad = 0, steps = 0;
    for (final m in dishes.whereType<Map>()) {
      final lines = [for (final l in (m['ingredients'] as List? ?? const [])) IngredientLine.fromJson(Map<String, dynamic>.from(l as Map))];
      final stepsL = [for (final s in (m['steps'] as List? ?? const [])) CookStep.fromJson(Map<String, dynamic>.from(s as Map))];
      final salad = lines.where((l) => RegExp(r'salad|salata|dress', caseSensitive: false).hasMatch(l.group ?? '')).toList();
      if (salad.isEmpty) continue;
      n++;
      for (final s in stepsL) {
        steps++;
        final res = stepQuantityLines(s.text, lines, stepTextAr: s.textAr);
        final en = s.text.toLowerCase();
        final namesSalad = RegExp(r'salad|salata|dress').hasMatch(en);
        for (final r in res) {
          final inSalad = salad.any((x) => x.name == r.name && x.group == r.group) ;
          // a result that comes from the salad group (no "(salad...)" suffix = chosen as THE group) while EN step never says salad/dress
          if (inSalad && !namesSalad) {
            bad++;
            out.writeln('${m['id']} | ${s.text}\n   AR: ${s.textAr}\n   -> ${r.name} ${r.qty}${r.unit} [${r.group}]');
          }
        }
      }
    }
    File('${Directory.systemTemp.path}/r7_matcher.txt').writeAsStringSync('dishes with salad group: $n, steps: $steps, suspicious: $bad\n$out');
    print('dishes $n steps $steps suspicious $bad');
  });
}
