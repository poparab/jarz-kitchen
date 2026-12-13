// Data access for Track + Today: providers (drift watch streams) and one-tap writes.
// Every write sets updatedAt and uses deterministic ids so a repeated tap updates the same row.
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../cook/dish_status.dart';

String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

// ------------------------------------------------------------------ settings

Stream<String?> watchSetting(AppDatabase db, String key) {
  final q = db.select(db.settings)..where((t) => t.key.equals(key));
  return q.watchSingleOrNull().map((s) => s?.value);
}

Future<String?> readSetting(AppDatabase db, String key) async {
  final row = await (db.select(db.settings)..where((t) => t.key.equals(key))).getSingleOrNull();
  return row?.value;
}

Future<void> writeSetting(AppDatabase db, String key, String value) =>
    db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

final settingProvider = StreamProvider.family<String?, String>((ref, key) => watchSetting(ref.watch(dbProvider), key));

/// Whose phone this is: 'him' | 'her' | null (not chosen yet).
final devicePersonProvider = Provider<AsyncValue<String?>>((ref) {
  return ref.watch(settingProvider('device.person')).whenData((v) => (v == him || v == her) ? v : null);
});

/// Daily water target in litres: him 3 L+, her 2.5 L by default; each can be edited (stored per person,
/// on this phone). A stored value outside 0.5 to 8 L is ignored.
double defaultWaterTargetL(String person) => person == her ? 2.5 : 3.0;

String waterTargetKey(String person) => 'water.target.$person';

/// The lowest daily water target the keypad accepts (R6-P3): half a litre is not a target.
const minWaterTargetL = 1.5;

double parseWaterTargetL(String? raw, String person) {
  final v = double.tryParse((raw ?? '').trim());
  return v != null && v >= minWaterTargetL && v <= 8 ? v : defaultWaterTargetL(person);
}

final waterTargetProvider = Provider.family<double, String>((ref, person) =>
    parseWaterTargetL(ref.watch(settingProvider(waterTargetKey(person))).value, person));

Future<void> setDevicePerson(AppDatabase db, String person) => writeSetting(db, 'device.person', person);

// ------------------------------------------------------------------ people

final peopleProvider = StreamProvider<List<Person>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.people)..where((t) => t.deleted.equals(false))).watch();
});

Person? personById(List<Person> all, String id) {
  for (final p in all) {
    if (p.id == id) return p;
  }
  return null;
}

// ------------------------------------------------------------------ weigh-ins / metrics

final weighInsProvider = StreamProvider.family<List<WeighIn>, String>((ref, person) {
  final db = ref.watch(dbProvider);
  return (db.select(db.weighIns)
        ..where((t) => t.person.equals(person) & t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.day)]))
      .watch();
});

final metricsProvider = StreamProvider.family<List<DailyMetric>, String>((ref, person) {
  final db = ref.watch(dbProvider);
  return (db.select(db.dailyMetrics)
        ..where((t) => t.person.equals(person) & t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.day)]))
      .watch();
});

/// Saves (or replaces) the weigh-in of [day]. A manual entry always wins over Health Connect.
Future<void> saveWeighIn(AppDatabase db, String person, double kg, {double? waistCm, DateTime? day}) async {
  final d = dateOnly(day ?? DateTime.now());
  final id = 'wi-$person-${dayKey(d)}';
  final existing = await (db.select(db.weighIns)..where((t) => t.id.equals(id))).getSingleOrNull();
  await db.into(db.weighIns).insertOnConflictUpdate(WeighInsCompanion(
        id: Value(id),
        person: Value(person),
        day: Value(d),
        kg: Value(kg),
        waistCm: Value(waistCm ?? existing?.waistCm),
        source: const Value('manual'),
        deleted: const Value(false),
        updatedAt: Value(DateTime.now()),
      ));
}

Future<void> deleteWeighIn(AppDatabase db, String id) =>
    (db.update(db.weighIns)..where((t) => t.id.equals(id))).write(
      WeighInsCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())),
    );

