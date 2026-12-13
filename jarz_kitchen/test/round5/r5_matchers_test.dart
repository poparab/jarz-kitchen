// Round 5: read-only analysis of the seed with the round-4 code (derived pull lists, step quantity matcher,
// protein-jar task regex). Findings are written to the system temp folder (r5_out_matchers.txt); assertions only guard hard facts.
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/service_card_of.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';

import '../scenarios/harness.dart';

final w = World();

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('derived pull lists and step matcher over the seed', () async {
    final out = StringBuffer();
    final dinners = [for (final d in w.dishes.values) if (d.mealType == 'dinner') d]..sort((a, b) => a.id.compareTo(b.id));
    var derived = 0;
    out.writeln('== derived pull lists');
    for (final d in dinners) {
      final own = ServiceCard.parse(d.serviceJson);
      if (!own.isEmpty) continue;
      derived++;
      final lines = decodeList(d.ingredientsJson, IngredientLine.fromJson);
      final card = serviceCardOf(d);
      final prot = lines.where((l) => (l.group ?? '').toLowerCase() == 'protein' && l.unit == 'g').fold<double>(0, (a, l) => a + (l.qty ?? 0));
      final noGroup = lines.where((l) => (l.group ?? '').trim().isEmpty).length;
      out.writeln('${d.id} | ${d.name} | status=${d.status} type=${d.proteinType} | proteinGroupG=${prot.round()} | lines=${lines.length} noGroup=$noGroup | pullItems=${card.pull.length}');
      for (final p in card.pull) {
        if (p.text.length > 160 || RegExp(r'null|NaN|\.0 ').hasMatch(p.text)) out.writeln('   ODD: ${p.text}');
      }
      final hasProteinWord = card.pull.any((p) => RegExp(r'^(Protein|Grill)', caseSensitive: false).hasMatch(p.text));
      if (!hasProteinWord && prot == 0) out.writeln('   NO PROTEIN GROUP: ${card.pull.map((p) => p.text.split(':').first).join(' / ')}');
    }
    out.writeln('derived total $derived');

    out.writeln('\n== step matcher: protein inserted / group added');
    var inserted = 0;
    for (final d in dinners) {
      final lines = decodeList(d.ingredientsJson, IngredientLine.fromJson);
      final steps = decodeList(d.stepsJson, CookStep.fromJson);
      for (final s in steps) {
        final base = matchStepIngredients(s.text, lines);
        final all = stepQuantityLines(s.text, lines);
        final extra = [for (final l in all) if (!base.any((b) => identical(b, l)) && !base.any((b) => b.name == l.name)) l];
        if (extra.isEmpty) continue;
        inserted++;
        out.writeln('${d.id} | ${d.name}\n   step: ${s.text}\n   added: ${extra.map((l) => '${l.name} ${l.qty?.round()}${l.unit} [${l.group}]').join('; ')}');
      }
    }
    out.writeln('inserted steps $inserted');

    out.writeln('\n== protein-jar task regex (tasks in friday/saturday/midweek that match)');
    for (final d in w.dishes.values) {
      final comps = decodeList(d.componentsJson, DishComponentRef.fromJson);
      final jar = [for (final r in comps) if (['marinade', 'rub'].contains(w.comps[r.componentId]?.role)) r.componentId];
      for (final t in decodeList(d.prepTasksJson, PrepTask.fromJson)) {
        final m = taskUsesProteinJar(t);
        if (m) out.writeln('${d.id} | jar=${jar.isNotEmpty} | ${t.when} | ${t.id} | ${t.title}');
      }
    }
    File('${Directory.systemTemp.path}/r5_out_matchers.txt').writeAsStringSync(out.toString());
  });
}
