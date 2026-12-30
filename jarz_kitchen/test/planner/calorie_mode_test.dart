import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/rules/breakfast_rules.dart';
import 'package:jarz_kitchen/features/planner/rules/calorie_mode.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_deck.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  final fri = DateTime(2026, 12, 4);

  setUp(() async {
    db = memDb();
    planClock = () => fri;
    await addPeople(db);
    await db.update(db.people).write(const PeopleCompanion(kcalMax: Value(1600)));
    await seedPool(db);
    // every class has light dinners and loved rich ones
    const richIds = {'chk0', 'red0', 'red1', 'redE0', 'fish0', 'shr0'};
    for (final d in await db.select(db.dishes).get()) {
      if (d.mealType != 'dinner') continue;
      final rich = richIds.contains(d.id);
      await (db.update(db.dishes)..where((t) => t.id.equals(d.id)))
          .write(DishesCompanion(kcalPerPortion: Value(rich ? 900 : 450), status: Value(rich ? 'keep' : 'active')));
    }
  });
  tearDown(() {
    planClock = today;
    return db.close();
  });

  Future<int> richCount(Iterable<String> ids) async {
    final byId = {for (final d in await db.select(db.dishes).get()) d.id: d};
    return ids.where((id) => isRichDinner(byId[id]!)).length;
  }

  Future<List<String>> draftIds(int seed) async =>
      [for (final c in await draftWeek(db, fri, seed: seed)) if (c.slot.value == 'dinner') c.dishId.value!];

  test('relaxed is the default: no kcal cap, at most 2 rich dinners', () async {
    final ctx = await loadDraftContext(db, fri);
    expect(ctx.input.caps, isNull);
    expect(ctx.input.maxRichDinners, maxRichDinnersPerWeek);
    var most = 0;
    for (var s = 0; s < 8; s++) {
      final ids = await draftIds(s);
      expect(ids, hasLength(7));
      final n = await richCount(ids);
      expect(n, lessThanOrEqualTo(2), reason: 'seed $s: $ids');
      if (n > most) most = n;
    }
    expect(most, 2); // rich dinners are not avoided for calories
  });

  test('strict keeps the daily kcal cap', () async {
    await setSetting(db, calorieModeKey, calorieStrict);
    final ctx = await loadDraftContext(db, fri);
    expect(ctx.input.caps, isNotNull);
    expect(ctx.input.maxRichDinners, isNull);
    for (var s = 0; s < 8; s++) {
      expect(await richCount(await draftIds(s)), 0, reason: 'seed $s');
    }
  });

  test('swipe auto-fill stops at 2 rich dinners', () async {
    final ctx = await loadDraftContext(db, fri);
    for (var s = 0; s < 8; s++) {
      final deck = SwipeDeck(ctx.input, seed: s)..autoFill();
      final ids = deck.assignWeek().dinners.values.toList();
      expect(ids, hasLength(7));
      expect(await richCount(ids), lessThanOrEqualTo(2), reason: 'seed $s: $ids');
    }
  });

  test('Fri/Sat get a breakfast when every breakfast is tagged office, with no repeat on the next day', () async {
    await (db.update(db.dishes)..where((t) => t.mealType.equals('breakfast'))).write(const DishesCompanion(tagsJson: Value('["office","breakfast_v2"]')));
    final bf = [for (final c in await draftWeek(db, fri, seed: 1)) if (c.slot.value == 'breakfast') c]..sort((a, b) => a.day.value.compareTo(b.day.value));
    expect(bf, hasLength(7));
    for (var i = 1; i < bf.length; i++) {
      expect(bf[i].dishId.value, isNot(bf[i - 1].dishId.value), reason: 'day $i');
    }
  });

  test('the office oven is always available', () {
    expect(applianceAvailable(ServiceCard.parse('{"appliance":"oven"}'), const {}), isTrue);
    expect(applianceAvailable(ServiceCard.parse('{"appliance":"toaster"}'), const {}), isFalse);
  });
}
