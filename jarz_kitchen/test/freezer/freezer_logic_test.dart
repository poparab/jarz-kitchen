import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/prep/prep_constants.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';

FreezerBag bag({
  String id = 'b1',
  String status = 'frozen',
  String location = 'freezer',
  DateTime? cookDay,
  DateTime? useBy,
  bool buffer = false,
  String? atThaw,
}) =>
    FreezerBag(
      id: id,
      updatedAt: DateTime(2026, 12, 1),
      deleted: false,
      label: 'Chicken',
      treatment: 'Shish tawook',
      cookDay: cookDay,
      packedOn: DateTime(2026, 12, 11),
      useBy: useBy,
      location: location,
      status: status,
      atThaw: atThaw,
      emergencyBuffer: buffer,
    );

void main() {
  test('the label and the at-thaw note name the same cook day', () {
    const info = FreezerInfo(freezable: true, labelNote: 'Bulgogi beef · 750 g sliced · him 2/3, her 1/3 · cook Tue');
    final sat = DateTime(2026, 12, 12);
    final nb = buildBag(
      dishId: 'd',
      dishName: 'Bulgogi',
      proteinType: 'beef',
      splitNote: 'him 2/3',
      freezer: info,
      cookDay: sat,
      packedOn: DateTime(2026, 12, 11),
    );
    expect(nb.label, contains('cook Sat 12 Dec'));
    expect(nb.atThaw, contains('cook Sat 12 Dec'));
    expect(nb.atThaw, isNot(contains('Tue')));
    expect(atThawNote(const FreezerInfo(labelNote: 'Hawawshi · cook day · date'), cookDay: sat), 'Hawawshi · cook Sat 12 Dec · date');
    expect(atThawNote(const FreezerInfo(labelNote: 'keep flat')), 'keep flat');
  });

  final fri = DateTime(2026, 12, 11);

  group('shelf life and storage', () {
    test('fridge shelf days by protein', () {
      expect(fridgeShelfDays('chicken'), 2);
      expect(fridgeShelfDays('fish'), 1);
      expect(fridgeShelfDays('shrimp'), 1);
      expect(fridgeShelfDays('beef'), 3);
      expect(fridgeShelfDays('lamb'), 3);
      expect(fridgeShelfDays('chicken', keepsDaysFridge: 4), 4);
    });

    test('Mon-Thu dinners freeze for 3 months; Sat/Sun stay in the fridge', () {
      final mon = planStorage(proteinType: 'chicken', packedOn: fri, cookDay: DateTime(2026, 12, 14));
      expect(mon.location, 'freezer');
      expect(mon.status, 'frozen');
      expect(mon.useBy, fri.add(const Duration(days: freezerShelfDays)));
      final sat = planStorage(proteinType: 'chicken', packedOn: fri, cookDay: DateTime(2026, 12, 12));
      expect(sat.location, 'fridge');
      expect(sat.useBy, DateTime(2026, 12, 13));
      final satBeef = planStorage(proteinType: 'beef', packedOn: fri, cookDay: DateTime(2026, 12, 13));
      expect(satBeef.useBy, DateTime(2026, 12, 14));
    });

    test('Sunday fish would not last in the fridge so it is frozen', () {
      final p = planStorage(proteinType: 'fish', packedOn: fri, cookDay: DateTime(2026, 12, 13));
      expect(p.location, 'freezer');
      final satFish = planStorage(proteinType: 'fish', packedOn: fri, cookDay: DateTime(2026, 12, 12));
      expect(satFish.location, 'fridge');
      expect(satFish.useBy, DateTime(2026, 12, 12));
    });
  });

  test('expiry classes', () {
    final now = DateTime(2026, 12, 11, 10);
    expect(expiryOf(null, now), Expiry.ok);
    expect(expiryOf(DateTime(2026, 12, 10), now), Expiry.expired);
    expect(expiryOf(DateTime(2026, 12, 11), now), Expiry.today);
    expect(expiryOf(DateTime(2026, 12, 12), now, location: 'fridge'), Expiry.soon);
    expect(expiryOf(DateTime(2026, 12, 14), now, location: 'fridge'), Expiry.ok);
    expect(expiryOf(DateTime(2026, 12, 20), now), Expiry.soon);
    expect(expiryOf(DateTime(2027, 2, 20), now), Expiry.ok);
  });

  test('buildBag fills label, split, at-thaw note', () {
    final b = buildBag(
      dishId: 'dish-1',
      dishName: 'Lemon-garlic chicken',
      proteinType: 'chicken',
      splitNote: '500 g him / 250 g her',
      freezer: const FreezerInfo(freezable: true, acidAtThaw: true, labelNote: 'Add the lemon juice when it thaws'),
      cookDay: DateTime(2026, 12, 14),
      packedOn: fri,
    );
    expect(b.protein, 'Chicken');
    expect(b.label, contains('Lemon-garlic chicken'));
    expect(b.label, contains('500 g him / 250 g her'));
    expect(b.label, contains('Mon 14 Dec'));
    expect(b.atThaw, 'Add the lemon juice when it thaws');
    expect(b.location, 'freezer');
    expect(atThawNote(const FreezerInfo(acidAtThaw: true)), isNotNull);
    expect(atThawNote(const FreezerInfo()), isNull);
  });

  test('sections, buffer count and QR payload', () {
    expect(sectionOf(bag()), BagSection.freezer);
    expect(sectionOf(bag(location: 'fridge', status: 'thawing')), BagSection.fridge);
    expect(sectionOf(bag(status: 'used')), BagSection.used);
    expect(bufferCount([bag(buffer: true), bag(id: 'b2', buffer: true, status: 'used'), bag(id: 'b3')]), 1);
    expect(parseQrPayload(qrPayload('abc-123')), 'abc-123');
    expect(parseQrPayload('https://x'), isNull);
    expect(parseQrPayload(null), isNull);
  });

  group('thaw reminders', () {
    final now = DateTime(2026, 12, 11, 12);
    test('frozen bags get a 21:00 reminder the evening before their cook day, with the at-thaw note', () {
      final r = planThawReminders([
        bag(id: 'a', cookDay: DateTime(2026, 12, 12), atThaw: 'add the lemon juice when it thaws'),
        bag(id: 'b', cookDay: DateTime(2026, 12, 13)),
        bag(id: 'c', cookDay: DateTime(2026, 12, 12), location: 'fridge', status: 'thawing'),
        bag(id: 'd', cookDay: DateTime(2026, 12, 12), status: 'used'),
        bag(id: 'e', cookDay: DateTime(2026, 12, 18)),
        bag(id: 'f', cookDay: DateTime(2026, 12, 19)), // 8 days ahead: too far
        bag(id: 'g', cookDay: DateTime(2026, 12, 11)), // today: tonight is too late
      ], now);
      expect(r.map((x) => x.bagId), ['a', 'b', 'e']);
      expect(r.map((x) => x.at), [DateTime(2026, 12, 11, 21), DateTime(2026, 12, 12, 21), DateTime(2026, 12, 17, 21)]);
      expect(r.map((x) => x.id), [thawReminderFirstId, thawReminderFirstId + 1, thawReminderFirstId + 2]);
      expect(r.first.body, contains('add the lemon juice when it thaws'));
    });

    test('tonight is skipped after 21:00 but later nights stay; ids stay in range', () {
      final late = DateTime(2026, 12, 11, 22);
      expect(planThawReminders([bag(cookDay: DateTime(2026, 12, 12))], late), isEmpty);
      expect(planThawReminders([bag(cookDay: DateTime(2026, 12, 13))], late).single.at, DateTime(2026, 12, 12, 21));
      final many = [for (var i = 0; i < 150; i++) bag(id: 'b$i', cookDay: DateTime(2026, 12, 12))];
      final r = planThawReminders(many, now);
      expect(r.length, 100);
      expect(r.last.id, thawReminderLastId);
    });

    test('breakfast night-before reminders: one per night for the next 7 mornings', () {
      final r = planBreakfastReminders({
        DateTime(2026, 12, 12): ['move burritos to the fridge'],
        DateTime(2026, 12, 14): ['soak the chia', 'slice the fruit'],
        DateTime(2026, 12, 14, 8): ['extra'],
        DateTime(2026, 12, 19): ['too far'],
      }, now);
      expect(r.map((x) => x.id), [breakfastReminderFirstId, breakfastReminderFirstId + 2]);
      expect(r.first.at, DateTime(2026, 12, 11, 21));
      expect(r.last.at, DateTime(2026, 12, 13, 21));
      expect(r.last.body, 'soak the chia; slice the fruit; extra');
      expect(planBreakfastReminders({DateTime(2026, 12, 12): ['x']}, DateTime(2026, 12, 11, 22)), isEmpty);
    });
  });

  group('database', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('freezer repository: insert, move to fridge, used, buffer, scheduleThawReminders is safe', () async {
      final repo = FreezerRepository(db);
      final id = await repo.insertNew(
        buildBag(
          dishId: null,
          dishName: 'Kofta',
          proteinType: 'beef',
          splitNote: null,
          freezer: const FreezerInfo(),
          cookDay: DateTime(2026, 12, 15),
          packedOn: fri,
        ),
        emergency: true,
      );
      expect((await repo.byId(id))!.status, 'frozen');
      await repo.moveToFridge(id);
      final moved = (await repo.byId(id))!;
      expect(moved.location, 'fridge');
      expect(moved.status, 'thawing');
      expect(bufferCount(await repo.all()), 1);
      await repo.markUsed(id);
      expect(bufferCount(await repo.all()), 0);
      await scheduleThawReminders(db, now: DateTime(2026, 12, 14, 9));
    });

    test('ticking Pack & label creates one bag per dinner and unticking removes it', () async {
      await db.into(db.dishes).insert(DishesCompanion.insert(
            id: 'dish-1',
            name: 'Peri-peri chicken',
            mealType: 'dinner',
            proteinType: const Value('chicken'),
            splitNote: const Value('500 g him / 250 g her'),
            freezerJson: const Value('{"freezable":true,"acidAtThaw":true,"labelNote":"add the lemon juice when it thaws"}'),
            prepTasksJson: const Value('[{"id":"mix","title":"Mix marinade","who":"her","when":"friday","kind":"hands","minutes":10}]'),
          ));
      for (final (i, d) in [DateTime(2026, 12, 12), DateTime(2026, 12, 14)].indexed) {
        await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'pe$i', day: d, slot: 'dinner', dishId: const Value('dish-1')));
      }
      final prep = PrepRepository(db, clock: () => DateTime(2026, 12, 11, 18));
      final built = await prep.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: DateTime(2026, 12, 11, 18));
      expect(built.result.tasks.where((t) => t.key.contains(':pack-')).length, 2);
      expect(built.row.startAt, DateTime(2026, 12, 11, 17));

      final session = built.row;
      final printed = await prep.setDone(session, 'dish-1:pack-20261214', true);
      expect(printed, allOf(contains('cook Mon 14 Dec'), contains('packed')));
      await prep.setDone(session, 'dish-1:pack-20261214', true); // idempotent
      await prep.setDone(session, 'dish-1:pack-20261212', true);
      final bags = await FreezerRepository(db).all();
      expect(bags.length, 2);
      final mon = bags.firstWhere((b) => b.cookDay == DateTime(2026, 12, 14));
      expect(mon.location, 'freezer');
      expect(mon.atThaw, contains('lemon juice'));
      expect(mon.split, '500 g him / 250 g her');
      final sat = bags.firstWhere((b) => b.cookDay == DateTime(2026, 12, 12));
      expect(sat.location, 'fridge');
      expect(sat.useBy, DateTime(2026, 12, 13));

      final fresh = (await prep.sessionFor(DateTime(2026, 12, 11), 'friday'))!;
      expect(decodeDone(fresh.doneJson)['dish-1:pack-20261214'], isTrue);
      await prep.setDone(fresh, 'dish-1:pack-20261214', false);
      expect((await FreezerRepository(db).all()).length, 1);

      // rebuilding keeps one session row and resets ticks
      await prep.buildAndSave(weekStart: fri, kind: 'friday', reminders: false);
      expect((await db.select(db.prepSessions).get()).length, 1);
    });
  });
}
