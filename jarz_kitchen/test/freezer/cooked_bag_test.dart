import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/today/today_repository.dart';

FreezerBag bag(String id,
        {String dish = 'd1',
        String status = 'frozen',
        DateTime? cookDay,
        DateTime? packed,
        bool buffer = false,
        DateTime? updated}) =>
    FreezerBag(
      id: id,
      updatedAt: updated ?? DateTime(2026, 12, 1),
      deleted: false,
      dishId: dish,
      label: 'x',
      cookDay: cookDay,
      packedOn: packed ?? DateTime(2026, 12, 11),
      location: status == 'frozen' ? 'freezer' : 'fridge',
      status: status,
      emergencyBuffer: buffer,
    );

void main() {
  final day = DateTime(2026, 12, 14);

  group('bagsUsedByCooking', () {
    test('exact dish + cook day, any frozen/thawing, never used or buffer', () {
      final ids = bagsUsedByCooking([
        bag('a', cookDay: day),
        bag('b', cookDay: day, status: 'thawing'),
        bag('c', cookDay: day, status: 'used'),
        bag('d', cookDay: day, buffer: true),
        bag('e', cookDay: day, dish: 'other'),
        bag('f', cookDay: DateTime(2026, 12, 15)),
      ], 'd1', day);
      expect(ids, ['a', 'b']);
    });

    test('no exact match: oldest thawing bag within one day', () {
      final ids = bagsUsedByCooking([
        bag('late', cookDay: DateTime(2026, 12, 15), status: 'thawing', packed: DateTime(2026, 12, 11)),
        bag('early', cookDay: DateTime(2026, 12, 13), status: 'thawing', packed: DateTime(2026, 12, 8)),
        bag('frozen', cookDay: DateTime(2026, 12, 13)),
        bag('far', cookDay: DateTime(2026, 12, 20), status: 'thawing', packed: DateTime(2026, 12, 1)),
      ], 'd1', day);
      expect(ids, ['early']);
    });

    test('nothing matches', () {
      expect(bagsUsedByCooking([bag('a', cookDay: DateTime(2026, 12, 20))], 'd1', day), isEmpty);
    });
  });

  test('bagToRestoreOnUncook picks the latest used bag near the day', () {
    final id = bagToRestoreOnUncook([
      bag('old', status: 'used', cookDay: day, updated: DateTime(2026, 12, 2)),
      bag('new', status: 'used', cookDay: day, updated: DateTime(2026, 12, 14)),
      bag('far', status: 'used', cookDay: DateTime(2026, 12, 30), updated: DateTime(2026, 12, 15)),
    ], 'd1', day);
    expect(id, 'new');
  });

  group('database', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: 'b1', label: 'x', packedOn: DateTime(2026, 12, 11), dishId: const Value('d1'), cookDay: Value(day)));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'p1', day: day, slot: 'dinner', dishId: const Value('d1')));
    });
    tearDown(() => db.close());

    Future<String> status() async => (await (db.select(db.freezerBags)..where((t) => t.id.equals('b1'))).getSingle()).status;

    test('Today status menu: cooked uses the bag, back to planned restores it', () async {
      await setPlanStatus(db, 'p1', 'cooked');
      expect(await status(), 'used');
      await setPlanStatus(db, 'p1', 'planned');
      expect(await status(), 'frozen');
    });

    test('Cook mode save uses the bag', () async {
      await CookRepository(db).submitRatings('d1', {'him': const PersonVerdict('keep')}, now: day.add(const Duration(hours: 20)));
      expect(await status(), 'used');
    });
  });
}
