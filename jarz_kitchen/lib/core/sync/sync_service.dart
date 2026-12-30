// Offline-first sync: pull remote changes (last-write-wins on updated_at), then push local changes.
// Pull comes first so a stale local row can never overwrite a newer remote one.
import 'package:drift/drift.dart' show Variable;

import '../data/settings_repo.dart' show applySharedSettings;
import '../db/database.dart';
import 'remote_store.dart';
import 'row_mapping.dart';
import 'settings_repo.dart';

class SyncReport {
  int pushed = 0;
  int pulled = 0;
  final Map<String, String> errors = {};
  bool get ok => errors.isEmpty;
  @override
  String toString() => 'pushed $pushed, pulled $pulled${ok ? '' : ', ${errors.length} table error(s)'}';
}

/// Rows are pulled again from this far before the pull mark: another phone that edited offline uploads
/// rows stamped older than what this phone already has. Re-reading identical rows writes nothing.
const pullOverlap = Duration(days: 7);
const overlapEvery = Duration(hours: 1);

/// Server columns that are NOT NULL although the local column is nullable.
const _notNullDefaults = <String, Map<String, String>>{
  'components': {'finish_json': '[]', 'prep_json': '{}'},
  'dishes': {'service_json': '{}'},
};

/// True when a synced table holds a row newer than what was last pushed to the server.
Future<bool> hasLocalPending(AppDatabase db, {DateTime? now}) async {
  final settings = SettingsRepo(db);
  final until = now ?? DateTime.now();
  for (final t in AppDatabase.syncedTables) {
    final mark = DateTime.tryParse(await settings.get(SyncService.pushKey(t)) ?? '');
    final rows = await db.customSelect(
      'SELECT 1 FROM $t WHERE updated_at > ?1 AND updated_at <= ?2 LIMIT 1',
      variables: [Variable<DateTime>(mark?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0)), Variable<DateTime>(until)],
    ).get();
    if (rows.isNotEmpty) return true;
  }
  return false;
}

class SyncService {
  SyncService({required this.db, required this.remote, required this.householdId, this.pageSize = 500, this.pushChunk = 200});
  final AppDatabase db;
  final RemoteStore remote;
  final String householdId;
  final int pageSize;
  final int pushChunk;

  static String pushKey(String t) => 'sync.push.$t';
  static String pullKey(String t) => 'sync.pull.$t';
  static const lastSyncKey = 'sync.lastAt';

  static const _overlapAtKey = 'sync.overlapAt';

  Future<SyncReport> syncAll() async {
    final settings = SettingsRepo(db);
    final report = SyncReport();
    // The wide re-read is for rows another phone uploaded late; once an hour is enough, not after every local change.
    final start = DateTime.now();
    final wideAt = DateTime.tryParse(await settings.get(_overlapAtKey) ?? '');
    final wide = wideAt == null || wideAt.isAfter(start) || start.difference(wideAt) >= overlapEvery;
    for (final t in AppDatabase.syncedTables) {
      try {
        final pulledIds = await _pull(settings, t, report, wide: wide);
        await _push(settings, t, report, pulledIds);
      } catch (e) {
        report.errors[t] = e.toString();
      }
    }
    try {
      // Household settings arrive as coach_notes rows (kind 'setting'): fold them into the local table.
      await applySharedSettings(db);
    } catch (e) {
      report.errors['settings'] = e.toString();
    }
    if (report.ok) await settings.set(lastSyncKey, DateTime.now().toIso8601String());
    if (report.ok && wide) await settings.set(_overlapAtKey, start.toIso8601String());
    return report;
  }

  Future<Map<String, DateTime>> _pull(SettingsRepo settings, String table, SyncReport report, {required bool wide}) async {
    final mark = DateTime.tryParse(await settings.get(pullKey(table)) ?? '');
    final seen = <String, DateTime>{};
    DateTime? maxAt = mark;
    var offset = 0;
    while (true) {
      final page = await remote.fetch(table, since: wide ? mark?.subtract(pullOverlap) : mark, offset: offset, limit: pageSize);
      if (page.isEmpty) break;
      report.pulled += await applyRemoteRows(db, table, page);
      for (final r in page) {
        final at = parseRemoteDate(r['updated_at']);
        if (at == null) continue;
        seen[r['id'].toString()] = truncSec(at);
        if (maxAt == null || at.isAfter(maxAt)) maxAt = at;
      }
      if (page.length < pageSize) break;
      offset += pageSize;
    }
    if (maxAt != null) await settings.set(pullKey(table), maxAt.toUtc().toIso8601String());
    return seen;
  }

  Future<void> _push(SettingsRepo settings, String table, SyncReport report, Map<String, DateTime> pulled) async {
    final mark = DateTime.tryParse(await settings.get(pushKey(table)) ?? '');
    final rows = await allRowsAsRemote(db, table, householdId: householdId, since: mark);
    // Skip rows that we just received from the remote (identical version).
    final toSend = rows.where((r) {
      final p = pulled[r['id'].toString()];
      final at = parseRemoteDate(r['updated_at']);
      return p == null || at == null || truncSec(at) != p;
    }).toList();
    DateTime? maxAt = mark;
    for (final r in rows) {
      final at = parseRemoteDate(r['updated_at']);
      if (at != null && (maxAt == null || at.isAfter(maxAt))) maxAt = at;
    }
    for (final e in (_notNullDefaults[table] ?? const <String, String>{}).entries) {
      for (final r in toSend) {
        r[e.key] ??= e.value;
      }
    }
    for (var i = 0; i < toSend.length; i += pushChunk) {
      await remote.upsert(table, toSend.sublist(i, i + pushChunk > toSend.length ? toSend.length : i + pushChunk));
    }
    report.pushed += toSend.length;
    // A row stamped in the future (the other phone's clock) must not hide later local edits.
    final now = DateTime.now();
    if (maxAt != null && maxAt.isAfter(now)) maxAt = now;
    if (maxAt != null) await settings.set(pushKey(table), maxAt.toUtc().toIso8601String());
  }
}
