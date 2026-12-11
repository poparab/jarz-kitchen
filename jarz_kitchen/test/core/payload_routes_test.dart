import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/notifications/payload_routes.dart';

void main() {
  test('every notification payload format maps to an app route', () {
    expect(routeForPayload('freezer:bag-123'), '/freezer');
    expect(routeForPayload('prep'), '/prep');
    expect(routeForPayload('marinade:dish-1'), '/prep');
    expect(routeForPayload('breakfast'), '/');
    expect(routeForPayload('/track'), '/track');
    expect(routeForPayload('/plan'), '/plan');
    expect(routeForPayload('/'), '/');
    expect(routeForPayload('/cook/dish-a1'), '/cook/dish-a1');
  });

  test('unknown or empty payloads do not navigate', () {
    expect(routeForPayload(null), isNull);
    expect(routeForPayload(''), isNull);
    expect(routeForPayload('   '), isNull);
    expect(routeForPayload('something-else'), isNull);
  });
}
