// Prep ticks as timestamped entries, so two devices can merge them per task instead of one row
// overwriting the other. Stored in prep_sessions.done_json:
//   new  {"<taskKey>": {"v": true, "at": "2026-12-11T17:30:00.000Z"}}   (v:false = unticked)
//   old  {"<taskKey>": true}                                              (read as at = epoch)
// Pure Dart, no database.
import 'dart:convert';

final DateTime doneEpoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

class DoneEntry {
  final bool v;
  final DateTime at;
  const DoneEntry(this.v, this.at);

  @override
  bool operator ==(Object o) => o is DoneEntry && o.v == v && o.at.millisecondsSinceEpoch == at.millisecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(v, at.millisecondsSinceEpoch);
}

Map<String, DoneEntry> parseDoneEntries(String? json) {
  final out = <String, DoneEntry>{};
  try {
    final raw = jsonDecode(json ?? '{}');
    if (raw is Map) {
      for (final e in raw.entries) {
        final val = e.value;
        if (val is Map) {
          out[e.key.toString()] = DoneEntry(val['v'] == true, DateTime.tryParse('${val['at']}')?.toUtc() ?? doneEpoch);
        } else {
          out[e.key.toString()] = DoneEntry(val == true, doneEpoch);
        }
      }
    }
  } catch (_) {}
  return out;
}

String encodeDoneEntries(Map<String, DoneEntry> m) => jsonEncode({
      for (final e in m.entries) e.key: {'v': e.value.v, 'at': e.value.at.toUtc().toIso8601String()},
    });

/// Key written when a session is rebuilt: ticks older than its `at` belong to the old timeline and
/// are dropped by every merge, so a device that still holds them can't bring them back.
const doneResetKey = '__reset';

/// done_json of a freshly (re)built session.
String freshDoneJson(DateTime now) => encodeDoneEntries({doneResetKey: DoneEntry(true, now.toUtc())});

/// Drops entries older than the latest reset marker.
Map<String, DoneEntry> _applyReset(Map<String, DoneEntry> m) {
  final reset = m[doneResetKey];
  if (reset == null) return m;
  return {for (final e in m.entries) if (e.key == doneResetKey || !e.value.at.isBefore(reset.at)) e.key: e.value};
}

/// Per task key the entry with the later `at` wins; on a tie a tick wins over an untick. Entries
/// older than the newest rebuild marker ([doneResetKey]) are dropped.
Map<String, DoneEntry> mergeDoneEntries(Map<String, DoneEntry> a, Map<String, DoneEntry> b) => _applyReset(_merge(a, b));

Map<String, DoneEntry> _merge(Map<String, DoneEntry> a, Map<String, DoneEntry> b) {
  final out = Map<String, DoneEntry>.from(a);
  for (final e in b.entries) {
    final cur = out[e.key];
    if (cur == null) {
      out[e.key] = e.value;
      continue;
    }
    final c = e.value.at.compareTo(cur.at);
    if (c > 0 || (c == 0 && e.value.v && !cur.v)) out[e.key] = e.value;
  }
  return out;
}

bool sameDoneEntries(Map<String, DoneEntry> a, Map<String, DoneEntry> b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    if (b[e.key] != e.value) return false;
  }
  return true;
}

/// Ticked task keys -> true (untick tombstones read as false).
Map<String, bool> doneFlags(String? json) =>
    {for (final e in _applyReset(parseDoneEntries(json)).entries) if (e.key != doneResetKey) e.key: e.value.v};
