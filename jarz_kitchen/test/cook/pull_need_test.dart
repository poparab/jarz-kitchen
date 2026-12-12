// W3-01: "No prepped batch in stock" only when stock is expected.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';

Dish dish({String? service, List<Map<String, dynamic>> comps = const [], List<Map<String, dynamic>> steps = const []}) => Dish(
      id: 'd1',
      updatedAt: DateTime(2026),
      deleted: false,
      name: 'Shish tawook',
      mealType: 'dinner',
      heat: 0,
      source: 'test',
      freezerJson: '{}',
      safetyJson: '{}',
      difficulty: 'easy',
      ingredientsJson: '[]',
      stepsJson: jsonEncode(steps),
      prepTasksJson: '[]',
      tagsJson: '[]',
      componentsJson: jsonEncode(comps),
      status: 'active',
      serviceJson: service,
    );

void main() {
  // Friday 11 Dec prep, cooked Wednesday 16 Dec: a non-freezable yogurt marinade cannot be made Friday.
  final cookDay = DateTime(2026, 12, 16);
  const marinade = MiseComponent(id: 'cmp-tawook', name: 'Tawook marinade', role: 'marinade', freezable: false, keepsDays: 2);
  const sauce = MiseComponent(id: 'cmp-toum', name: 'Toum', role: 'sauce', freezable: false, keepsDays: 7);
  const fresh = MiseComponent(id: 'cmp-eggplant', name: 'Fresh eggplant', role: 'side', keepsDays: 1);
  final comps = {for (final c in [marinade, sauce, fresh]) c.id: c};
  final d = dish(
    comps: [
      {'componentId': 'cmp-tawook', 'qty': 200},
      {'componentId': 'cmp-toum', 'qty': 40},
      {'componentId': 'cmp-eggplant', 'qty': 100},
    ],
    steps: [
      {'text': 'Air-fry the eggplant', 'makes': 'cmp-eggplant'},
    ],
  );
  const pMarinade = PullItem(componentId: 'cmp-tawook', text: 'Tawook marinade');
  const pToum = PullItem(componentId: 'cmp-toum', text: 'Toum');
  const pFresh = PullItem(componentId: 'cmp-eggplant', text: 'Eggplant');

  PullNeed need(PullItem i, {bool planned = true, Dish? dsh}) =>
      pullNeedFor(item: i, dish: dsh ?? d, components: comps, cookDay: cookDay, plannedOnCookDay: planned);

  test('tawook marinade is at-thaw, the made-fresh component is made fresh, a Friday sauce is from prep', () {
    expect(need(pMarinade), PullNeed.atThaw);
    expect(need(pFresh), PullNeed.makeFresh);
    expect(need(pToum), PullNeed.fromPrep);
  });

  test('a dish opened from the Library (not planned today) has no stock plan', () {
    expect(need(pToum, planned: false), PullNeed.notPlanned);
    expect(need(pMarinade, planned: false), PullNeed.notPlanned);
  });

  testWidgets('only fromPrep can be missing (red); the others are grey or silent', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    final m = pullStockLine(ctx, pMarinade, null, need: PullNeed.atThaw)!;
    expect((m.missing, m.text), (false, 'Mixed when the protein thaws'));
    final f = pullStockLine(ctx, pFresh, null, need: PullNeed.makeFresh)!;
    expect((f.missing, f.text), (false, 'Made fresh while cooking'));
    expect(pullStockLine(ctx, pToum, null, need: PullNeed.notPlanned), isNull);
    final red = pullStockLine(ctx, pToum, null, need: PullNeed.fromPrep)!;
    expect(red.missing, isTrue);
    expect(pullStockLine(ctx, pToum, null), isNotNull); // default = fromPrep
    expect(pullStockLine(ctx, const PullItem(text: 'Chicken tray'), null), isNull); // no component, no line
  });
}
