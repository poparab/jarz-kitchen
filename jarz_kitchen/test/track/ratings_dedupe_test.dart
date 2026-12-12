import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/track/track_repository.dart';

void main() {
  late AppDatabase db;
  final day = DateTime(2026, 12, 14);
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> rate(String id, String dish, String person, DateTime d, String verdict, DateTime at) =>
      db.into(db.ratings).insert(RatingsCompanion.insert(id: id, dishId: dish, person: person, day: d, verdict: verdict, updatedAt: Value(at)));

  Future<List<Rating>> live() => (db.select(db.ratings)..where((t) => t.deleted.equals(false))).get();

  test('dedupe keeps the newest per dish+person+day and soft-deletes the rest', () async {
    await rate('r1', 'd1', 'him', day, 'keep', DateTime(2026, 12, 14, 19));
    await rate('r2', 'd1', 'him', day, 'tweak', DateTime(2026, 12, 14, 21));
    await rate('r3', 'd1', 'him', day, 'drop', DateTime(2026, 12, 14, 20));
    await rate('r4', 'd1', 'her', day, 'keep', DateTime(2026, 12, 14, 19));
    await rate('r5', 'd1', 'him', DateTime(2026, 12, 15), 'keep', DateTime(2026, 12, 15, 19));
    final removed = await dedupeRatings(db);
    expect(removed, 2);
    expect((await live()).map((r) => r.id).toSet(), {'r2', 'r4', 'r5'});
    final gone = await (db.select(db.ratings)..where((t) => t.id.equals('r1'))).getSingle();
    expect(gone.deleted, isTrue);
    expect(gone.updatedAt, isNot(DateTime(2026, 12, 14, 19))); // fresh stamp, so it syncs
    expect(await dedupeRatings(db), 0);
  });

  test('dedupeRatingsOnce runs once and sets the flag', () async {
    await rate('r1', 'd1', 'him', day, 'keep', DateTime(2026, 12, 14, 19));
    await rate('r2', 'd1', 'him', day, 'tweak', DateTime(2026, 12, 14, 21));
    await dedupeRatingsOnce(db);
    expect(await getSetting(db, ratingsDedupeFlag), isNotNull);
    expect((await live()).length, 1);
    await rate('r3', 'd1', 'him', day, 'drop', DateTime(2026, 12, 14, 22));
    await dedupeRatingsOnce(db); // flag set: no second run
    expect((await live()).length, 2);
  });

  test('Cook mode and the Today rate card share one row', () async {
    await saveRating(db, 'd1', 'him', 'keep', day: day);
    await CookRepository(db).submitRatings('d1', {'him': const PersonVerdict('tweak', 'less salt')}, now: day.add(const Duration(hours: 21)));
    final rows = await live();
    expect(rows.length, 1);
    expect(rows.single.id, ratingId('d1', 'him', day));
    expect(rows.single.verdict, 'tweak');
  });
}
