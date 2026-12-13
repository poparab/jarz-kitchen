// Reminder plans for prep sessions (pure) + the call into NotificationsService.
import '../../core/providers.dart' show addDays;
import '../../core/notifications/notifications.dart';
import '../../core/widgets/tap_guard.dart';
import 'session_builder.dart';

const marinadeFirstId = 1300;
const marinadeLastId = 1399;
const prepStartFirstId = 1400;
const prepStartLastId = 1499;
const soakFirstId = 1900;
const soakLastId = 1929;

class PlannedReminder {
  final int id;
  final DateTime at;
  final String title, body;
  const PlannedReminder(this.id, this.at, this.title, this.body);
}

/// 30 min before the session starts (one id per weekday: 1400 + weekday).
PlannedReminder? planSessionStartReminder(DateTime startAt, String kind, DateTime now) {
  final at = startAt.subtract(const Duration(minutes: 30));
  if (!at.isAfter(now)) return null;
  return PlannedReminder(
    prepStartFirstId + startAt.weekday,
    at,
    switch (kind) {
      'friday' => 'Friday prep starts in 30 min',
      'midweek' => 'Mid-week sauce session starts in 30 min',
      _ => 'Saturday prep starts in 30 min',
    },
    kind == 'midweek'
        ? 'Sauces, pickles and dressings for the rest of the week. Open the timeline.'
        : 'Shop walk first, then portion, marinate and pack. Open the timeline.',
  );
}

/// Evening-before (20:00) heads-up for every dish with day_before tasks.
List<PlannedReminder> planMarinadeReminders(List<PlannedDish> planned, DateTime now, {int hour = 20}) {
  final out = <PlannedReminder>[];
  final seen = <String>{};
  var i = 0;
  for (final d in planned) {
    final tasks = d.tasks.where((t) => t.when == 'day_before').toList();
    if (tasks.isEmpty || !seen.add('${d.dishId}:${dayStamp(d.day)}')) continue;
    final eve = addDays(DateTime(d.day.year, d.day.month, d.day.day), -1);
    final at = DateTime(eve.year, eve.month, eve.day, hour);
    if (!at.isAfter(now)) continue;
    if (marinadeFirstId + i > marinadeLastId) break;
    out.add(PlannedReminder(
      marinadeFirstId + i++,
      at,
      'Tomorrow: ${d.name}',
      tasks.map((t) => t.title).join(', '),
    ));
  }
  return out;
}

/// 21:00 reminder on the night before a session that starts with a soak ("Thursday night: soak 400 g dried fava
/// beans"), one per night, from tonight on. [soaksByNight] maps a night (date) to its soak lines (R3-U6).
List<PlannedReminder> planSoakReminders(Map<DateTime, List<String>> soaksByNight, DateTime now, {int hour = 21}) {
  final nights = soaksByNight.keys.toList()..sort();
  final out = <PlannedReminder>[];
  for (final n in nights) {
    final lines = soaksByNight[n]!;
    final at = DateTime(n.year, n.month, n.day, hour);
    if (lines.isEmpty || !at.isAfter(now) || soakFirstId + out.length > soakLastId) continue;
    out.add(PlannedReminder(soakFirstId + out.length, at, 'Tonight: soak for tomorrow\'s prep', lines.join('; ')));
  }
  return out;
}

/// Replaces the marinade heads-ups and the session start reminder.
Future<void> schedulePrepReminders({
  required DateTime startAt,
  required String kind,
  required List<PlannedDish> planned,
  DateTime? now,
}) async {
  final n = NotificationsService.instance;
  final t = now ?? DateTime.now();
  await n.cancelRange(marinadeFirstId, marinadeLastId);
  final start = planSessionStartReminder(startAt, kind, t);
  if (start != null) await n.scheduleAt(start.id, start.at, start.title, start.body, payload: 'prep');
  for (final r in planMarinadeReminders(planned, t)) {
    await n.scheduleAt(r.id, r.at, r.title, r.body, payload: 'prep');
  }
}

final _reminderGuards = <String, CoalescingGuard>{};

/// Reminder (re)scheduling runs one pass at a time per [name] ('prep', 'thaw'): an app resume and a sync
/// firing together would otherwise cancel and schedule the same ids twice over each other. A call made
/// while a pass runs schedules one re-run after it (coalesced), so a change made mid-pass is not lost.
Future<void> guardedReminderRun(Future<void> Function() job, {String name = 'prep'}) =>
    (_reminderGuards[name] ??= CoalescingGuard()).run(job);
