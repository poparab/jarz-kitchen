// R3-U7: the Arabic Fridge & freezer screen shows the Arabic dish title and the Arabic at-thaw note of a bag.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  testWidgets('bag title and at-thaw note are Arabic in Arabic, English in English', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-lime', nameEn: 'Lime juice', nameAr: const Value('عصير ليمون أخضر'), category: 'produce'));
    await db.into(db.components).insert(ComponentsCompanion.insert(
        id: 'cmp-m',
        name: 'Tikka marinade',
        nameAr: const Value('تتبيلة التكّا'),
        role: 'marinade',
        freezable: const Value(true),
        finishJson: Value(jsonEncode([{'ingredientId': 'ing-lime', 'name': 'Lime juice', 'qty': 30, 'unit': 'g'}]))));
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'd1',
        name: 'Peri-peri chicken',
        nameAr: const Value('فراخ بيري بيري'),
        mealType: 'dinner',
        proteinType: const Value('chicken'),
        componentsJson: Value(jsonEncode([{'role': 'marinade', 'componentId': 'cmp-m', 'qty': 100}]))));
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'b1',
        label: 'Chicken · Peri-peri chicken · packed 18 Dec',
        packedOn: DateTime(2026, 12, 18),
        dishId: const Value('d1'),
        protein: const Value('Chicken'),
        treatment: const Value('Peri-peri chicken'),
        cookDay: Value(DateTime(2026, 12, 22)),
        atThaw: const Value('Add 30 g lime juice and massage')));
    for (final ar in [true, false]) {
      await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 19, 9), arabic: ar);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('فراخ بيري بيري'), ar ? findsOneWidget : findsNothing);
      expect(find.textContaining('Peri-peri chicken'), ar ? findsNothing : findsOneWidget);
      expect(find.textContaining('lime juice'), ar ? findsNothing : findsOneWidget);
      if (ar) expect(find.textContaining('عصير ليمون أخضر'), findsOneWidget);
      await unmountAll(t);
    }
    await db.close();
  });
}