/// Merges the given fields into the day's metrics row (null = leave as is).
Future<void> saveMetric(
  AppDatabase db,
  String person,
  DateTime day, {
  int? steps,
  double? sleepHours,
  int? systolic,
  int? diastolic,
  double? fastingGlucose,
  double? waterL,
  double? addWaterL,
  String source = 'manual',
}) async {
  final d = dateOnly(day);
  final id = 'dm-$person-${dayKey(d)}';
  // Read and write in one transaction so two quick taps (or a health sync landing between them) cannot
  // overwrite each other: [addWaterL] is added to what the row holds at that moment.
  await db.transaction(() async {
  final old = await (db.select(db.dailyMetrics)..where((t) => t.id.equals(id))).getSingleOrNull();
  final water = addWaterL != null ? double.parse(((old?.waterL ?? 0) + addWaterL).toStringAsFixed(2)) : (waterL ?? old?.waterL);
  await db.into(db.dailyMetrics).insertOnConflictUpdate(DailyMetricsCompanion(
        id: Value(id),
        person: Value(person),
        day: Value(d),
        steps: Value(steps ?? old?.steps),
        sleepHours: Value(sleepHours ?? old?.sleepHours),
        systolic: Value(systolic ?? old?.systolic),
        diastolic: Value(diastolic ?? old?.diastolic),
        fastingGlucose: Value(fastingGlucose ?? old?.fastingGlucose),
        waterL: Value(water),
        source: Value(old == null || old.source == source ? source : 'manual'),
        deleted: const Value(false),
        updatedAt: Value(DateTime.now()),
      ));
  });
}

// ------------------------------------------------------------------ ratings

final ratingsProvider = StreamProvider<List<Rating>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.ratings)
        ..where((t) => t.deleted.equals(false))
        ..orderBy([(t) => OrderingTerm.desc(t.day)]))
      .watch();
});

final dishesByIdProvider = StreamProvider<Map<String, Dish>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.dishes)..where((t) => t.deleted.equals(false)))
      .watch()
      .map((l) => {for (final d in l) d.id: d});
});

/// Deterministic id: one rating row per dish + person + day, wherever it is rated (Today, Cook mode).
String ratingId(String dishId, String person, DateTime day) => 'rt-$dishId-$person-${dayKey(dateOnly(day))}';

/// One-time cleanup of duplicates made before [ratingId] was shared: per dish + person + day keeps the
/// newest non-deleted rating and soft-deletes the rest (deleted + updatedAt, so it syncs).
/// Returns how many rows were removed.
Future<int> dedupeRatings(AppDatabase db) async {
  final rows = await (db.select(db.ratings)..where((t) => t.deleted.equals(false))).get();
  final groups = <String, List<Rating>>{};
  for (final r in rows) {
    groups.putIfAbsent('${r.dishId}|${r.person}|${dayKey(dateOnly(r.day))}', () => []).add(r);
  }
  var removed = 0;
  final stamp = DateTime.now();
  for (final g in groups.values) {
    if (g.length < 2) continue;
    g.sort((a, b) {
      final c = b.updatedAt.compareTo(a.updatedAt);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    for (final r in g.skip(1)) {
      await (db.update(db.ratings)..where((t) => t.id.equals(r.id)))
          .write(RatingsCompanion(deleted: const Value(true), updatedAt: Value(stamp)));
      removed++;
    }
  }
  return removed;
}

const ratingsDedupeFlag = 'ratings.dedupe.v1';

/// Runs [dedupeRatings] once per install (flag in Settings).
Future<void> dedupeRatingsOnce(AppDatabase db) async {
  if (await getSetting(db, ratingsDedupeFlag) != null) return;
  await dedupeRatings(db);
  await setSetting(db, ratingsDedupeFlag, 'true');
}

/// One rating per dish + person + day; tapping again changes the verdict.
Future<void> saveRating(AppDatabase db, String dishId, String person, String verdict, {DateTime? day, String? note}) async {
  final d = dateOnly(day ?? DateTime.now());
  await db.into(db.ratings).insertOnConflictUpdate(RatingsCompanion(
        id: Value(ratingId(dishId, person, d)),
        dishId: Value(dishId),
        person: Value(person),
        day: Value(d),
        verdict: Value(verdict),
        // null keeps the note already on the row (a Today verdict tap must not erase a tweak note).
        note: note == null ? const Value.absent() : Value(note),
        deleted: const Value(false),
        updatedAt: Value(DateTime.now()),
      ));
  await syncDishStatus(db, dishId);
}

// ------------------------------------------------------------------ plan

/// Dinner entries of [from] .. [to] inclusive (by day).
final dinnersProvider = StreamProvider.family<List<PlanEntry>, ({DateTime from, DateTime to})>((ref, r) {
  final db = ref.watch(dbProvider);
  return (db.select(db.planEntries)
        ..where((t) =>
            t.deleted.equals(false) &
            t.slot.equals('dinner') &
            t.day.isBiggerOrEqualValue(dateOnly(r.from)) &
            t.day.isSmallerOrEqualValue(dateOnly(r.to)))
        ..orderBy([(t) => OrderingTerm.asc(t.day)]))
      .watch();
});
