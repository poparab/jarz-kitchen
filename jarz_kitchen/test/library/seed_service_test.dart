// Service-card content of every seeded dish: no repeated lines, fire steps in time order,
// no waiting step (salting) after the cooking steps. Mirrors seed_tools/validate_service.py.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String norm(String? s) => (s ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]+'), ' ').trim();

void main() {
  final dishes = (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final comps = {for (final c in (jsonDecode(File('assets/seed/components.json').readAsStringSync()) as List)) (c as Map)['id'] as String: c};
  final withCard = [for (final d in dishes) if ((d['service'] as Map?)?.isNotEmpty ?? false) d];

  test('the seed has service cards to check', () => expect(withCard.length, greaterThan(30)));

  test('no dish repeats a line within pull, fire or finish', () {
    final bad = <String>[];
    for (final d in withCard) {
      for (final key in ['pull', 'fire', 'finish']) {
        final seen = <String>{};
        for (final it in (d['service'][key] as List? ?? const [])) {
          final t = norm((it as Map)['text'] as String?);
          if (t.isNotEmpty && !seen.add(t)) bad.add('${d['id']} $key: $t');
        }
      }
    }
    expect(bad, isEmpty);
  });

  test('a hand-written finish line never repeats a component finish step', () {
    final bad = <String>[];
    for (final d in withCard) {
      final steps = <String>{
        for (final r in (d['components'] as List? ?? const []))
          for (final fs in (((comps[(r as Map)['componentId']]?['prep']) as Map?)?['finishSteps'] as List? ?? const [])) norm((fs as Map)['text'] as String?)
      };
      for (final f in (d['service']['finish'] as List? ?? const [])) {
        final m = f as Map;
        if (m['componentId'] == null && steps.contains(norm(m['text'] as String?))) bad.add('${d['id']}: ${m['text']}');
      }
    }
    expect(bad, isEmpty);
  });

  test('fire steps are in ascending atMin order', () {
    final bad = <String>[];
    for (final d in withCard) {
      num? last;
      for (final s in (d['service']['fire'] as List? ?? const [])) {
        final a = (s as Map)['atMin'] as num?;
        if (a == null) continue;
        if (last != null && a < last) bad.add('${d['id']}: atMin $a after $last');
        last = a;
      }
    }
    expect(bad, isEmpty);
  });

  test('a salting wait comes before the cooking steps, never after (Bulgogi lettuce wraps)', () {
    final salt = RegExp(r'\bsalt(?:ed)?\b.{0,40}\b\d+\s*min', caseSensitive: false);
    final bad = <String>[];
    for (final d in withCard) {
      final nFire = (d['service']['fire'] as List? ?? const []).length;
      final steps = d['steps'] as List? ?? const [];
      for (var i = nFire; i < steps.length && nFire > 0; i++) {
        final t = (steps[i] as Map)['text'] as String;
        if (salt.hasMatch(t) && !t.toLowerCase().startsWith('drain')) bad.add('${d['id']} step $i: $t');
      }
    }
    expect(bad, isEmpty);

    final b5 = dishes.firstWhere((d) => d['id'] == 'dish-b5');
    final fire = (b5['service']['fire'] as List).cast<Map>();
    expect(fire.first['text'], contains('salt'));
    expect(fire.first['atMin'], 0);
    final finish = (b5['service']['finish'] as List).map((f) => (f as Map)['text'] as String).toList();
    expect(finish.where((t) => t.toLowerCase().contains('salted cucumber')).length, 1, reason: 'one cucumber prep line in Finish');
    expect(finish.any((t) => t.toLowerCase().startsWith('cut the cucumber')), isFalse);
  });
}
