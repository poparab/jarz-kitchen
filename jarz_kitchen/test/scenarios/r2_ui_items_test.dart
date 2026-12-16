// Round 2 screen-audit items that live in the prep engine (R2-U1, U3/U4, U6, U8, U10, U16, U17).
@Timeout(Duration(minutes: 10))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';
import 'harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('R2-U1 no raw-chicken marinate step is scheduled on Saturday for a Mon-Thu dinner (seed check)', () async {
    final bad = <String>[];
    for (final id in w.dishes.keys.where((k) => k.contains('a3') || k.contains('b3') || k.contains('joojeh') || k.contains('lemon-garlic'))) {
      final d = w.dishes[id]!;
      if (d.mealType != 'dinner') continue;
      for (var i = 3; i <= 6; i++) {
        await w.reset();
        await w.entry(day(i), 'dinner', id);
        final built = await w.buildAll(fri);
        for (final t in built['saturday']!.result.tasks.where((t) => t.dishId == id)) {
          if (RegExp(r'marinat|coat|cube', caseSensitive: false).hasMatch(t.title)) bad.add('$id +$i: ${t.title}');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(5).join('\n'));
  });

  group('R2-U3/U4 tomorrow\'s protein note', () {
    FreezerBag bag({String status = 'thawing', String location = 'fridge', DateTime? cook}) => FreezerBag(
        id: 'b',
        updatedAt: DateTime(2026),
        deleted: false,
        dishId: 'd1',
        label: 'Joojeh bag',
        treatment: 'Joojeh kabab',
        packedOn: day(0),
        cookDay: cook ?? day(3),
        location: location,
        status: status,
        emergencyBuffer: false);

    test('a fridge bag, shopping day, and nothing prepared', () {
      expect(tomorrowProteinNote(day(3), [bag()], {'d1'}), contains('Already in the fridge: Joojeh kabab'));
      expect(tomorrowProteinNote(day(3), [bag()], {'d1'}, arabic: true), isNot(contains('Already')));
      expect(tomorrowProteinNote(fri, const [], {'d1'}), contains('shopping day'));
      expect(tomorrowProteinNote(day(4), const [], {'d1'}), isNull);
      expect(tomorrowProteinNote(day(4), [bag(status: 'frozen', location: 'freezer')], {'d1'}), isNull, reason: 'a frozen bag has its own "move it" card');
      expect(hasBagFor([bag()], 'd1', day(3)), isTrue);
      expect(hasBagFor([bag()], 'd1', day(4)), isFalse);
    });
  });

  group('R2-U6 the Tuesday session leaves room for the dinner', () {
    test('cap = 45 minus the dinner\'s firing time (30 for a 15 min dinner), never below 15', () {
      PlannedDish dinner(int fire) => PlannedDish(
          dishId: 'd',
          name: 'd',
          slot: 'dinner',
          day: day(4),
          tasks: [PrepTask(id: 'cook', title: 'Fire', when: 'cook_day', kind: 'burner', minutes: fire)]);
      expect(midweekCapFor([dinner(15)], day(4)), 30);
      expect(midweekCapFor([dinner(40)], day(4)), 15);
      expect(midweekCapFor([dinner(15)], day(5)), midweekHandsCapMin, reason: 'another night');
      expect(midweekCapFor(const [], day(4)), midweekHandsCapMin);
    });

    test('over seeded weeks the mid-week session fits its cap or names what is left over', () async {
      final repo = PrepRepository(w.db);
      final bad = <String>[];
      for (var seed = 0; seed < 8; seed++) {
        await w.reset();
        await w.autoWeek(fri, seed, midweek: DateTime.tuesday);
        final s = await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false, now: day(-1));
        final snap = MiseSnapshot.decode(await getSetting(w.db, miseSettingKey(s.row.id)));
        final cap = snap.capMin ?? midweekHandsCapMin;
        expect(cap, lessThanOrEqualTo(midweekHandsCapMin));
        final hands = summarizeSession(s.result.tasks).handsMin;
        if (hands > cap && snap.hints.isEmpty && snap.moved.isEmpty) bad.add('seed $seed: $hands min vs cap $cap, nothing named');
      }
      expect(bad, isEmpty);
    });
  });

  group('R2-U8 "Plan changed" is a real plan change; a rebuild keeps the ticks', () {
    test('fingerprint: cooking or renaming does not change it, a swapped dish does', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db);
      final a = await repo.planFingerprint(fri);
      expect(await repo.planFingerprint(fri), a);
      final e = (await (w.db.select(w.db.planEntries)..where((t) => t.slot.equals('dinner') & t.deleted.equals(false))).get()).first;
      await (w.db.update(w.db.planEntries)..where((t) => t.id.equals(e.id))).write(const PlanEntriesCompanion(status: Value('cooked')));
      expect(await repo.planFingerprint(fri), a, reason: 'cooked counts like planned');
      await (w.db.update(w.db.planEntries)..where((t) => t.id.equals(e.id))).write(const PlanEntriesCompanion(status: Value('skipped')));
      expect(await repo.planFingerprint(fri), isNot(a));
    });

    test('the saved fingerprint matches right after a build and differs only after a plan edit', () async {
      await w.reset();
      final d = await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db);
      final built = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: day(-1));
      Future<bool> changed() async => (await getSetting(w.db, prepFingerprintKey(built.row.id))) != await repo.planFingerprint(fri);
      expect(await changed(), isFalse);
      final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.proteinType == w.dishes[d[5]!]!.proteinType && x.id != d[5] && x.status == 'active' && !d.values.contains(x.id));
      await PlanRepository(w.db).setSlot(day(5), 'dinner', other.id);
      expect(await changed(), isTrue);
    });

    test('a rebuild keeps the ticks of tasks that still exist', () async {
      await w.reset();
      await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
      final repo = PrepRepository(w.db);
      final b = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: day(-1));
      final first = b.result.tasks.firstWhere((t) => !t.key.contains(':pack-') && !t.key.startsWith('session:shop'));
      await repo.setDone(b.row, first.key, true);
      final again = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: day(-1));
      expect(decodeDone(again.row.doneJson)[first.key], isTrue);
    });
  });

  test('R2-U10 the bag is packed on the day its pack task is ticked', () async {
    await w.reset();
    await w.autoWeek(fri, 3, midweek: DateTime.tuesday);
    final packDate = DateTime(2026, 12, 23);
    final repo = PrepRepository(w.db, clock: () => DateTime(2026, 12, 23, 18));
    final b = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: day(-1));
    final pack = b.result.tasks.firstWhere(
      (t) => t.key.contains(':pack-') && !(parsePackKey(t.key)?.cookDay.isBefore(packDate) ?? true),
    );
    final label = await repo.setDone(b.row, pack.key, true);
    expect(label, contains('packed 23 Dec'));
  });

  group('R2-U16 an unplanned week builds nothing', () {
    test('no plan: weekHasPlan is false and an empty Friday has no shop walk', () async {
      await w.reset();
      expect(await PrepRepository(w.db).weekHasPlan(DateTime(2027, 1, 1)), isFalse);
      final r = scheduleWeekSession(kind: 'friday', sessionDay: fri, planned: const [], list: const PrepList([], []));
      expect(r.tasks, isEmpty);
    });
  });

  group('R2-U17 sensible numbers in prep tasks', () {
    PlannedBatch b(double q, String unit) => PlannedBatch(
        key: 'cmp-x@friday', componentId: 'cmp-x', name: 'Boiled eggs', session: 'friday', needQty: q, qty: q, unit: unit, scale: 1, activeMin: 5, useBy: day(5), firstNeedDay: 1, lastNeedDay: 5);
    String title(double q, String unit) => miseSessionTasks(PrepList([b(q, unit)], const []), 'friday').first.task.title;

    test('pieces are whole, grams round sensibly', () {
      expect(title(16.1, 'pc'), 'Make Boiled eggs - 16 pc');
      expect(title(17.3, 'g'), 'Make Boiled eggs - 17 g');
      expect(title(163, 'g'), 'Make Boiled eggs - 165 g');
      expect(title(2.5, 'g'), 'Make Boiled eggs - 2.5 g');
    });
  });

  test('R2: a Friday dinner\'s sauces are "made in tonight\'s prep", not missing; another day is still fromPrep', () {
    final dish = w.dishes.values.firstWhere((d) => ServiceCard.parse(d.serviceJson).pull.any((p) => p.componentId != null) && d.mealType == 'dinner');
    final item = ServiceCard.parse(dish.serviceJson).pull.firstWhere((p) => p.componentId != null);
    PullNeed need(DateTime cook) => pullNeedFor(item: item, dish: dish, components: w.comps, cookDay: cook, plannedOnCookDay: true);
    final fridayNeed = need(fri);
    expect(fridayNeed, anyOf(PullNeed.madeTonight, PullNeed.atThaw, PullNeed.makeFresh));
    expect(need(day(1)), isNot(PullNeed.madeTonight));
  });
}
