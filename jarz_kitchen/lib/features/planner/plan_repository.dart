// Plan repository + providers: week entries, slot edits, drafts, coach drafts.
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../freezer/freezer_repository.dart' show syncBagsWithPlan;
import '../prep/prep_list.dart' show reheatNote;
import '../prep/dish_status_service.dart';
import 'rules/auto_plan.dart';

/// Friday that starts the week being viewed (next week on Thursday, like Shop).
class PlanWeekNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => planningWeekStart(ref.watch(todayProvider));
  void set(DateTime friday) => state = dateOnly(friday);
  void shift(int weeks) => state = addDays(state, 7 * weeks);
}

final planWeekProvider = NotifierProvider<PlanWeekNotifier, DateTime>(PlanWeekNotifier.new);

/// Entries (Fri..Thu) of the week starting at [friday].
final weekEntriesProvider = StreamProvider.family<List<PlanEntry>, DateTime>((ref, friday) {
  final db = ref.watch(dbProvider);
  final end = addDays(friday, 7);
  return (db.select(db.planEntries)
        ..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(friday) & t.day.isSmallerThanValue(end))
        ..orderBy([(t) => OrderingTerm.asc(t.day)]))
      .watch();
});

final swimDaysProvider = FutureProvider<List<int>>((ref) async {
  final db = ref.watch(dbProvider);
  // re-read when settings change
  ref.watch(_settingsTickProvider);
  return readSwimDays(db);
});

final _settingsTickProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  return db.select(db.settings).watch().map((r) => r.length);
});

class PlanRepository {
  final AppDatabase db;
  PlanRepository(this.db);

  Future<List<PlanEntry>> _slot(DateTime day, String slot) => (db.select(db.planEntries)
        ..where((t) => t.deleted.equals(false) & t.day.equals(dateOnly(day)) & t.slot.equals(slot)))
      .get();

