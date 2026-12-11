// Applies the reminder plan (Settings key `reminders`) to the OS scheduler.
// Call applyReminders(db) at app start and whenever the plan, the settings or the app resumes:
// it is idempotent (same ids are replaced) and a no-op on web.
import 'package:drift/drift.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/notifications/notifications.dart';
import '../../core/providers.dart';
import 'reminders_config.dart';
import 'track_repository.dart';
import 'trend_math.dart';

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
  await n.cancelRange(rateDinnerReminderBase, rateDinnerReminderBase + 99);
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
  if (c.rateDinner.on) await _scheduleRateDinner(db, c.rateDinner, ar);
}

/// One notification per coming night that actually has a dinner planned, unless it is already rated
/// by this phone's owner. Re-run on every app open so plan changes are picked up.
Future<void> _scheduleRateDinner(AppDatabase db, ReminderSlot slot, bool ar) async {
  final n = NotificationsService.instance;
  final person = await readSetting(db, 'device.person');
  final start = today();
  final end = start.add(const Duration(days: 6));
  final plan = await (db.select(db.planEntries)
        ..where((t) =>
            t.deleted.equals(false) &
            t.slot.equals('dinner') &
            t.dishId.isNotNull() &
            t.day.isBiggerOrEqualValue(start) &
            t.day.isSmallerOrEqualValue(end)))
      .get();
  final dishes = {for (final d in await (db.select(db.dishes)..where((t) => t.deleted.equals(false))).get()) d.id: d};
  final rated = <String>{};
  if (person != null) {
    for (final r in await (db.select(db.ratings)..where((t) => t.person.equals(person) & t.deleted.equals(false))).get()) {
      rated.add('${r.dishId}|${dayKey(r.day)}');
    }
  }
  for (final e in plan) {
    if (e.status == 'skipped' || e.status == 'eaten_out') continue;
    final offset = daysBetween(start, e.day);
    if (offset < 0 || offset > 6) continue;
    if (rated.contains('${e.dishId}|${dayKey(e.day)}')) continue;
    final at = DateTime(e.day.year, e.day.month, e.day.day, slot.hour, slot.minute);
    final dish = dishes[e.dishId];
    final name = (ar && (dish?.nameAr ?? '').isNotEmpty ? dish!.nameAr : dish?.name) ?? e.freeText ?? (ar ? 'عشاء النهارده' : 'tonight\'s dinner');
    await n.scheduleAt(
      rateDinnerReminderBase + offset,
      at,
      ar ? 'العشاء كان عامل إزاي؟' : 'How was dinner?',
      ar ? '$name: أبقيه أو عدّله أو احذفه؟ ضغطة واحدة.' : '$name: keep, tweak or drop? One tap.',
      payload: '/',
    );
  }
}
