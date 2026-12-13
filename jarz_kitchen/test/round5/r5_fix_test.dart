// Round 5 fixes: B1 (Next up = header count), B2 (Arabic pull list), B4 (Friday fresh fish), B5 (Arabic freezer note),
// B6 (water is never a shopping row), R4-B10 (reheat entry on the next Friday in the fingerprint).
@Timeout(Duration(minutes: 10))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/group_names_ar.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/service_card_of.dart';
import 'package:jarz_kitchen/features/library/dish_edit_screen.dart' show freezerOverlay;
import 'package:jarz_kitchen/features/prep/prep_list.dart' show reheatNote;
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/shop/shopping_generator.dart';

import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);

ScheduledTask st(String key, String kind, String who, {int start = 0}) =>
    ScheduledTask(key: key, dishId: key.startsWith('session:') ? 'session' : 'd', title: key, who: who, kind: kind, startMin: start, endMin: start + 10);

final _latin = RegExp(r'[A-Za-z]');

void main() {
  setUpAll(() => w.init(clock: DateTime(2026, 12, 17, 18)));
  tearDownAll(() => w.close());

  test('R5-B1: the shop walk is counted, and Next up lists exactly the counted tasks that are not ticked', () {
    final all = [st('session:shop-him', 'hands', 'him'), st('session:shop-her', 'hands', 'her'), st('a', 'hands', 'him', start: 30), st('rest', 'passive', 'him'), st('b', 'oven', 'her', start: 30)];
    final counted = countedTasks(all);
    expect(counted.map((t) => t.key), ['session:shop-him', 'session:shop-her', 'a', 'b']);
    expect(nextUpTasks(all, const {}, 'him').map((t) => t.key), ['session:shop-him', 'a']);
    // header says N of N exactly when Next up says nothing left
    final done = {for (final t in all) t.key: true};
    expect(counted.where((t) => done[t.key] ?? false).length, counted.length);
    expect(nextUpTasks(all, done, 'him'), isEmpty);
    expect(nextUpTasks(all, done, 'her'), isEmpty);
    // the header count with only the walk left undone is "not done", and Next up lists it
    final part = {for (final t in counted) t.key: !t.key.startsWith('session:shop')};
    expect(counted.where((t) => part[t.key] ?? false).length, lessThan(counted.length));
    expect(nextUpTasks(all, part, 'him').map((t) => t.key), ['session:shop-him']);
  });

  test('R5-B1: on a built week, ticking every counted task leaves Next up empty for both of them', () async {
    await w.reset();
    await w.autoWeek(fri, 3);
    final built = await w.buildAll(fri);
    for (final b in built.values) {
      final tasks = b.result.tasks;
      final done = {for (final t in countedTasks(tasks)) t.key: true};
      expect(nextUpTasks(tasks, done, 'him'), isEmpty, reason: 'him');
      expect(nextUpTasks(tasks, done, 'her'), isEmpty, reason: 'her');
    }
    expect(countedTasks(built['friday']!.result.tasks).any((t) => t.key.startsWith('session:shop')), isTrue);
  });

  test('R5-B2: every dinner pull list is in Arabic words (no Latin letters), every seed group heading has an Arabic name', () {
    final namesAr = {for (final i in w.ings.values) if ((i.nameAr ?? '').isNotEmpty) i.id: i.nameAr!};
    final bad = <String>[];
    var derived = 0;
    for (final d in w.dishes.values.where((d) => d.mealType == 'dinner')) {
      final card = serviceCardOf(d, namesAr: namesAr);
      if (ServiceCard.parse(d.serviceJson).isEmpty) derived++;
      for (final p in card.pull) {
        final ar = p.textAr ?? '';
        if (_latin.hasMatch(ar)) bad.add('${d.id}${d.status == 'active' ? ' (active)' : ''}: $ar');
      }
      for (final l in decodeList(d.ingredientsJson, IngredientLine.fromJson)) {
        final g = (l.group ?? '').trim();
        if (g.isNotEmpty) expect(ingredientGroupAr.containsKey(g), isTrue, reason: '${d.id}: group "$g" has no Arabic name');
      }
    }
    expect(derived, greaterThan(50));
    expect(bad, isEmpty, reason: '${bad.length} Arabic pull lines with Latin letters:\n${bad.take(15).join('\n')}');
  });

  test('R5-B4: Friday fresh fish loses "(thawed)" in both Arabic forms', () {
    String line(String ar) => '{"pull":[{"text":"Fish: sea bass in chermoula base (thawed)","textAr":"$ar"}]}';
    Dish dishWith(String ar) => Dish(
        id: 'd', updatedAt: DateTime(2026), deleted: false, name: 'd', mealType: 'dinner', heat: 1, difficulty: 'easy', status: 'active', source: 'manual',
        componentsJson: '[]', ingredientsJson: '[]', stepsJson: '[]', prepTasksJson: '[]', freezerJson: '{}', safetyJson: '{}', tagsJson: '[]', serviceJson: line(ar));
    for (final form in ['(متفلّج)', '(متفلجة)', '(متفلّجة)', '(متفلج)', '(مفكوكة)']) {
      final d = dishWith('قاروص في الشرمولة $form');
      expect(serviceCardOf(d, cookDay: DateTime(2026, 12, 18)).pull.single.textAr, 'قاروص في الشرمولة', reason: form);
      expect(serviceCardOf(d, cookDay: DateTime(2026, 12, 19)).pull.single.textAr, contains('('), reason: 'other days keep it: $form');
    }
    expect(serviceCardOf(dishWith('x (متفلّج)'), cookDay: DateTime(2026, 12, 18)).pull.single.text, 'Fish: sea bass in chermoula base');
  });

  test('R5-B5: every active freezable dish has an Arabic freezer note; editing the English note drops the old Arabic', () {
    final missing = <String>[];
    for (final d in w.dishes.values) {
      final f = FreezerInfo.parse(d.freezerJson);
      if (d.status == 'active' && f.freezable && (f.labelNote ?? '').isNotEmpty && (f.labelNoteAr ?? '').isEmpty) missing.add(d.id);
    }
    expect(missing, isEmpty);
    for (final id in ['dish-b1', 'dish-x1']) {
      final f = FreezerInfo.parse(w.dishes[id]!.freezerJson);
      expect(f.labelNoteAr, isNotNull, reason: id);
      expect(_latin.hasMatch(f.labelNoteAr!), isFalse, reason: id);
    }
    final orig = {'freezable': true, 'labelNote': 'Pulled beef · 315 g', 'labelNoteAr': 'لحمة مسحّبة · 315 جم', 'hisKeep': 1};
    final same = freezerOverlay(orig, const FreezerInfo(freezable: true, labelNote: 'Pulled beef · 315 g').toJson());
    expect(same['labelNoteAr'], 'لحمة مسحّبة · 315 جم');
    expect(same['hisKeep'], 1);
    final edited = freezerOverlay(orig, const FreezerInfo(freezable: true, labelNote: 'Pulled beef · 400 g').toJson());
    expect(edited.containsKey('labelNoteAr'), isFalse);
    expect(edited['labelNote'], 'Pulled beef · 400 g');
  });

  test('R5-B6: water (always_there) is never a shopping row, other drinks are', () {
    Ingredient ing(String id, String name, String flags) => Ingredient(
        id: id, updatedAt: DateTime(2026), deleted: false, nameEn: name, category: 'drinks', defaultShop: 'grocery', unit: 'ml', approved: true, flagsJson: flags);
    final dish = Dish(
        id: 'a', updatedAt: DateTime(2026), deleted: false, name: 'a', mealType: 'dinner', heat: 1, difficulty: 'easy', status: 'active', source: 'manual', componentsJson: '[]',
        ingredientsJson: encodeList(const [
          IngredientLine(ingredientId: 'ing-water', name: 'Water', qty: 300, unit: 'ml'),
          IngredientLine(ingredientId: 'ing-juice', name: 'Juice', qty: 100, unit: 'ml'),
        ]),
        stepsJson: '[]', prepTasksJson: '[]', freezerJson: '{}', safetyJson: '{}', tagsJson: '[]');
    final r = generateNeeds(ShoppingInputs(
      weekStart: fri,
      entries: [PlanEntry(id: '1', updatedAt: DateTime(2026), deleted: false, day: fri, slot: 'dinner', dishId: 'a', carbDay: false, status: 'planned')],
      dishes: {'a': dish},
      ingredients: [ing('ing-water', 'Water', '["always_there"]'), ing('ing-juice', 'Juice', '[]')],
    ));
    expect(r.needs.map((n) => n.name), ['Juice']);
    expect(decodeStrings(w.ings['ing-water']!.flagsJson), contains(alwaysThereFlag), reason: 'the seed flags tap water');
  });

  test('R4-B10: a reheat entry on the next Friday is part of this week\'s plan fingerprint; other next-Friday entries are not', () async {
    await w.reset();
    await w.autoWeek(fri, 3);
    final repo = PrepRepository(w.db);
    final before = await repo.planFingerprint(fri);
    final nextFri = DateTime(2026, 12, 25);
    final dinner = w.dishes.values.firstWhere((d) => d.mealType == 'dinner' && d.status == 'active').id;
    await w.db.into(w.db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), day: dateOnly(nextFri), slot: 'lunch', dishId: Value(dinner)));
    expect(await repo.planFingerprint(fri), before, reason: 'a plain next-week entry is not this week');
    await w.db.into(w.db.planEntries).insert(PlanEntriesCompanion.insert(id: newId(), day: dateOnly(nextFri), slot: 'lunch', dishId: Value(dinner), note: const Value(reheatNote)));
    expect(await repo.planFingerprint(fri), isNot(before), reason: 'the reheat adds a third to this week\'s dish');
  });
}
