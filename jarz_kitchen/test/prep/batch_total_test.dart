// R2-U9: a component cooked once and split fridge / freezer shows ONE total, in the task title and in the batch
// sheet's numbers (both come from mergeSplitFreeze).
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';

PlannedBatch batch({required bool frozen, required double qty, required double need}) => PlannedBatch(
      key: 'cmp-shawarma@friday${frozen ? '~frozen' : ''}',
      componentId: 'cmp-shawarma',
      name: 'Shawarma chicken (sliced)',
      session: 'friday',
      frozen: frozen,
      needQty: need,
      qty: qty,
      unit: 'g',
      scale: qty / 200,
      lines: [IngredientLine(name: 'Chicken', qty: qty, unit: 'g')],
      activeMin: 11,
      passiveMin: 120,
      useBy: DateTime(2026, 12, 20),
      firstNeedDay: 1,
      lastNeedDay: 6,
    );

void main() {
  final fridge = batch(frozen: false, qty: 379.5, need: 330);
  final freezer = batch(frozen: true, qty: 189.7, need: 165);

  test('the merged batch is the sum of both parts, with scaled lines', () {
    final m = mergeSplitFreeze(fridge, [fridge, freezer]);
    expect(m.batch!.qty, closeTo(569.2, 0.01));
    expect(m.batch!.needQty, closeTo(495, 0.01));
    expect(m.batch!.scale, closeTo(569.2 / 200, 0.001));
    expect(m.batch!.lines.single.qty, closeTo(569.2, 0.1));
    expect(m.freezerPart, same(freezer));
    // the freezer part alone has no task of its own
    expect(mergeSplitFreeze(freezer, [fridge, freezer]).batch, isNull);
    // a lone batch is shown as it is
    expect(mergeSplitFreeze(fridge, [fridge]).batch, same(fridge));
  });

  test('the task title and the sheet agree on the number', () {
    final list = PrepList([fridge, freezer], const []);
    final title = miseSessionTasks(list, 'friday').firstWhere((t) => t.task.title.startsWith('Make Shawarma')).task.title;
    final shown = MiseSnapshot([fridge, freezer], const []).displayFor(fridge.taskKey)!;
    expect(title, contains(prepQtyText(shown.batch.qty, 'g')));
    expect(title, contains('(part to freeze)'));
    expect(shown.batch.qty, greaterThan(fridge.qty), reason: 'not the fridge part alone (379.5 g)');
  });
}
