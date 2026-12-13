// R2-C12: the Track adherence window follows the clock, not the day the screen was first built on.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/track/track_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  testWidgets('a dinner cooked in the new week counts after the clock rolls over Friday midnight', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.people).insert(PeopleCompanion.insert(id: 'him', name: 'Abdo'));
    await db.into(db.dishes).insert(DishesCompanion.insert(id: 'a', name: 'Dish A', mealType: 'dinner'));
    // Fri 18 Dec dinner, cooked. Thursday 17 Dec 23:59 the window ends on the 17th: not in it yet.
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
        id: 'p1', day: DateTime(2026, 12, 18), slot: 'dinner', dishId: const Value('a'), status: const Value('cooked')));
    final clock = FakeClock(DateTime(2026, 12, 17, 23, 59));
    await pumpScreen(t, db, const TrackScreen(), clock: clock);
    await t.scrollUntilVisible(find.text('Dinners: planned vs cooked'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('1 of 1 cooked'), findsNothing);
    clock.t = DateTime(2026, 12, 18, 0, 1);
    ProviderScope.containerOf(t.element(find.byType(TrackScreen))).read(clockProvider.notifier).refresh();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('1 of 1 cooked'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });
}
