// R3-U6: "N of M tasks done" counts the rows "Next up" can show; rest/set rows are not counted.
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_screen.dart' show progressTasks;

ScheduledTask t(String key, String kind) => ScheduledTask(key: key, dishId: 'd', title: key, who: 'her', kind: kind, startMin: 0, endMin: 10);

void main() {
  test('progressTasks leaves out the passive rest rows, so 34 of 34 reads as done when Next up is empty', () {
    final all = [t('a', 'hands'), t('b', 'oven'), t('c', 'burner'), t('rest1', 'passive'), t('rest2', 'passive'), t('rest3', 'passive')];
    final counted = progressTasks(all);
    expect(counted.map((x) => x.key), ['a', 'b', 'c']);
    final done = {'a': true, 'b': true, 'c': true};
    expect(counted.where((x) => done[x.key] ?? false).length, counted.length);
  });
}
