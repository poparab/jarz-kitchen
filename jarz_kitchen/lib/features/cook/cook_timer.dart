// Pure timer model for cook mode. Time is always passed in, so it is testable.
const timerIdFrom = 1600;
const timerIdTo = 1699;

/// Lowest free notification id in 1600..1699, or null if all are taken.
int? nextTimerId(Iterable<int> used) {
  final u = used.toSet();
  for (var i = timerIdFrom; i <= timerIdTo; i++) {
    if (!u.contains(i)) return i;
  }
  return null;
}

class CookTimer {
  final int id; // also the notification id
  final String label;
  final int totalSec;
  final DateTime? endAt; // running: when it fires
  final int pausedRemainingSec; // paused: seconds left
  final bool alerted;
  const CookTimer({
    required this.id,
    required this.label,
    required this.totalSec,
    this.endAt,
    this.pausedRemainingSec = 0,
    this.alerted = false,
  });

  factory CookTimer.start(int id, String label, int seconds, DateTime now) =>
      CookTimer(id: id, label: label, totalSec: seconds, endAt: now.add(Duration(seconds: seconds)));

  bool get running => endAt != null;
  bool get paused => endAt == null;

  int remainingSec(DateTime now) {
    if (endAt == null) return pausedRemainingSec;
    final ms = endAt!.difference(now).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  bool isDone(DateTime now) => running && remainingSec(now) == 0;

  CookTimer pause(DateTime now) =>
      running ? CookTimer(id: id, label: label, totalSec: totalSec, pausedRemainingSec: remainingSec(now)) : this;

  CookTimer resume(DateTime now) => paused
      ? CookTimer(id: id, label: label, totalSec: totalSec, endAt: now.add(Duration(seconds: pausedRemainingSec)))
      : this;

  CookTimer addSeconds(int s, DateTime now) {
    if (running) {
      final base = isDone(now) ? now : endAt!;
      return CookTimer(id: id, label: label, totalSec: totalSec + s, endAt: base.add(Duration(seconds: s)));
    }
    return CookTimer(id: id, label: label, totalSec: totalSec + s, pausedRemainingSec: pausedRemainingSec + s);
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'label': label,
        'total': totalSec,
        if (endAt != null) 'end': endAt!.millisecondsSinceEpoch,
        'paused': pausedRemainingSec,
        'alerted': alerted,
      };

  static CookTimer? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], label = j['label'], total = j['total'];
    if (id is! int || label is! String || total is! int) return null;
    final end = j['end'];
    return CookTimer(
      id: id,
      label: label,
      totalSec: total,
      endAt: end is int ? DateTime.fromMillisecondsSinceEpoch(end) : null,
      pausedRemainingSec: j['paused'] is int ? j['paused'] as int : 0,
      alerted: j['alerted'] == true,
    );
  }

  CookTimer markAlerted() =>
      CookTimer(id: id, label: label, totalSec: totalSec, endAt: endAt, pausedRemainingSec: pausedRemainingSec, alerted: true);
}

/// "7:05" or "1:02:03".
String formatCountdown(int sec) {
  final s = sec < 0 ? 0 : sec;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final r = s % 60;
  final rr = r.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$rr';
  return '$m:$rr';
}
