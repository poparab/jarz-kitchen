import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';
import 'package:jarz_kitchen/features/today/service_on_today.dart';

PrepBatch batch(String id, String comp, DateTime useBy, {double left = 100, String status = 'active'}) => PrepBatch(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      componentId: comp,
      name: comp,
      madeOn: DateTime(2026, 12, 11),
      useBy: useBy,
      qty: 309,
      qtyLeft: left,
      unit: 'g',
      location: 'fridge',
      status: status,
    );

void main() {
  final day = DateTime(2026, 12, 14);

  test('Today and Cook mode share one stock lookup: oldest use-by that is still good on the day', () {
    final all = [
      batch('old', 'cmp-bulgogi', DateTime(2026, 12, 13)), // gone bad before the dinner
      batch('b2', 'cmp-bulgogi', DateTime(2026, 12, 16)),
      batch('b1', 'cmp-bulgogi', DateTime(2026, 12, 15)),
      batch('x', 'cmp-other', DateTime(2026, 12, 20)),
    ];
    expect(stockForPull(all, 'cmp-bulgogi', day)!.id, 'b1');
    expect(stockForPull(all, 'cmp-missing', day), isNull);
    expect(stockForPull([batch('e', 'c', DateTime(2026, 12, 20), left: 0)], 'c', day), isNull);
    expect(stockForPull([batch('u', 'c', DateTime(2026, 12, 20), status: 'used')], 'c', day), isNull);
    expect(stockForPull([batch('t', 'c', day)], 'c', day), isNotNull); // use-by is inclusive
  });

  test('the pull tick key is per day and dish (Today and Cook mode read the same setting)', () {
    expect(pullTicksKey(day, 'dish-b5'), 'cook.pullTicks.${pullTicksKey(day, 'dish-b5').split('.')[2]}.dish-b5');
    expect(pullTicksKey(day, 'dish-b5'), isNot(pullTicksKey(DateTime(2026, 12, 15), 'dish-b5')));
    expect(decodeTicks('[0,2]'), {0, 2});
  });
}
