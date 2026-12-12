// Whole-database JSON export / import. Rows use the same snake_case shape as sync, and
// import merges with last-write-wins, so importing an old backup never overwrites newer data.
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/data/settings_repo.dart' show isSharedSettingKey, setSetting;
import '../../core/db/database.dart';
import '../../core/sync/row_mapping.dart';
import '../../core/sync/settings_repo.dart';

const exportFormat = 'jarz_kitchen_export';

bool _skipSetting(String k) => k.startsWith('supabase.') || k.startsWith('sync.') || k.startsWith('device.');

Future<String> exportAllJson(AppDatabase db) async {
  final tables = <String, dynamic>{};
  for (final t in AppDatabase.syncedTables) {
    tables[t] = await allRowsAsRemote(db, t);
  }
  final settings = await SettingsRepo(db).all();
  settings.removeWhere((k, _) => _skipSetting(k));
  return const JsonEncoder.withIndent(' ').convert({
    'format': exportFormat,
    'version': 1,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'tables': tables,
    'settings': settings,
  });
}

class ImportResult {
  ImportResult(this.rows, this.tables, this.settings);
  final int rows;
  final int tables;
  final int settings;
}

/// Throws FormatException when the text is not one of our exports.
Future<ImportResult> importAllJson(AppDatabase db, String text) async {
  final Object? raw;
  try {
    raw = jsonDecode(text);
  } catch (_) {
    throw const FormatException('That file is not valid JSON.');
  }
  if (raw is! Map || raw['format'] != exportFormat || raw['tables'] is! Map) {
    throw const FormatException('That file is not a Jarz Kitchen export.');
  }
  var rows = 0, tableCount = 0;
  final tables = raw['tables'] as Map;
  for (final t in AppDatabase.syncedTables) {
    final list = tables[t];
    if (list is! List) continue;
    final maps = list.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).where((m) => m['id'] != null).toList();
    rows += await applyRemoteRows(db, t, maps);
    tableCount++;
  }
  var s = 0;
  final settings = raw['settings'];
  if (settings is Map) {
    final repo = SettingsRepo(db);
    for (final e in settings.entries) {
      final k = e.key.toString();
      if (_skipSetting(k) || e.value is! String) continue;
      if (isSharedSettingKey(k)) {
        await setSetting(db, k, e.value as String);
      } else {
        await repo.set(k, e.value as String);
      }
      s++;
    }
  }
  return ImportResult(rows, tableCount, s);
}

/// Person row edits used by the settings screen.
Future<void> savePersonTargets(
  AppDatabase db,
  String id, {
  int? kcalMin,
  int? kcalMax,
  int? proteinMin,
  int? proteinMax,
  int? fiberMin,
  double? goalKg,
  required List<String> exclusions,
  String? name,
}) =>
    (db.update(db.people)..where((p) => p.id.equals(id))).write(PeopleCompanion(
      name: name == null || name.trim().isEmpty ? const Value.absent() : Value(name.trim()),
      kcalMin: Value(kcalMin),
      kcalMax: Value(kcalMax),
      proteinMinG: Value(proteinMin),
      proteinMaxG: Value(proteinMax),
      fiberMinG: Value(fiberMin),
      goalKg: Value(goalKg),
      exclusionsJson: Value(jsonEncode(exclusions)),
      updatedAt: Value(DateTime.now()),
    ));
