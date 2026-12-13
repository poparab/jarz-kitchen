// Loose end 1: the Today "Moved" button stamps the thaw day from the app clock, not DateTime.now().
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart' show getSetting;
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/today/today_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  testWidgets('Moved uses the app clock for the thaw date', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'd1', name: 'Kofta tray', mealType: 'dinner'));
    final tomorrow = DateTime(2031, 3, 5); // far from the real date, so DateTime.now() cannot pass by luck
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: tomorrow, slot: 'dinner', dishId: const Value('d1')));
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'bag1', label: 'Kofta bag', packedOn: DateTime(2031, 2, 28), dishId: const Value('d1'), cookDay: Value(tomorrow)));
    await pumpScreen(t, db, const TodayScreen(), at: DateTime(2031, 3, 4, 18, 0));
    final moved = find.text('Moved');
    expect(moved, findsOneWidget);
    await t.ensureVisible(moved);
    await t.tap(moved);
    await t.pump(const Duration(milliseconds: 300));
    final bag = (await FreezerRepository(db).byId('bag1'))!;
    expect((bag.status, bag.location), ('thawing', 'fridge'));
    expect(dateOnly(DateTime.parse((await getSetting(db, thawedKey('bag1')))!)), DateTime(2031, 3, 4));
    await unmountAll(t);
    await db.close();
  });
}
