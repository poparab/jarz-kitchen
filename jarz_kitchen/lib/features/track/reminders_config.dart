// Default reminder plan, stored under Settings key `reminders` (JSON). Pure Dart, unit-tested.
import 'dart:convert';

class ReminderSlot {
  final bool on;
  final int? weekday; // DateTime.monday..sunday, null = daily
  final int hour;
  final int minute;
  const ReminderSlot({this.on = true, this.weekday, required this.hour, this.minute = 0});

  factory ReminderSlot.fromJson(Object? j, ReminderSlot fallback) {
    if (j is! Map) return fallback;
    int? i(Object? v) => v is num ? v.round() : null;
    final h = i(j['hour']);
    final m = i(j['minute']);
    final wd = i(j['weekday']);
    return ReminderSlot(
      on: j['on'] is bool ? j['on'] as bool : fallback.on,
      weekday: (wd != null && wd >= 1 && wd <= 7) ? wd : fallback.weekday,
      hour: (h != null && h >= 0 && h < 24) ? h : fallback.hour,
      minute: (m != null && m >= 0 && m < 60) ? m : fallback.minute,
    );
  }

  Map<String, dynamic> toJson() => {'on': on, if (weekday != null) 'weekday': weekday, 'hour': hour, 'minute': minute};
}

class RemindersConfig {
  final bool enabled;
  final ReminderSlot weighIn; // Friday 08:00
  final ReminderSlot rateDinner; // every night 21:00 when a dinner was planned
  final ReminderSlot planWeek; // Thursday 19:00

  const RemindersConfig({
    this.enabled = true,
    this.weighIn = const ReminderSlot(weekday: DateTime.friday, hour: 8),
    this.rateDinner = const ReminderSlot(hour: 21),
    this.planWeek = const ReminderSlot(weekday: DateTime.thursday, hour: 19),
  });

  static const defaults = RemindersConfig();

  factory RemindersConfig.parse(String? json) {
    if (json == null || json.isEmpty) return defaults;
    try {
      final j = jsonDecode(json);
      if (j is! Map) return defaults;
      return RemindersConfig(
        enabled: j['enabled'] is bool ? j['enabled'] as bool : true,
        weighIn: ReminderSlot.fromJson(j['weighIn'], defaults.weighIn),
        rateDinner: ReminderSlot.fromJson(j['rateDinner'], defaults.rateDinner),
        planWeek: ReminderSlot.fromJson(j['planWeek'], defaults.planWeek),
      );
    } catch (_) {
      return defaults;
    }
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'weighIn': weighIn.toJson(),
        'rateDinner': rateDinner.toJson(),
        'planWeek': planWeek.toJson(),
      };

  String encode() => jsonEncode(toJson());
}
