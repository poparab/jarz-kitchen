// Applies the reminder plan (Settings key `reminders`) to the OS scheduler.
// Call applyReminders(db) at app start and whenever the plan, the settings or the app resumes:
// it is idempotent (same ids are replaced) and a no-op on web.
import 'dart:async';

import 'package:drift/drift.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/notifications/notifications.dart';
import '../prep/prep_reminders.dart' show guardedReminderRun;
import 'reminders_config.dart';
import 'track_repository.dart';

const weighInReminderId = 1000;
const rateDinnerReminderBase = 1100; // 1100 + day offset 0..6
const planWeekReminderId = 1700;

Future<RemindersConfig> loadReminders(AppDatabase db) async =>
    RemindersConfig.parse(await readSetting(db, 'reminders'));

Future<void> saveReminders(AppDatabase db, RemindersConfig c) async {
  await writeSetting(db, 'reminders', c.encode());
  await applyReminders(db);
}

Future<void> applyReminders(AppDatabase db) async {
  final n = NotificationsService.instance;
  if (!n.supported) return;
  await n.init();
  // First run: store the defaults so Settings can show and edit them.
  final raw = await readSetting(db, 'reminders');
  if (raw == null) await writeSetting(db, 'reminders', RemindersConfig.defaults.encode());
  final c = RemindersConfig.parse(raw);
  final ar = await readSetting(db, appLanguageKey) == 'ar';
  String tr(String en, String arText) => ar ? arText : en;

  await n.cancel(weighInReminderId);
  await n.cancel(planWeekReminderId);
  _watchForRate(db);
  await guardedReminderRun(() => _refreshRateReminder(db), name: 'rate');
  if (!c.enabled) return;

  if (c.weighIn.on) {
    await n.scheduleWeekly(
      weighInReminderId,
      c.weighIn.weekday ?? DateTime.friday,
      c.weighIn.hour,
      c.weighIn.minute,
      tr('Weigh-in day', 'يوم الوزن'),
      tr('Step on the scale and log it: one tap each.', 'اطلع على الميزان وسجّله: ضغطة واحدة لكل واحد.'),
      payload: '/track',
    );
  }
  if (c.planWeek.on) {
    await n.scheduleWeekly(
      planWeekReminderId,
      c.planWeek.weekday ?? DateTime.thursday,
      c.planWeek.hour,
      c.planWeek.minute,
      tr('Plan next week', 'خطّط للأسبوع الجاي'),
      tr('Pick the dinners and order the groceries for Friday.', 'اختار العشاوات واطلب البقالة ليوم الجمعة.'),
      payload: '/plan/swipe',
    );
  }
}

final _rateWatch = Expando<StreamSubscription<void>>();

/// Dinner is usually marked cooked (or rated) long after [applyReminders] ran: follow those two tables.
void _watchForRate(AppDatabase db) => _rateWatch[db] ??= db
    .tableUpdates(TableUpdateQuery.onAllTables([db.planEntries, db.ratings]))
    .listen((_) => unawaited(guardedReminderRun(() => _refreshRateReminder(db), name: 'rate')));

Future<void> _refreshRateReminder(AppDatabase db) async {
  final n = NotificationsService.instance;
  final c = await loadReminders(db);
  final r = c.enabled && c.rateDinner.on ? await planRateReminder(db, c.rateDinner, now: DateTime.now()) : null;
  await n.cancelRange(rateDinnerReminderBase, rateDinnerReminderBase + 99);
  if (r != null) await n.scheduleAt(rateDinnerReminderBase, r.at, r.title, r.body, payload: '/');
}

/// Tonight's "how was dinner?": only when today's dinner is marked cooked, not yet rated by this phone's
/// owner, and the reminder time is still ahead. Null otherwise.
Future<({DateTime at, String title, String body})?> planRateReminder(AppDatabase db, ReminderSlot slot, {required DateTime now}) async {
  final day = DateTime(now.year, now.month, now.day);
  final at = DateTime(day.year, day.month, day.day, slot.hour, slot.minute);
  if (!at.isAfter(now)) return null;
  final ar = await readSetting(db, appLanguageKey) == 'ar';
  final person = await readSetting(db, 'device.person');
  final cooked = await (db.select(db.planEntries)
        ..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.status.equals('cooked') & t.day.equals(day)))
      .get();
  for (final e in cooked) {
    if (e.dishId == null && (e.freeText ?? '').isEmpty) continue;
    if (person != null && e.dishId != null) {
      final rated = await (db.select(db.ratings)
            ..where((t) => t.person.equals(person) & t.dishId.equals(e.dishId!) & t.day.equals(day) & t.deleted.equals(false)))
          .get();
      if (rated.isNotEmpty) continue;
    }
    final dish = e.dishId == null ? null : await (db.select(db.dishes)..where((t) => t.id.equals(e.dishId!))).getSingleOrNull();
    final name = (ar && (dish?.nameAr ?? '').isNotEmpty ? dish!.nameAr : dish?.name) ?? e.freeText ?? (ar ? 'عشاء النهارده' : 'tonight\'s dinner');
    return (
      at: at,
      title: ar ? 'العشاء كان عامل إزاي؟' : 'How was dinner?',
      body: ar ? '$name: أبقيه أو عدّله أو احذفه؟ ضغطة واحدة.' : '$name: keep, tweak or drop? One tap.',
    );
  }
  return null;
}
