// Regression tests for the four prep bugs found in the web walkthrough (12 Dec 2026).
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/sync/done_merge.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';

import '../mise/fixtures.dart';

MiseComponent mc(
  String id, {
  int keeps = 7,
  bool freezable = false,
  int? freezerDays,
  String role = 'sauce',
  double yieldQty = 200,
}) =>
    MiseComponent(
      id: id,
      name: id,
      role: role,
      keepsDays: keeps,
      freezable: freezable,
      freezerDays: freezerDays,
      yieldQty: yieldQty,
      yieldUnit: 'g',
      prep: const ComponentPrep(activeMin: 10),
    );

MiseNeed need(String c, int day, double qty) =>
    MiseNeed(componentId: c, day: dayAt(day), qty: qty, unit: 'g', dishId: 'D', dishName: 'D');

PrepList plan(List<MiseNeed> needs, List<MiseComponent> comps, {Set<String> avoid = const {}}) =>
    buildPrepList(weekStart: fri, needs: needs, components: {for (final c in comps) c.id: c}, avoid: avoid);

void main() {
  group('bug 1: a tick only affects its own task and its own stock row', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<(PrepRepository, PrepSession, String, String)> friday() async {
      // a raw marinade made once and frozen (like Bulgogi marinade) and a split-freeze filling
      // (like Burrito chicken filling): two frozen batches in the same Friday session
      await addComponent(db, 'cmp-marinade', role: 'marinade', keeps: 3, freezable: true, freezerDays: 60, yieldQty: 269);
      await addComponent(db, 'cmp-filling', role: 'base', keeps: 3, freezable: true, freezerDays: 90, yieldQty: 560);
      await addAssemblyDish(db, 'asm1', comps: [
        {'role': 'marinade', 'componentId': 'cmp-marinade', 'qty': 269}
      ]);
      await addAssemblyDish(db, 'asm2', comps: [
        {'role': 'base', 'componentId': 'cmp-filling', 'qty': 400}
      ]);
      await addEntry(db, 'e1', dayAt(4), 'asm1');
      await addEntry(db, 'e2', dayAt(1), 'asm2');
      await addEntry(db, 'e3', dayAt(5), 'asm2');
      final repo = PrepRepository(db);
      final built = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false);
      const a = 'component:cmp-cmp-marinade@friday~frozen';
      // the filling is cooked once and split into a fridge and a freezer part: ONE task (the fridge key)
      const b = 'component:cmp-cmp-filling@friday';
      expect(built.result.tasks.map((t) => t.key), containsAll([a, b]));
      return (repo, built.row, a, b);
    }

    Future<List<String>> activeRows() async => [
          for (final r in await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false))).get()) r.componentId
        ];

    test('ticking one batch makes exactly its own stock row', () async {
      final (repo, row, a, b) = await friday();
      await repo.setDone(row, a, true);
      expect(await activeRows(), ['cmp-marinade']);
      final fresh = await repo.sessionFor(row.day, 'friday');
      expect(doneFlags(fresh!.doneJson)[a], isTrue);
      expect(doneFlags(fresh.doneJson).containsKey(b), isFalse);
    });

    test('two ticks that overlap both land (done flags and stock rows)', () async {
      final (repo, row, a, b) = await friday();
      await Future.wait([repo.setDone(row, a, true), repo.setDone(row, b, true)]);
      final fresh = await repo.sessionFor(row.day, 'friday');
      final flags = doneFlags(fresh!.doneJson);
      expect(flags[a], isTrue);
      expect(flags[b], isTrue);
      expect(await activeRows(), unorderedEquals(['cmp-marinade', 'cmp-filling', 'cmp-filling'])); // fridge + freezer jar
    });

    test('toggleDone flips from the stored state, so a double tap cannot tick the same task twice', () async {
      final (repo, row, a, b) = await friday();
      final r = await Future.wait([repo.toggleDone(row, a), repo.toggleDone(row, b), repo.toggleDone(row, a)]);
      expect(r.map((e) => e.done).toList(), [true, true, false]);
      final fresh = await repo.sessionFor(row.day, 'friday');
      final flags = doneFlags(fresh!.doneJson);
      expect(flags[a], isFalse);
      expect(flags[b], isTrue);
      expect(await activeRows(), ['cmp-filling', 'cmp-filling']);
    });

    test('a task key that is not a batch of this session creates nothing', () async {
      final (repo, row, _, _) = await friday();
      await repo.setDone(row, 'component:cmp-cmp-other@friday~frozen', true);
      expect(await activeRows(), isEmpty);
    });
  });

  group('bug 3: a component is prepped once a week; a fresh batch says why', () {
    test('greens that keep 5 days are one batch even when Friday is full', () {
      final l = plan([for (var d = 1; d <= 6; d++) need('greens', d, 150)], [mc('greens', keeps: 5)], avoid: {'greens@friday'});
      expect(l.batches.length, 1);
      expect(l.batches.single.session, 'saturday');
      expect(l.batches.single.why, isNull);
    });

    test('a kit that keeps 4 days gets a Tuesday batch only for the dinners it cannot reach, with the reason', () {
      final l = plan([for (var d = 1; d <= 6; d++) need('veg', d, 100)], [mc('veg', keeps: 4)], avoid: {'veg@friday'});
      expect(l.batches.map((b) => b.session).toList(), ['saturday', 'midweek']);
      final fresh = l.forSession('midweek').single;
      expect(fresh.firstNeedDay, 6);
      expect(fresh.why, contains('Fresh batch'));
      expect(fresh.why, contains('Saturday'));
      expect(fresh.why, contains('Thursday'));
      // R2-U6: one short line, in both languages.
      expect(fresh.why!.length, lessThanOrEqualTo(60), reason: fresh.why);
      expect(fresh.whyAr!.length, lessThanOrEqualTo(60), reason: fresh.whyAr);
      expect(fresh.why, isNot(contains('so it does not reach')));
      expect(l.forSession('saturday').single.why, isNull);
    });
  });

  group('bug 4: an acid marinade is never a mid-week batch for that evening', () {
    final shish = mc('shish', role: 'marinade', keeps: 3, yieldQty: 190);

    test('Tuesday dinner: no mid-week task, an at-thaw note instead, ingredients still counted', () {
      final l = plan([need('shish', 4, 190)], [shish]);
      expect(l.forSession('midweek'), isEmpty);
      expect(miseSessionTasks(l, 'midweek'), isEmpty);
      final t = l.atThawFor('midweek').single;
      expect(t.atThaw, isTrue);
      expect(t.componentId, 'shish');
      expect(t.qty, closeTo(190 * 1.15, 1e-6)); // still in l.batches for the shopping list
      expect(l.batches, contains(t));
      final snap = MiseSnapshot.decode(MiseSnapshot(l.forSession('midweek'), const [], atThaw: l.atThawFor('midweek')).encode());
      expect(snap.atThaw.single.atThaw, isTrue);
    });

    test('a dinner Friday still reaches is made once on Friday and never again', () {
      final l = plan([need('shish', 2, 190), need('shish', 4, 190)], [shish]);
      expect(l.forSession('friday').single.atThaw, isFalse);
      expect(l.forSession('midweek'), isEmpty);
      expect(l.batches.where((b) => !b.atThaw).length, 1);
    });

    test('a freezable marinade is still made once on Friday and frozen', () {
      final l = plan([need('bul', 4, 269)], [mc('bul', role: 'marinade', keeps: 3, freezable: true, freezerDays: 60)]);
      expect(l.batches.single.frozen, isTrue);
      expect(l.batches.single.session, 'friday');
      expect(l.batches.single.atThaw, isFalse);
    });
  });
}
