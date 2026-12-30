import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/planner/quick_fill.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/planner/starter_menu.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';

import 'helpers.dart';

/// A starter menu made of the fixture pool only (the real seed dishes are not needed).
StarterMenu fixtureMenu() {
  List<StarterDay> week(List<String> dinners, String bf) => [for (final d in dinners) StarterDay(breakfast: bf, dinner: d)];
  return StarterMenu([
    week(['fish0', 'red0', 'chk0', 'chk1', 'redE0', 'shr0', 'chk2'], 'bfO'),
    week(['fish1', 'redE1', 'chk3', 'chk2', 'red1', 'shr1', 'chk1'], 'bfH'),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  final fri = DateTime(2026, 12, 4);
  DateTime day(int i) => DateTime(2026, 12, 4 + i);

  setUp(() async {
    db = memDb();
    planClock = () => fri;
    await addPeople(db);
    await seedPool(db);
  });
  tearDown(() {
    planClock = today;
    return db.close();
  });

  Future<List<PlanEntry>> live() => SwipeRepository(db).weekEntries(fri);
  Future<Map<DateTime, String?>> slot(String s) async => {for (final e in await live()) if (e.slot == s) e.day: e.dishId};
  Future<QuickFillResult> fill({DateTime? now, StarterMenu? menu}) =>
      fillAndConfirmWeek(db, fri, menu: menu ?? fixtureMenu(), reminders: false, today: now ?? fri);

  Future<void> confirmedOther(int weeksBack) => setSetting(db, confirmedKey(addDays(fri, -7 * weeksBack)), ConfirmStamp(fri, 'x').encode());

  test('the real starter menu asset has two full weeks', () async {
    final m = await loadStarterMenu();
    expect(m!.weeks, hasLength(2));
    for (final w in m.weeks) {
      expect(w, hasLength(7));
      for (final d in w) {
        expect(d.breakfast, isNotNull);
        expect(d.dinner, isNotNull);
      }
    }
    expect(m.weeks[0][0].dinner, 'dish-scout-singari-sea-bass');
    expect(m.weeks[1][6].dinner, 'dish-lib-main-005');
  });

  test('no week confirmed yet: starter week 1, confirmed with shopping and prep', () async {
    final r = await fill();
    expect(r.starterWeek, 1);
    expect(r.confirmed, isTrue);
    expect((r.dinners, r.breakfasts), (7, 7));
    expect(r.empty, isEmpty);
    final d = await slot('dinner');
    expect([for (var i = 0; i < 7; i++) d[day(i)]], ['fish0', 'red0', 'chk0', 'chk1', 'redE0', 'shr0', 'chk2']);
    expect((await slot('breakfast')).values.toSet(), {'bfO'});
    expect((await live()).where((e) => e.carbDay).length, inInclusiveRange(2, 3));
    expect(ConfirmStamp.parse(await getSetting(db, confirmedKey(fri)))!.hash, planHash(await live()));
    expect(await db.select(db.prepSessions).get(), isNotEmpty);
  });

  test('one starter week used: week 2; both used: the automatic draft; a cleared week gets its own starter week again', () async {
    await setSetting(db, starterKey(addDays(fri, -7)), '1');
    expect((await fill()).starterWeek, 2);
    expect((await slot('dinner'))[fri], 'fish1');
    expect(await getSetting(db, starterKey(fri)), '2');

    await (db.delete(db.planEntries)).go();
    expect((await fill()).starterWeek, 2, reason: 'the same week again, not the automatic draft');

    await (db.delete(db.planEntries)).go();
    await removeSetting(db, starterKey(fri));
    await setSetting(db, starterKey(addDays(fri, -14)), '1');
    await setSetting(db, starterKey(addDays(fri, -7)), '2');
    final r = await fill();
    expect(r.starterWeek, isNull);
    expect(r.dinners, 7);
  });

  test('weeks confirmed by hand before do not use up the starter menu', () async {
    await confirmedOther(1);
    await confirmedOther(2);
    expect((await fill()).starterWeek, 1);
  });

  test('never overwrites a planned, typed, cooked or past slot', () async {
    Future<void> entry(String id, int i, String s, {String? dish, String? text, String status = 'planned'}) => db.into(db.planEntries).insert(
        PlanEntriesCompanion.insert(id: id, day: day(i), slot: s, dishId: Value(dish), freeText: Value(text), status: Value(status)));
    await entry('mine', 4, 'dinner', dish: 'chk3');
    await entry('typed', 5, 'dinner', text: 'At mum');
    await entry('done', 3, 'dinner', dish: 'redE2', status: 'cooked');
    await entry('bf', 3, 'breakfast', dish: 'bfH');
    final r = await fill(now: day(3)); // Monday: Fri, Sat and Sun are past
    final es = await live();
    expect(es.where((e) => e.day.isBefore(day(3))), isEmpty);
    for (final id in ['mine', 'typed', 'done', 'bf']) {
      expect(es.where((e) => e.id == id), hasLength(1), reason: id);
    }
    expect(es.singleWhere((e) => e.id == 'mine').dishId, 'chk3');
    expect(es.where((e) => e.slot == 'dinner'), hasLength(4)); // Mon..Thu, one per day
    expect(es.where((e) => e.slot == 'breakfast'), hasLength(4));
    expect((r.dinners, r.breakfasts), (1, 3));
    // mid-week the automatic draft fills the rest: the starter week is kept for a whole week
    expect((await slot('dinner'))[day(6)], isNotNull);
    expect(r.starterWeek, isNull);
    expect(await getSetting(db, starterKey(fri)), isNull);
  });

  test('on Saturday the starter week is still used for the rest of the week', () async {
    final r = await fill(now: day(1));
    expect(r.starterWeek, 1);
    expect((await slot('dinner'))[day(6)], 'chk2');
  });

  test('two phones that fill the same week before they sync make the same rows', () async {
    await setSetting(db, 'supabase.householdId', 'home');
    Future<Map<String, String?>> rows() async => {for (final e in await live()) e.id: e.dishId};
    Future<Set<String>> sessions() async => {for (final s in await db.select(db.prepSessions).get()) if (!s.deleted) s.id};
    await fill();
    final first = await rows();
    final firstSessions = await sessions();
    expect(first, hasLength(14));
    await db.delete(db.planEntries).go(); // stands in for the other phone: nothing synced yet
    await db.delete(db.prepSessions).go();
    await removeSetting(db, starterKey(fri));
    await fill();
    expect(await rows(), first);
    expect(await sessions(), firstSessions);
    // a slot that was cleared here gets a new row, never a clash with the old one
    await (db.update(db.planEntries)..where((t) => t.day.equals(day(2)))).write(const PlanEntriesCompanion(deleted: Value(true)));
    final again = await fill();
    expect((again.dinners, again.breakfasts, again.empty.length), (1, 1, 0));
  });

  test('a missing, dropped or blocked starter dish is replaced by the draft', () async {
    await addIng(db, 'ing-okra', 'Okra', flags: ['her_excluded']);
    await addDish(db, 'blocked', protein: 'chicken', ingredients: [
      {'ingredientId': 'ing-okra', 'name': 'okra'}
    ]);
    await (db.update(db.dishes)..where((t) => t.id.equals('red0'))).write(const DishesCompanion(status: Value('drop')));
    final base = fixtureMenu().weeks[0];
    final menu = StarterMenu([
      [
        const StarterDay(breakfast: 'gone', dinner: 'gone'),
        base[1], // red0, dropped
        const StarterDay(breakfast: 'bfO', dinner: 'blocked'),
        ...base.sublist(3),
      ]
    ]);
    final r = await fill(menu: menu);
    expect(r.empty, isEmpty);
    final d = await slot('dinner');
    expect(d.values, everyElement(isNot(anyOf('gone', 'red0', 'blocked'))));
    expect(d.values.toSet(), hasLength(7));
    expect(d[day(3)], 'chk1'); // the good starter days stay
    expect((await slot('breakfast'))[fri], isNotNull);
  });

  test('a second tap adds nothing, during the run or after it', () async {
    final a = fill(), b = fill();
    expect(identical(a, b), isTrue);
    await a;
    final ids = {for (final e in await live()) e.id};
    expect(ids, hasLength(greaterThanOrEqualTo(14)));
    final again = await fill();
    expect((again.dinners, again.breakfasts, again.confirmed), (0, 0, true));
    expect({for (final e in await live()) e.id}, ids);
  });

  test('a day nothing can fill is named and the rest is still confirmed', () async {
    await (db.delete(db.dishes)..where((t) => t.mealType.equals('breakfast'))).go();
    final r = await fill();
    expect(r.confirmed, isTrue);
    expect(r.empty.map((e) => e.slot).toSet(), {'breakfast'});
    expect(r.empty, hasLength(7));
  });
}
