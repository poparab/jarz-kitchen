// Round 2: cook once, eat twice (leftover lunch) and the 2-dinner emergency buffer in the weekly numbers.
@Timeout(Duration(minutes: 5))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i, [DateTime? f]) => DateTime((f ?? fri).year, (f ?? fri).month, (f ?? fri).day + i);

Future<double> rowQty(String ingredientId, DateTime week) async => (await (w.db.select(w.db.shoppingItems)..where((t) => t.deleted.equals(false) & t.weekStart.equals(week) & t.ingredientId.equals(ingredientId))).get())
    .fold<double>(0, (a, r) => a + (r.qty ?? 0));

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('leftover lunch scales the protein by 4/3 (750 g -> 1 kg) and counts in the week it is cooked', () async {
    await w.reset();
    await w.entry(day(2), 'dinner', 'dish-b5'); // Sunday tenderloin, 750 g
    final dinner = (await w.db.select(w.db.planEntries).get()).single;
    expect(await PlanRepository(w.db).cookOnceEatTwice(dinner), isTrue);
    await ShopRepository(w.db).regenerate(fri);
    expect(await rowQty('ing-beef-tenderloin', fri), 1000);
  });

  test('Thursday dinner with a Friday lunch box buys 1 kg this week and nothing extra next week', () async {
    await w.reset();
    await w.entry(day(6), 'dinner', 'dish-b5');
    final dinner = (await w.db.select(w.db.planEntries).get()).single;
    expect(await PlanRepository(w.db).cookOnceEatTwice(dinner), isTrue);
    await ShopRepository(w.db).regenerate(fri);
    await ShopRepository(w.db).regenerate(day(7));
    expect(await rowQty('ing-beef-tenderloin', fri), 1000, reason: 'this week');
    expect(await rowQty('ing-beef-tenderloin', day(7)), 0, reason: 'next week must not buy the Friday lunch again');
  });

  test('a second prep session for a leftover dish does not invent a second pack bag', () async {
    await w.reset();
    await w.entry(day(3), 'dinner', 'dish-b5');
    final dinner = (await w.db.select(w.db.planEntries).get()).single;
    await PlanRepository(w.db).cookOnceEatTwice(dinner);
    final built = await w.buildAll(fri);
    final packs = built['friday']!.result.tasks.where((t) => t.key.contains(':pack-')).toList();
    expect(packs.length, 1);
  });
}
