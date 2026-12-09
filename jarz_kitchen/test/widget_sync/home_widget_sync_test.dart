import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/widget/home_widget_sync.dart';

void main() {
  const sched = '{"swimDays":[1,3],"gymDays":[5],"homeDays":[2]}';

  test('trainingLabel', () {
    expect(trainingLabel(sched, 1), 'Swim');
    expect(trainingLabel(sched, 5), 'Gym');
    expect(trainingLabel(sched, 2), 'Home workout');
    expect(trainingLabel(sched, 7), 'Rest');
    expect(trainingLabel(null, 1), 'Rest');
    expect(trainingLabel('nope', 1), 'Rest');
  });

  test('buildWidgetContent', () {
    final fri = DateTime(2026, 12, 11);
    final c = buildWidgetContent(
      now: fri,
      dinnerName: 'Lamb kebab',
      dinnerActiveMin: 18,
      dinnerDishId: 'dish-a1',
      bagLabel: 'Chicken tikka',
      scheduleJson: sched,
    );
    expect(c.dinner, 'Dinner: Lamb kebab · 18 min');
    expect(c.bag, 'Move tonight: Chicken tikka');
    expect(c.training, 'Training: Gym');
    expect(c.weighIn, 'Weigh-in due today');
    expect(c.dishId, 'dish-a1');
    final d = buildWidgetContent(now: DateTime(2026, 12, 9), weighedInToday: true);
    expect(d.dinner, 'Dinner: not planned');
    expect(d.bag, 'Bag to move: none');
    expect(d.weighIn, 'Weigh-in: not due');
    expect(d.dishId, isNull);
    expect(buildWidgetContent(now: fri, weighedInToday: true).weighIn, 'Weigh-in: not due');
  });

  test('routeFromWidgetUri', () {
    expect(routeFromWidgetUri(Uri.parse('jarzkitchen://widget/cook/dish-a1')), '/cook/dish-a1');
    expect(routeFromWidgetUri(Uri.parse('jarzkitchen://widget/open')), isNull);
    expect(routeFromWidgetUri(null), isNull);
  });

  test('computeWidgetContent reads the database', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final fri = DateTime(2026, 12, 11, 15);
    final day = DateTime(2026, 12, 11);
    await db.into(db.dishes).insert(DishesCompanion.insert(
        id: 'dish-a1', name: 'Lamb kebab', mealType: 'dinner', activeMin: const Value(18)));
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
        id: 'p1', day: day, slot: 'dinner', dishId: const Value('dish-a1')));
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'b1',
        label: 'Tikka bag',
        packedOn: day,
        cookDay: Value(day.add(const Duration(days: 1)))));
    await db.into(db.settings).insert(SettingsCompanion.insert(key: 'train.schedule', value: sched));
    var c = await computeWidgetContent(db, now: fri);
    expect(c.dinner, 'Dinner: Lamb kebab · 18 min');
    expect(c.bag, 'Move tonight: Tikka bag');
    expect(c.training, 'Training: Gym');
    expect(c.weighIn, 'Weigh-in due today');
    await db.into(db.weighIns).insert(
        WeighInsCompanion.insert(id: 'w1', person: 'him', day: day, kg: 140));
    c = await computeWidgetContent(db, now: fri);
    expect(c.weighIn, 'Weigh-in: not due');
  });
}
