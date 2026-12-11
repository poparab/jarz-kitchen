// Offline-first sync: pull remote changes (last-write-wins on updated_at), then push local changes.
// Pull comes first so a stale local row can never overwrite a newer remote one.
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

  Future<SyncReport> syncAll() async {
    final settings = SettingsRepo(db);
    final report = SyncReport();
    for (final t in AppDatabase.syncedTables) {
      try {
        final pulledIds = await _pull(settings, t, report);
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
    return report;
  }

  Future<Map<String, DateTime>> _pull(SettingsRepo settings, String table, SyncReport report) async {
    final mark = DateTime.tryParse(await settings.get(pullKey(table)) ?? '');
    final seen = <String, DateTime>{};
    DateTime? maxAt = mark;
    var offset = 0;
    while (true) {
      final page = await remote.fetch(table, since: mark, offset: offset, limit: pageSize);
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
    for (var i = 0; i < toSend.length; i += pushChunk) {
      await remote.upsert(table, toSend.sublist(i, i + pushChunk > toSend.length ? toSend.length : i + pushChunk));
    }
    report.pushed += toSend.length;
    if (maxAt != null) await settings.set(pushKey(table), maxAt.toUtc().toIso8601String());
  }
}
