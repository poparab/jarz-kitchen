import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/doneness.dart';

import '../mise/fixtures.dart';

List<Map<String, dynamic>> _seedDishes() =>
    (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();

Dish _dish(Map<String, dynamic> m) => dishFx(m['id'] as String, name: m['name'] as String, protein: m['proteinType'] as String?).copyWith(
      safetyJson: jsonEncode(m['safety'] ?? {}),
      stepsJson: jsonEncode(m['steps'] ?? []),
      serviceJson: Value(jsonEncode(m['service'] ?? {})),
      componentsJson: jsonEncode(m['components'] ?? []),
    );

PrepBatch _batch(String comp) => PrepBatch(
      id: 'pb-$comp',
      updatedAt: DateTime(2026),
      deleted: false,
      componentId: comp,
      name: comp,
      madeOn: DateTime(2026, 12, 11),
      useBy: DateTime(2026, 12, 18),
      qty: 700,
      qtyLeft: 640,
      unit: 'g',
      location: 'fridge',
      status: 'active',
    );

void main() {
  final dishes = _seedDishes();
  Map<String, dynamic> byId(String id) => dishes.firstWhere((d) => d['id'] == id);

  group('Cook mode doneness card agrees with the steps', () {
    test('lamb chops: two targets, his as the steps say, hers 63 C + rest, pull hers later', () {
      final d = _dish(byId('dish-b2'));
      final done = donenessFor(d)!;
      expect(done.wholeCut, isTrue);
      expect(done.text, isNot(contains('same for both')));
      expect(done.text, contains('56-58'));
      expect(done.text, contains('63'));
      expect(done.text, contains('rest'));
      expect(done.text.toLowerCase(), contains('pull hers later'));
      expect(done.textFor(arabic: true), contains('56-58'));
      expect(done.textFor(arabic: true), isNot(contains('نفس الشيء للاتنين')));
      final steps = decodeList(d.stepsJson, CookStep.fromJson);
      expect(steps.any((s) => s.text.contains('56-58')), isTrue);
    });

    test('chicken, mince, fish and shrimp keep one target for both', () {
      for (final id in ['dish-a3', 'dish-scout-kabab-koobideh', 'dish-a1', 'dish-b5']) {
        final done = donenessFor(_dish(byId(id)));
        if (done == null) continue;
        expect(done.wholeCut, isFalse, reason: id);
        expect(done.text, contains('same for both'), reason: id);
      }
      expect(donenessFor(_dish(byId('dish-b2')).copyWith(proteinType: const Value('chicken'), safetyJson: '{"herTargetTempC":74}'))!.wholeCut, isFalse);
    });

    test('every seed dinner with a service card: the doneness card and the fire steps state the same temperatures', () {
      var checked = 0;
      for (final m in dishes) {
        final sv = m['service'];
        if (m['mealType'] != 'dinner' || sv is! Map || (sv['fire'] as List? ?? const []).isEmpty) continue;
        final d = _dish(m);
        final done = donenessFor(d);
        final fire = ServiceCard.parse(d.serviceJson).fire;
        final probes = [for (final f in fire) if (f.tempC != null && f.tempC! <= 90) f.tempC!];
        if (done == null) {
          expect(probes, isEmpty, reason: '${m['id']}: a step states a doneness temperature but the dish has no target');
          continue;
        }
        checked++;
        final s = SafetyInfo.parse(d.safetyJson);
        if (done.wholeCut) {
          expect(s.herTargetTempC, 63, reason: m['id'] as String);
          expect(probes, contains(63), reason: '${m['id']}: no step at her 63 C');
          if (s.hisMinC != null) {
            final lo = s.hisMinC!, hi = s.hisMaxC ?? lo;
            expect(probes.any((t) => t >= lo && t <= hi), isTrue, reason: '${m['id']}: no step inside his $lo-$hi C');
            expect(done.text, contains(done.hisRange!), reason: m['id'] as String);
          }
        } else {
          expect(done.text, contains('same for both'), reason: m['id'] as String);
          for (final t in probes) {
            expect(t, done.herTempC, reason: '${m['id']}: step at $t C but the card says ${done.herTempC} C for both');
          }
        }
      }
      expect(checked, greaterThan(15));
    });
  });

  group('components in stock replace their make-steps', () {
    final lamb = byId('dish-b2');

    test('baba ghanoug in stock: step 1 reads "from the fridge" in the recipe and in the fire list', () {
      final d = _dish(lamb);
      final card = ServiceCard.parse(d.serviceJson);
      final cd = CookDish(d, const [], card: card, batches: {'cmp-baba-ghanoug': _batch('cmp-baba-ghanoug')});
      expect(cd.steps.first.text, 'Baba ghanoug: from the fridge');
      expect(cd.steps.first.textAr, 'بابا غنوج: من التلاجة');
      expect(cd.steps.first.minutes, isNull);
      expect(cd.steps.any((s) => s.text.contains('eggplant')), isFalse);
      expect(cd.fire.first.text, 'Baba ghanoug: from the fridge');
      expect(cd.fire.first.minutes, isNull);
      // the rest of the recipe is untouched
      expect(cd.steps.length, decodeList(d.stepsJson, CookStep.fromJson).length);
      // no batch in stock: the dish keeps its own make-step
      final none = CookDish(d, const [], card: card);
      expect(none.steps.first.text, contains('char it on a medium gas flame'));
      expect(none.fire.first.minutes, 18);
    });

    test('no stray component finish note in the dish steps, and never twice in the service Finish list', () {
      final steps = decodeList(_dish(lamb).stepsJson, CookStep.fromJson).map((s) => s.text).toList();
      expect(steps.any((t) => t.contains('Loosen with a spoon of ice water')), isFalse);
      final finish = ServiceCard.parse(_dish(lamb).serviceJson).finish.map((b) => b.text).toList();
      expect(finish.where((t) => t.contains('Loosen with a spoon of ice water')).length, lessThanOrEqualTo(1));
      expect(finish.toSet().length, finish.length, reason: 'a finish line appears twice: $finish');
    });

    test('every make-step in the seed names a component the dish uses', () {
      for (final m in dishes) {
        final refs = {for (final r in (m['components'] as List? ?? const []).whereType<Map>()) r['componentId']};
        for (final f in ((m['service'] as Map?)?['fire'] as List? ?? const []).whereType<Map>()) {
          if (f['makes'] != null) expect(refs, contains(f['makes']), reason: m['id'] as String);
        }
        for (final s in (m['steps'] as List? ?? const []).whereType<Map>()) {
          if (s['makes'] != null) expect(refs, contains(s['makes']), reason: m['id'] as String);
        }
      }
    });
  });
}
