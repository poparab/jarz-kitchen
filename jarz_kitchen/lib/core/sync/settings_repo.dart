// Small key/value helper over the local `Settings` table (not synced).
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../providers.dart';

class SettingsRepo {
  SettingsRepo(this.db);
  final AppDatabase db;

  Future<String?> get(String key) async {
    final row = await (db.select(db.settings)..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> set(String key, String value) =>
      db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<void> remove(String key) => (db.delete(db.settings)..where((s) => s.key.equals(key))).go();

  Stream<String?> watch(String key) =>
      (db.select(db.settings)..where((s) => s.key.equals(key))).watchSingleOrNull().map((r) => r?.value);

  Future<Map<String, dynamic>> getJson(String key) async {
    final v = await get(key);
    if (v == null || v.isEmpty) return {};
    try {
      final d = jsonDecode(v);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> setJson(String key, Map<String, dynamic> value) => set(key, jsonEncode(value));

  Future<Map<String, String>> all() async {
    final rows = await db.select(db.settings).get();
    return {for (final r in rows) r.key: r.value};
  }
}

final settingsRepoProvider = Provider<SettingsRepo>((ref) => SettingsRepo(ref.watch(dbProvider)));

/// Live value of one settings key.
final settingValueProvider = StreamProvider.family<String?, String>(
    (ref, key) => ref.watch(settingsRepoProvider).watch(key));
