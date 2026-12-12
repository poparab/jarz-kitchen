import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart';

ScheduledTask t(String kind, int s, int e) =>
    ScheduledTask(key: 'd:t', dishId: 'd', title: 'Marinate', who: 'him', kind: kind, startMin: s, endMin: e);

void main() {
  test('only non-hands tasks with a duration get a timer', () {
    expect(hasWaitPart(t('passive', 10, 70)), isTrue);
    expect(hasWaitPart(t('oven', 0, 40)), isTrue);
    expect(hasWaitPart(t('burner', 0, 25)), isTrue);
    expect(hasWaitPart(t('hands', 0, 15)), isFalse);
    expect(hasWaitPart(t('passive', 10, 10)), isFalse);
  });
  test('timer label', () => expect(prepTimerLabel('Marinate'), 'Prep: Marinate'));
}
