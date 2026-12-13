// C36: the label card is not a fixed width; on a 360 px phone it fits with no overflow, in both languages.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/label_widgets.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  final bag = FreezerBag(
    id: 'bag-1',
    label: 'Peri-peri chicken, marinated, 750 g',
    dishId: 'd1',
    treatment: 'Peri-peri chicken thighs, marinated and frozen flat',
    protein: 'Chicken thigh, boneless, 750 g',
    split: 'Him 500 g, her 250 g',
    cookDay: DateTime(2026, 12, 17),
    packedOn: DateTime(2026, 12, 11),
    useBy: DateTime(2027, 3, 11),
    atThaw: 'Squeeze the lemon over it and add the extra chili flakes while it thaws',
    location: 'freezer',
    status: 'frozen',
    emergencyBuffer: false,
    deleted: false,
    updatedAt: DateTime(2026, 12, 11),
  );

  for (final ar in [false, true]) {
    testWidgets('label fits a 360 px phone (${ar ? 'Arabic' : 'English'})', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await pumpScreen(
        t,
        db,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(child: Column(children: [BagLabelCard(bag: bag), Wrap(children: [BagLabelCard(bag: bag)])])),
          ),
        ),
        size: const Size(360, 900),
        arabic: ar,
      );
      expect(t.takeException(), isNull);
      for (final e in find.byType(BagLabelCard).evaluate()) {
        final box = e.renderObject! as RenderBox;
        expect(box.size.width, lessThanOrEqualTo(360 - 32 + 0.01));
        expect(box.size.width, greaterThan(200), reason: 'not squeezed to nothing');
      }
      await unmountAll(t);
      await db.close();
    });
  }
}
