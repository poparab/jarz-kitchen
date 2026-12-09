// Typed helpers over the local key/value Settings table (not synced).
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../providers.dart';

Future<String?> getSetting(AppDatabase db, String key) async {
  final row = await (db.select(db.settings)..where((t) => t.key.equals(key))).getSingleOrNull();
  return row?.value;
}

Future<void> setSetting(AppDatabase db, String key, String value) =>
    db.into(db.settings).insertOnConflictUpdate(SettingsCompanion(key: Value(key), value: Value(value)));

Future<void> removeSetting(AppDatabase db, String key) =>
    (db.delete(db.settings)..where((t) => t.key.equals(key))).go();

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
