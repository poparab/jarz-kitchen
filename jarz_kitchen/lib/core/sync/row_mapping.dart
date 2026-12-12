// Generic drift row <-> Supabase row mapping (snake_case column names, ISO-8601 UTC dates)
// plus the last-write-wins merge used by both sync pull and JSON import.
import 'package:drift/drift.dart';

import '../db/database.dart';
import 'done_merge.dart';

TableInfo<Table, dynamic> tableByName(AppDatabase db, String name) =>
    db.allTables.firstWhere((t) => t.actualTableName == name);

dynamic _encode(Object? v) {
  if (v is DateTime) return v.toUtc().toIso8601String();
  return v;
}

/// Converts a drift row (any synced table) to a remote map. `household_id` is added when given.
Map<String, dynamic> rowToRemote(Insertable<dynamic> row, {String? householdId}) {
  final out = <String, dynamic>{};
  row.toColumns(false).forEach((k, e) {
    if (e is Variable) out[k] = _encode(e.value);
  });
  if (householdId != null) out['household_id'] = householdId;
  return out;
}

Variable _variableFor(GeneratedColumn col, Object? raw) {
  if (raw == null) return Variable<String>(null);
  switch (col.type) {
    case DriftSqlType.bool:
      return Variable<bool>(raw is bool ? raw : (raw is num ? raw != 0 : raw.toString() == 'true'));
    case DriftSqlType.int:
    case DriftSqlType.bigInt:
      return Variable<int>(raw is num ? raw.round() : int.parse(raw.toString()));
    case DriftSqlType.double:
      return Variable<double>(raw is num ? raw.toDouble() : double.parse(raw.toString()));
    case DriftSqlType.dateTime:
      return Variable<DateTime>(raw is DateTime ? raw : DateTime.parse(raw.toString()).toLocal());
    default:
      return Variable<String>(raw.toString());
  }
}

/// Column values for a remote map (extra keys such as `household_id` are ignored).
Map<String, Variable> remoteToVariables(TableInfo<Table, dynamic> table, Map<String, dynamic> remote) {
  final values = <String, Variable>{};
  for (final col in table.$columns) {
    final raw = remote[col.name];
    if (raw == null && !col.$nullable) continue; // let the column default apply
    values[col.name] = _variableFor(col, raw);
  }
  return values;
}

DateTime? parseRemoteDate(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString())?.toLocal();
}

/// Second precision, because drift stores DateTime as unix seconds.
DateTime truncSec(DateTime d) => DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch ~/ 1000 * 1000);

/// Upserts remote rows locally with last-write-wins on `updated_at`.
/// A remote row replaces the local one only when it is strictly newer (or no local row exists).
/// Returns the number of rows written.
Future<int> applyRemoteRows(AppDatabase db, String tableName, List<Map<String, dynamic>> rows) async {
  if (rows.isEmpty) return 0;
  final table = tableByName(db, tableName);
  final local = <String, DateTime>{};
  final ids = rows.map((r) => r['id'].toString()).toList();
  for (var i = 0; i < ids.length; i += 400) {
    final chunk = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
    final res = await db
        .customSelect('SELECT id, updated_at FROM $tableName WHERE id IN (${List.filled(chunk.length, '?').join(',')})',
            variables: [for (final c in chunk) Variable<String>(c)])
        .get();
    for (final r in res) {
      local[r.read<String>('id')] = r.read<DateTime>('updated_at');
    }
  }
  var written = 0;
  await db.transaction(() async {
    for (final r in rows) {
      final id = r['id'].toString();
      final remoteAt = parseRemoteDate(r['updated_at']);
      final localAt = local[id];
      final isPrep = tableName == 'prep_sessions';
      if (localAt != null && remoteAt != null && !truncSec(remoteAt).isAfter(truncSec(localAt))) {
        // The local row stays, but ticks made on the other device are folded into it.
        if (isPrep && await _mergeRemoteTicksIntoLocal(db, table, id, r, localAt, remoteAt)) written++;
        continue;
      }
      final vars = remoteToVariables(table, r);
      if (isPrep && localAt != null) await _mergeLocalTicksIntoVars(db, id, r, vars, localAt, remoteAt);
      await db.customInsert(
        'INSERT OR REPLACE INTO $tableName (${vars.keys.join(',')}) VALUES (${List.filled(vars.length, '?').join(',')})',
        variables: vars.values.toList(),
        updates: {table},
      );
      written++;
    }
  });
  return written;
}

/// All rows of a table as remote maps (used by sync push and export).
Future<List<Map<String, dynamic>>> allRowsAsRemote(AppDatabase db, String tableName,
    {String? householdId, DateTime? since}) async {
  final table = tableByName(db, tableName);
  final rows = await db.select(table).get();
  final out = <Map<String, dynamic>>[];
  for (final row in rows) {
    final m = rowToRemote(row as Insertable<dynamic>, householdId: householdId);
    if (since != null) {
      final at = parseRemoteDate(m['updated_at']);
      if (at != null && truncSec(at).isBefore(truncSec(since))) continue;
    }
    out.add(m);
  }
  return out;
}

/// Updated-at that is strictly newer than both versions, so the next push sends the merged row.
DateTime _bumped(DateTime a, DateTime? b) {
  var top = b != null && b.isAfter(a) ? b : a;
  top = truncSec(top).add(const Duration(seconds: 1));
  final now = DateTime.now();
  return now.isAfter(top) ? now : top;
}

Future<String?> _localDoneJson(AppDatabase db, String id) async {
  final res = await db.customSelect('SELECT done_json FROM prep_sessions WHERE id = ?', variables: [Variable<String>(id)]).get();
  return res.isEmpty ? null : res.first.read<String>('done_json');
}

/// Remote row is older than the local one: keep the local row, but merge the remote ticks into
/// its done_json. When that adds something, updated_at is bumped so the merge is pushed back.
Future<bool> _mergeRemoteTicksIntoLocal(AppDatabase db, TableInfo<Table, dynamic> table, String id,
    Map<String, dynamic> remote, DateTime localAt, DateTime? remoteAt) async {
  final localJson = await _localDoneJson(db, id);
  if (localJson == null) return false;
  final local = parseDoneEntries(localJson);
  final merged = mergeDoneEntries(local, parseDoneEntries(remote['done_json']?.toString()));
  if (sameDoneEntries(merged, local)) return false;
  await db.customUpdate(
    'UPDATE prep_sessions SET done_json = ?, updated_at = ? WHERE id = ?',
    variables: [Variable<String>(encodeDoneEntries(merged)), Variable<DateTime>(_bumped(localAt, remoteAt)), Variable<String>(id)],
    updates: {table},
  );
  return true;
}

/// Remote row is newer and replaces the local one: its done_json becomes the merge of both sides.
/// Only when the merge holds something the remote did not have is updated_at bumped (to be pushed).
Future<void> _mergeLocalTicksIntoVars(AppDatabase db, String id, Map<String, dynamic> remote,
    Map<String, Variable> vars, DateTime localAt, DateTime? remoteAt) async {
  final localJson = await _localDoneJson(db, id);
  if (localJson == null) return;
  final theirs = parseDoneEntries(remote['done_json']?.toString());
  final merged = mergeDoneEntries(theirs, parseDoneEntries(localJson));
  if (sameDoneEntries(merged, theirs)) return;
  vars['done_json'] = Variable<String>(encodeDoneEntries(merged));
  vars['updated_at'] = Variable<DateTime>(_bumped(remoteAt ?? localAt, localAt));
}
