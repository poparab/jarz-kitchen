import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/today/active_time_chip.dart';

void main() {
  test('total shows only when clearly larger than active', () {
    expect(clearTotalMin(5, 16), 16);
    expect(clearTotalMin(5, 9), isNull);
    expect(clearTotalMin(5, 10), 10);
    expect(clearTotalMin(10, null), isNull);
  });
}
