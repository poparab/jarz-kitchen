import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/notifications/notifications.dart';
import '../../core/providers.dart';
import 'freezer_logic.dart';

class FreezerRepository {
  final AppDatabase db;
  FreezerRepository(this.db);

  Stream<List<FreezerBag>> watchAll() =>
      (db.select(db.freezerBags)
            ..where((b) => b.deleted.equals(false))
            ..orderBy([(b) => OrderingTerm.asc(b.cookDay), (b) => OrderingTerm.asc(b.packedOn)]))
          .watch();

  Future<List<FreezerBag>> all() =>
      (db.select(db.freezerBags)..where((b) => b.deleted.equals(false))).get();

  Future<FreezerBag?> byId(String id) =>
      (db.select(db.freezerBags)..where((b) => b.id.equals(id) & b.deleted.equals(false))).getSingleOrNull();

  Future<String> insertNew(NewBag n, {bool emergency = false}) async {
    final id = newId();
    await db.into(db.freezerBags).insert(FreezerBagsCompanion.insert(
          id: id,
          updatedAt: Value(DateTime.now()),
          dishId: Value(n.dishId),
          label: n.label,
          protein: Value(n.protein),
          treatment: Value(n.treatment),
          split: Value(n.split),
          cookDay: Value(n.cookDay),
          packedOn: n.packedOn,
          useBy: Value(n.useBy),
          location: Value(n.location),
          status: Value(n.status),
          atThaw: Value(n.atThaw),
          emergencyBuffer: Value(emergency),
        ));
    return id;
  }

  /// Bag already packed for this dish and cook day (so re-checking never duplicates).
  Future<FreezerBag?> findFor(String dishId, DateTime cookDay) async {
    final c = dateOnly(cookDay);
    final rows = await (db.select(db.freezerBags)..where((b) => b.dishId.equals(dishId) & b.deleted.equals(false))).get();
    for (final b in rows) {
      if (b.cookDay != null && dateOnly(b.cookDay!) == c) return b;
    }
    return null;
  }

  Future<void> _upd(String id, FreezerBagsCompanion c) =>
      (db.update(db.freezerBags)..where((b) => b.id.equals(id))).write(c.copyWith(updatedAt: Value(DateTime.now())));

  Future<void> moveToFridge(String id) =>
      _upd(id, const FreezerBagsCompanion(location: Value('fridge'), status: Value('thawing')));

  Future<void> markUsed(String id) => _upd(id, const FreezerBagsCompanion(status: Value('used')));

  Future<void> discard(String id) => _upd(id, const FreezerBagsCompanion(status: Value('discarded')));

  Future<void> restore(String id) async {
    final b = await byId(id);
    if (b == null) return;
    final fridge = b.location == 'fridge';
    await _upd(id, FreezerBagsCompanion(status: Value(fridge ? 'thawing' : 'frozen')));
  }

  Future<void> setBuffer(String id, bool on) => _upd(id, FreezerBagsCompanion(emergencyBuffer: Value(on)));

  Future<void> softDelete(String id) => _upd(id, const FreezerBagsCompanion(deleted: Value(true)));

  Future<void> edit(
    String id, {
    required String label,
    String? atThaw,
    DateTime? cookDay,
    DateTime? useBy,
    required String location,
  }) =>
      _upd(
        id,
        FreezerBagsCompanion(
          label: Value(label),
          atThaw: Value(atThaw == null || atThaw.isEmpty ? null : atThaw),
          cookDay: Value(cookDay),
          useBy: Value(useBy),
          location: Value(location),
          status: Value(location == 'freezer' ? 'frozen' : 'thawing'),
        ),
      );
}

final freezerRepoProvider = Provider<FreezerRepository>((ref) => FreezerRepository(ref.watch(dbProvider)));
final freezerBagsProvider = StreamProvider<List<FreezerBag>>((ref) => ref.watch(freezerRepoProvider).watchAll());

/// Call on app start (and after bags change): schedules a 21:00 notification for
/// every frozen bag cooked tomorrow. Ids 1200-1299; clears the range first, so it
/// is idempotent.
Future<void> scheduleThawReminders(AppDatabase db, {DateTime? now}) async {
  final n = NotificationsService.instance;
  await n.cancelRange(thawReminderFirstId, thawReminderLastId);
  final bags = await FreezerRepository(db).all();
  for (final r in planThawReminders(bags, now ?? DateTime.now())) {
    await n.scheduleAt(r.id, r.at, r.title, r.body, payload: 'freezer:${r.bagId}');
  }
}
