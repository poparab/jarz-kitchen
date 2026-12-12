// Pure helpers for web-push reminders (no Flutter, no JS): reminder kinds, browser state, the subscribe request.
import 'dart:convert';

/// Reminder kinds the server (send-reminders) knows, in display order.
const pushKinds = ['dinner_setout', 'thaw', 'breakfast', 'prep_start', 'plan_week'];

/// The hour the server sends each reminder (send-reminders). The labels are built from these, so
/// a time is never typed twice. `prep_start` is minutes before a session, `plan_week` is Thursday.
const pushReminderHour = {'dinner_setout': 17, 'thaw': 21, 'breakfast': 21, 'plan_week': 19};
const pushPrepLeadMin = 30;

/// "17:00" for a reminder kind with a fixed hour.
String pushTimeText(String kind) => '${(pushReminderHour[kind] ?? 0).toString().padLeft(2, '0')}:00';

/// Reem's defaults leave out the weekly planning nudge; his include everything.
List<String> defaultPushKinds(String? person) =>
    person == 'her' ? const ['dinner_setout', 'thaw', 'breakfast', 'prep_start'] : List.of(pushKinds);

/// Drops unknown kinds and duplicates, keeping the display order.
List<String> cleanPushKinds(Iterable<Object?> kinds) {
  final set = kinds.whereType<String>().toSet();
  return [for (final k in pushKinds) if (set.contains(k)) k];
}

/// What the page's `jkPush.state()` reports.
class PushEnv {
  const PushEnv({
    this.supported = false,
    this.standalone = false,
    this.ios = false,
    this.permission = 'unsupported',
    this.subscribed = false,
    this.endpoint = '',
  });
  final bool supported;
  final bool standalone;
  final bool ios;

  /// default | granted | denied | unsupported
  final String permission;
  final bool subscribed;
  final String endpoint;

  static PushEnv parse(String? json) {
    if (json == null || json.isEmpty) return const PushEnv();
    try {
      final j = jsonDecode(json);
      if (j is! Map) return const PushEnv();
      return PushEnv(
        supported: j['supported'] == true,
        standalone: j['standalone'] == true,
        ios: j['ios'] == true,
        permission: j['permission']?.toString() ?? 'unsupported',
        subscribed: j['subscribed'] == true,
        endpoint: j['endpoint']?.toString() ?? '',
      );
    } catch (_) {
      return const PushEnv();
    }
  }
}

enum PushAvailability {
  /// Not a browser build (Android app, tests).
  notWeb,

  /// iPhone/iPad Safari tab: web push only exists for the app opened from the Home Screen icon.
  needsInstall,

  /// Browser without service workers / push.
  unsupported,

  /// The user blocked notifications for this site.
  denied,

  /// Can be switched on with a tap.
  ready,

  /// Already subscribed on this device.
  subscribed,
}

PushAvailability availabilityOf(PushEnv env, {required bool isWeb}) {
  if (!isWeb) return PushAvailability.notWeb;
  if (env.ios && !env.standalone) return PushAvailability.needsInstall;
  if (!env.supported) return PushAvailability.unsupported;
  if (env.permission == 'denied') return PushAvailability.denied;
  if (env.subscribed && env.permission == 'granted') return PushAvailability.subscribed;
  return PushAvailability.ready;
}

/// A browser PushSubscription as `PushSubscription.toJSON()` gives it.
class PushSubscriptionData {
  const PushSubscriptionData(this.endpoint, this.p256dh, this.auth);
  final String endpoint;
  final String p256dh;
  final String auth;

  static PushSubscriptionData? parse(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final j = jsonDecode(json);
      if (j is! Map) return null;
      final keys = j['keys'];
      final e = j['endpoint']?.toString() ?? '';
      final p = keys is Map ? keys['p256dh']?.toString() ?? '' : '';
      final a = keys is Map ? keys['auth']?.toString() ?? '' : '';
      if (e.isEmpty || p.isEmpty || a.isEmpty) return null;
      return PushSubscriptionData(e, p, a);
    } catch (_) {
      return null;
    }
  }

  /// Body of POST push-subscribe.
  Map<String, dynamic> toRequest({required Iterable<String> kinds, required String lang}) => {
        'endpoint': endpoint,
        'keys': {'p256dh': p256dh, 'auth': auth},
        'kinds': cleanPushKinds(kinds),
        'lang': lang == 'ar' ? 'ar' : 'en',
      };
}
