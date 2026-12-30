// Typed helpers over the local key/value Settings table. The table itself is local; keys that
// [isSharedSettingKey] accepts are also mirrored into the synced `coach_notes` table (kind
// 'setting') so both phones and the web app see the same household settings.
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../providers.dart';

Future<String?> getSetting(AppDatabase db, String key) async {
  final row = await (db.select(db.settings)..where((t) => t.key.equals(key))).getSingleOrNull();
  return row?.value;
}

/// Which settings are household-wide (synced) and which stay on this device.
///
/// SHARED (change what the planner, shopping list or prep session produce for the household):
///   `plan.house.*` house sauces per week · `plan.confirmed.*` week-confirmed stamp · `plan.starter.*` which starter week a week used · `planner.calorieMode` · `plan.spareFrom.*` the day a spare bag belonged to · `shop.gen.*` what the shop list generator last wrote per row (hand edits, R7-B3) · `prep.mise.*` prep session component snapshot ·
///   `prep.midweekDay` · `kitchen.appliances` · `breakfast.*` (novelty budget) · `her.eggs` ·
///   `train.schedule` (swim days drive carb days) · `sprint.*` (the 90-day sprint list `sprint.list`) ·
///   `cook.pullTicks.*` (the set-out ticks on Today / Cook: Reem sets out the protein, he sees it).
/// LOCAL (never shared): `device.*` (who owns this phone) · `reminders` and `notifications.*` ·
///   `sync.*` marks · `supabase.*` · `security.*` (app lock) · `app.*` (language, theme) ·
///   AI keys · health sync · `seed.hash.*` · `train.equipment` / `train.swaps` / `train.safetyAck`
///   (per person) and anything else not listed above.
bool isSharedSettingKey(String key) =>
    key.startsWith('plan.house.') ||
    key.startsWith('plan.confirmed.') ||
    key.startsWith('plan.starter.') ||
    key == 'planner.calorieMode' ||
    key.startsWith('plan.spareFrom.') ||
    key.startsWith('shop.gen.') ||
    key.startsWith('prep.mise.') ||
    key == 'prep.midweekDay' ||
    key == 'kitchen.appliances' ||
    key.startsWith('breakfast.') ||
    key == 'her.eggs' ||
    key == 'train.schedule' ||
    key.startsWith('sprint.') ||
    key.startsWith('cook.pullTicks.') ||
    key.startsWith('commissary.');

/// `coach_notes.kind` of the rows that carry shared settings. Readers of coach notes must ignore it.
const sharedSettingKind = 'setting';
const _sharedSettingEpoch = 946684800000; // 2000-01-01 UTC, a fixed weekStart for these rows
const sharedSettingsBackfillKey = 'sync.sharedSettingsBackfilled';

String sharedSettingRowId(String key) => 'setting:$key';

Future<void> _mirror(AppDatabase db, String key, String value, {required bool deleted}) =>
    db.into(db.coachNotes).insertOnConflictUpdate(CoachNotesCompanion.insert(
          id: sharedSettingRowId(key),
          weekStart: DateTime.fromMillisecondsSinceEpoch(_sharedSettingEpoch, isUtc: true).toLocal(),
          kind: sharedSettingKind,
          title: key,
          body: value,
          accepted: const Value(false),
          payloadJson: const Value(null),
          updatedAt: Value(DateTime.now()),
          deleted: Value(deleted),
        ));

Future<void> setSetting(AppDatabase db, String key, String value) async {
  Future<void> write() => db.into(db.settings).insertOnConflictUpdate(SettingsCompanion(key: Value(key), value: Value(value)));
  if (!isSharedSettingKey(key)) return write();
  await db.transaction(() async {
    await write();
    await _mirror(db, key, value, deleted: false);
  });
}

Future<void> removeSetting(AppDatabase db, String key) async {
  Future<void> remove() => (db.delete(db.settings)..where((t) => t.key.equals(key))).go();
  if (!isSharedSettingKey(key)) return remove();
  await db.transaction(() async {
    await remove();
    await _mirror(db, key, '', deleted: true);
  });
}

/// Applies every shared-setting row to the local settings table with raw writes (no re-mirroring).
/// The row is the source of truth (last write wins at sync time). Returns how many keys changed.
Future<int> applySharedSettings(AppDatabase db) async {
  final rows = await (db.select(db.coachNotes)..where((t) => t.kind.equals(sharedSettingKind))).get();
  var changed = 0;
  await db.transaction(() async {
    for (final r in rows) {
      final key = r.title;
      if (!isSharedSettingKey(key)) continue;
      final local = await (db.select(db.settings)..where((t) => t.key.equals(key))).getSingleOrNull();
      if (r.deleted) {
        if (local == null) continue;
        await (db.delete(db.settings)..where((t) => t.key.equals(key))).go();
        changed++;
      } else if (local?.value != r.body) {
        await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion(key: Value(key), value: Value(r.body)));
        changed++;
      }
    }
  });
  return changed;
}

/// One-time: creates the mirror row for every shared key that already has a local value.
Future<void> backfillSharedSettings(AppDatabase db) async {
  if (await getSetting(db, sharedSettingsBackfillKey) != null) return;
  final mirrored = {
    for (final r in await (db.select(db.coachNotes)..where((t) => t.kind.equals(sharedSettingKind))).get()) r.title,
  };
  await db.transaction(() async {
    for (final s in await db.select(db.settings).get()) {
      if (isSharedSettingKey(s.key) && !mirrored.contains(s.key)) await _mirror(db, s.key, s.value, deleted: false);
    }
    await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion(key: const Value(sharedSettingsBackfillKey), value: const Value('true')));
  });
}

/// Decoded JSON value (Map, List, num, ...) or null when missing/invalid.
Future<Object?> getJson(AppDatabase db, String key) async {
  final s = await getSetting(db, key);
  if (s == null || s.isEmpty) return null;
  try {
    return jsonDecode(s);
  } catch (_) {
    return null;
  }
}

Future<void> setJson(AppDatabase db, String key, Object? value) => setSetting(db, key, jsonEncode(value));

/// Live value of one setting.
final settingProvider = StreamProvider.family<String?, String>((ref, key) {
  final db = ref.watch(dbProvider);
  return (db.select(db.settings)..where((t) => t.key.equals(key)))
      .watchSingleOrNull()
      .map((r) => r?.value);
});
