import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/dish_status.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';

void main() {
  test('first single keep moves want_to_try to active', () {
    expect(nextDishStatus('want_to_try', {'him': 'keep'}), 'active');
    expect(nextDishStatus('active', {'him': 'keep'}), 'active');
  });
  test('both keep -> keep', () {
    expect(nextDishStatus('want_to_try', {'him': 'keep', 'her': 'keep'}), 'keep');
  });
  test('drop and tweak win, drop first', () {
    expect(nextDishStatus('active', {'him': 'keep', 'her': 'drop'}), 'drop');
    expect(nextDishStatus('active', {'him': 'tweak', 'her': 'keep'}), 'tweak');
    expect(nextDishStatus('active', {'him': 'tweak', 'her': 'drop'}), 'drop');
  });
  test('no ratings leaves the status', () {
    expect(nextDishStatus('want_to_try', {}), 'want_to_try');
  });
  test('Arabic step text with fallback', () {
    const a = CookStep(text: 'Sear', textAr: 'حمّر');
    const b = CookStep(text: 'Sear');
    expect(stepTextFor(a, arabic: true), 'حمّر');
    expect(stepTextFor(a, arabic: false), 'Sear');
    expect(stepTextFor(b, arabic: true), 'Sear');
  });
}
