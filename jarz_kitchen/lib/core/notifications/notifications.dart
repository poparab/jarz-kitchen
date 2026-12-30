// SHARED API — implemented by the TRACK/TODAY worker with flutter_local_notifications
// + timezone. Other modules call these methods and must not change the signatures.
// On web (and in tests) every method is a safe no-op.
//
// Notification id ranges (avoid collisions):
//   1000–1099 weigh-in · 1100–1199 rate dinner
//   1200–1299 the one 21:00 "tonight" reminder: thaw, pack, soak (1200 + nights from today)
//   1300–1399 marinade heads-up · 1400–1499 prep session · 1500–1599 training
//   1600–1699 cook timers · 1700–1799 weekly review / planning
//   1800–1899 and 1900–1929: retired (old breakfast and soak reminders); only cancelled
//
// Tap navigation: payloads are app routes ("/track") or short tags ("freezer:<id>", "prep",
// "breakfast"); main.dart maps them with routeForPayload (payload_routes.dart) for [onTap] and
// the cold-start [launchPayload].
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationsService {
  NotificationsService._();
  static final NotificationsService instance = NotificationsService._();

  static const remindersChannel = 'reminders';
  static const timersChannel = 'timers';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<String> _taps = StreamController<String>.broadcast();
  bool _ready = false;
  Future<void>? _initFuture;

  /// Emits the payload (an app route) each time the user taps a notification while the app runs.
  Stream<String> get onTap => _taps.stream;

  /// Payload of the notification that cold-started the app, if any. Read once after init().
  String? launchPayload;

  /// True when notifications can work on this platform (not web, not desktop).
  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() {
    if (!supported) return Future.value();
    return _initFuture ??= _init();
  }

  Future<void> _init() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (r) {
          final p = r.payload;
          if (p != null && p.isNotEmpty) _taps.add(p);
        },
      );
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        remindersChannel,
        'Reminders',
        description: 'Weigh-in, rate dinner, thaw and prep reminders',
        importance: Importance.high,
      ));
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        timersChannel,
        'Timers',
        description: 'Cooking and rest timers',
        importance: Importance.max,
      ));
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        launchPayload = launch?.notificationResponse?.payload;
      }
      _ready = true;
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
  }

  /// Asks for the notification permission (Android 13+) and, best effort, exact alarms.
  Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    if (!_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission() ?? false;
      if (granted && !(await android?.canScheduleExactNotifications() ?? false)) {
        await android?.requestExactAlarmsPermission();
      }
      return granted;
    } catch (e) {
      debugPrint('Notification permission failed: $e');
      return false;
    }
  }

  /// Whether the user currently allows notifications.
  Future<bool> get enabled async {
    if (!supported) return false;
    await init();
    if (!_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  NotificationDetails _details(int id, String body) {
    final timer = id >= 1600 && id < 1700;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        timer ? timersChannel : remindersChannel,
        timer ? 'Timers' : 'Reminders',
        importance: timer ? Importance.max : Importance.high,
        priority: Priority.high,
        styleInformation: body.contains('\n') ? BigTextStyleInformation(body) : null,
        category: timer ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
      ),
    );
  }

  /// Show now.
  Future<void> show(int id, String title, String body, {String? payload}) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.show(id: id, title: title, body: body, notificationDetails: _details(id, body), payload: payload);
    } catch (e) {
      debugPrint('Notification show failed: $e');
    }
  }

  Future<AndroidScheduleMode> _mode() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final exact = await android?.canScheduleExactNotifications() ?? false;
      return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    } catch (_) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  Future<void> _schedule(
    int id,
    tz.TZDateTime when,
    String title,
    String body,
    String? payload,
    DateTimeComponents? repeat,
  ) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    var mode = await _mode();
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await _plugin.zonedSchedule(
          id: id,
          scheduledDate: when,
          notificationDetails: _details(id, body),
          androidScheduleMode: mode,
          title: title,
          body: body,
          payload: payload,
          matchDateTimeComponents: repeat,
        );
        return;
      } catch (e) {
        // Exact alarms refused at the OS level: fall back to inexact once.
        if (mode == AndroidScheduleMode.inexactAllowWhileIdle) {
          debugPrint('Notification schedule failed: $e');
          return;
        }
        mode = AndroidScheduleMode.inexactAllowWhileIdle;
      }
    }
  }

  /// One-off at a local date-time.
  Future<void> scheduleAt(int id, DateTime at, String title, String body, {String? payload}) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    final when = tz.TZDateTime.from(at, tz.local);
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _schedule(id, when, title, body, payload, null);
  }

  /// Every day at hour:minute.
  Future<void> scheduleDaily(int id, int hour, int minute, String title, String body, {String? payload}) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    await _schedule(id, nextInstance(tz.TZDateTime.now(tz.local), hour, minute), title, body, payload,
        DateTimeComponents.time);
  }

  /// Every week on [weekday] (DateTime.monday..sunday) at hour:minute.
  Future<void> scheduleWeekly(int id, int weekday, int hour, int minute, String title, String body,
      {String? payload}) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    await _schedule(id, nextInstance(tz.TZDateTime.now(tz.local), hour, minute, weekday: weekday), title, body,
        payload, DateTimeComponents.dayOfWeekAndTime);
  }

  Future<void> cancel(int id) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('Notification cancel failed: $e');
    }
  }

  Future<void> cancelRange(int fromId, int toId) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final p in pending) {
        if (p.id >= fromId && p.id <= toId) await _plugin.cancel(id: p.id);
      }
    } catch (e) {
      debugPrint('Notification cancelRange failed: $e');
    }
  }

  /// Next local occurrence of hour:minute (on [weekday] if given), strictly in the future.
  @visibleForTesting
  static tz.TZDateTime nextInstance(tz.TZDateTime now, int hour, int minute, {int? weekday}) {
    var d = tz.TZDateTime(now.location, now.year, now.month, now.day, hour, minute);
    if (weekday != null) {
      while (d.weekday != weekday) {
        d = tz.TZDateTime(now.location, d.year, d.month, d.day + 1, hour, minute);
      }
    }
    while (!d.isAfter(now)) {
      d = tz.TZDateTime(now.location, d.year, d.month, d.day + (weekday == null ? 1 : 7), hour, minute);
    }
    return d;
  }
}