  Future<void> _softDelete(Iterable<String> ids) async {
    if (ids.isEmpty) return;
    await (db.update(db.planEntries)..where((t) => t.id.isIn(ids)))
        .write(PlanEntriesCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())));
  }

  /// Put [dishId] into a slot (replaces what is there). Null clears the slot.
  Future<void> setSlot(DateTime day, String slot, String? dishId, {bool? carbDay}) async {
    final existing = await _slot(day, slot);
    final keepCarb = carbDay ?? (existing.isNotEmpty && existing.first.carbDay);
    await _softDelete(existing.map((e) => e.id));
    if (dishId != null) {
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
            id: newId(),
            day: dateOnly(day),
            slot: slot,
            dishId: Value(dishId),
            carbDay: Value(slot == 'dinner' && keepCarb),
            updatedAt: Value(DateTime.now()),
          ));
    }
    // The bag packed for the dinner that was here follows the plan (R2-M3).
    if (slot == 'dinner') await syncBagsWithPlan(db);
  }

  /// "Cook once, eat twice": adds the same dish as the next day's office lunch box (slot `lunch`,
  /// note `reheat`). Shopping and the prep list then scale that dish by 4/3. Returns false when
  /// the lunch slot of that day already holds something else.
  Future<bool> cookOnceEatTwice(PlanEntry dinner) async {
    if (dinner.dishId == null || dinner.slot != 'dinner') return false;
    final next = addDays(dateOnly(dinner.day), 1);
    final existing = await _slot(next, 'lunch');
    if (existing.any((e) => e.note != reheatNote)) return false;
    if (existing.isNotEmpty) return true;
    await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
          id: newId(),
          day: next,
          slot: 'lunch',
          dishId: Value(dinner.dishId),
          note: const Value(reheatNote),
          updatedAt: Value(DateTime.now()),
        ));
    return true;
  }

  /// Removes the reheat lunch that follows [dinner].
  Future<void> removeReheat(PlanEntry dinner) async {
    final next = addDays(dateOnly(dinner.day), 1);
    final existing = await _slot(next, 'lunch');
    await _softDelete(existing.where((e) => e.note == reheatNote && e.dishId == dinner.dishId).map((e) => e.id));
  }

  /// One place changes a dish's status (planned | cooked | skipped | eaten_out): the service uses up
  /// or gives back the prep batches and the bag exactly once. This used to be a second copy of that.
  Future<void> setStatus(String entryId, String status) => DishStatusService(db).setStatus(entryId, status);

  Future<void> setCarbDay(String entryId, bool v) async {
    await (db.update(db.planEntries)..where((t) => t.id.equals(entryId)))
        .write(PlanEntriesCompanion(carbDay: Value(v), updatedAt: Value(DateTime.now())));
  }

  /// Swap the whole slot content between two days (same slot). R7-B9: nothing moves, and false is returned, when either
  /// day's slot is already cooked (a cooked dinner and its rating stay on their date).
  Future<bool> swapDays(DateTime a, DateTime b, String slot) async {
    final ea = await _slot(a, slot);
    final eb = await _slot(b, slot);
    if ([...ea, ...eb].any((e) => e.status == 'cooked')) return false;
    final now = Value(DateTime.now());
    for (final e in ea) {
      await (db.update(db.planEntries)..where((t) => t.id.equals(e.id)))
          .write(PlanEntriesCompanion(day: Value(dateOnly(b)), updatedAt: now));
    }
    for (final e in eb) {
      await (db.update(db.planEntries)..where((t) => t.id.equals(e.id)))
          .write(PlanEntriesCompanion(day: Value(dateOnly(a)), updatedAt: now));
    }
    if (slot == 'dinner') await syncBagsWithPlan(db);
    return true;
  }

  /// Clear every non-locked entry of the week.
  Future<void> clearWeek(DateTime friday, {Set<String> lockedIds = const {}}) async {
    final end = addDays(friday, 7);
    final rows = await (db.select(db.planEntries)
          ..where((t) => t.deleted.equals(false) & t.day.isBiggerOrEqualValue(friday) & t.day.isSmallerThanValue(end)))
        .get();
    await _softDelete(rows.where((r) => !lockedIds.contains(r.id)).map((r) => r.id));
  }

  /// Insert drafted entries; open slots (same day + slot) are replaced, locked entries stay.
  Future<void> applyDraft(List<PlanEntriesCompanion> draft, {Set<String> lockedIds = const {}}) async {
    await db.transaction(() async {
      for (final c in draft) {
        final day = c.day.value;
        final slot = c.slot.value;
        final existing = await _slot(day, slot);
        await _softDelete(existing.where((e) => !lockedIds.contains(e.id)).map((e) => e.id));
        if (existing.any((e) => lockedIds.contains(e.id))) continue;
        await db.into(db.planEntries).insert(c.copyWith(updatedAt: Value(DateTime.now())));
      }
    });
  }

  /// Apply a Coach `plan_draft` note: payload {"entries":[{"day","slot","dishId"}]}.
  /// Replaces PLANNED entries of those slots (cooked/eaten ones stay) and marks the note accepted.
  /// Returns how many slots were written.
  Future<int> applyCoachDraft(CoachNote note) async {
    if (note.kind != 'plan_draft' || note.payloadJson == null) return 0;
    final raw = jsonDecode(note.payloadJson!);
    final list = raw is Map ? raw['entries'] : null;
    if (list is! List) return 0;
    var n = 0;
    await db.transaction(() async {
      for (final m in list.whereType<Map>()) {
        final day = DateTime.tryParse('${m['day']}');
        final slot = m['slot'] as String?;
        final dishId = m['dishId'] as String?;
        if (day == null || slot == null || dishId == null) continue;
        final d = dateOnly(day);
        final existing = await _slot(d, slot);
        if (existing.any((e) => e.status != 'planned')) continue;
        final carb = existing.isNotEmpty && existing.first.carbDay;
        await _softDelete(existing.map((e) => e.id));
        await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
              id: newId(),
              day: d,
              slot: slot,
              dishId: Value(dishId),
              carbDay: Value(carb),
              updatedAt: Value(DateTime.now()),
            ));
        n++;
      }
      await (db.update(db.coachNotes)..where((t) => t.id.equals(note.id)))
          .write(CoachNotesCompanion(accepted: const Value(true), updatedAt: Value(DateTime.now())));
    });
    return n;
  }

  /// Applies coach swap suggestions to the PLANNED dinners/breakfasts of [week] (a Friday).
  /// Each swap replaces every planned entry that uses `dropDishId` with `replacementId`, through
  /// [applyCoachDraft] (so cooked/skipped/eaten-out entries stay) and is stored as an accepted
  /// `plan_draft` note with the stable id [coachSwapNoteId]. Swaps without a replacement, or
  /// already applied, are skipped. Returns the number of plan slots changed.
  Future<int> applyCoachSwaps(DateTime week, List<({String dropDishId, String? replacementId})> swaps) async {
    final start = dateOnly(week);
    final end = addDays(start, 7);
    var changed = 0;
    for (final s in swaps) {
      final rep = s.replacementId;
      if (rep == null) continue;
      final id = coachSwapNoteId(start, s.dropDishId, rep);
      final done = await (db.select(db.coachNotes)..where((t) => t.id.equals(id) & t.deleted.equals(false))).getSingleOrNull();
      if (done != null && done.accepted) continue;
      final rows = await (db.select(db.planEntries)
            ..where((t) => t.deleted.equals(false) & t.status.equals('planned') & t.dishId.equals(s.dropDishId) & t.day.isBiggerOrEqualValue(start) & t.day.isSmallerThanValue(end)))
          .get();
      if (rows.isEmpty) continue;
      final entries = [for (final r in rows) {'day': _ymdOf(r.day), 'slot': r.slot, 'dishId': rep}];
      await db.into(db.coachNotes).insertOnConflictUpdate(CoachNotesCompanion.insert(
            id: id,
            weekStart: start,
            kind: 'plan_draft',
            title: 'Coach swap',
            body: '${s.dropDishId} -> $rep',
            payloadJson: Value(jsonEncode({'source': 'coach_swap', 'entries': entries})),
            updatedAt: Value(DateTime.now()),
          ));
      final note = await (db.select(db.coachNotes)..where((t) => t.id.equals(id))).getSingle();
      changed += await applyCoachDraft(note);
    }
    return changed;
  }

  /// Ids of the swaps already applied to [week].
  Stream<Set<String>> watchAppliedSwaps(DateTime week) => (db.select(db.coachNotes)
        ..where((t) => t.deleted.equals(false) & t.kind.equals('plan_draft') & t.accepted.equals(true) & t.id.like('coach-swap-%') & t.weekStart.equals(dateOnly(week))))
      .watch()
      .map((rows) => {for (final r in rows) r.id});
}

String _ymdOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Stable id of the note that records "swap [drop] for [rep] in the week starting [week]".
String coachSwapNoteId(DateTime week, String drop, String rep) => 'coach-swap-${_ymdOf(dateOnly(week))}-$drop-$rep';

final planRepositoryProvider = Provider<PlanRepository>((ref) => PlanRepository(ref.watch(dbProvider)));
