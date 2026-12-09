import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/notifications.dart';
import 'cook_timer.dart';

/// Concurrent named timers. Lives for the whole app session so timers keep running if the
/// cook screen is left. Android also gets a scheduled notification per timer.
class CookTimersNotifier extends Notifier<List<CookTimer>> {
  Timer? _ticker;

  @override
  List<CookTimer> build() {
    ref.onDispose(() => _ticker?.cancel());
    return const [];
  }

  bool get _notify => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _ensureTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now();
    var changed = false;
    final next = <CookTimer>[];
    for (final t in state) {
      if (t.isDone(now) && !t.alerted) {
        _alert(t);
        next.add(t.markAlerted());
        changed = true;
      } else {
        next.add(t);
      }
    }
    if (changed) state = next;
    if (state.every((t) => t.paused || t.alerted)) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _alert(CookTimer t) {
    try {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  void _schedule(CookTimer t) {
    if (!_notify || t.endAt == null) return;
    NotificationsService.instance.scheduleAt(t.id, t.endAt!, 'Timer done', t.label);
  }

  void _unschedule(int id) {
    if (_notify) NotificationsService.instance.cancel(id);
  }

  /// Returns false when all 100 timer slots are in use.
  bool start(String label, int seconds) {
    final id = nextTimerId(state.map((t) => t.id));
    if (id == null) return false;
    final t = CookTimer.start(id, label, seconds, DateTime.now());
    state = [...state, t];
    _schedule(t);
    _ensureTicker();
    return true;
  }

  void _replace(int id, CookTimer Function(CookTimer) f) {
    state = [for (final t in state) t.id == id ? f(t) : t];
  }

  CookTimer? _find(int id) => state.where((t) => t.id == id).firstOrNull;

  void togglePause(int id) {
    final t = _find(id);
    if (t == null) return;
    final now = DateTime.now();
    if (t.running && !t.isDone(now)) {
      _replace(id, (t) => t.pause(now));
      _unschedule(id);
    } else if (t.paused) {
      _replace(id, (t) => t.resume(now));
      _schedule(_find(id)!);
      _ensureTicker();
    }
  }

  void addMinute(int id) {
    final t = _find(id);
    if (t == null) return;
    final now = DateTime.now();
    _replace(id, (t) => t.addSeconds(60, now));
    final nt = _find(id)!;
    if (nt.running) _schedule(nt);
    _ensureTicker();
  }

  void cancel(int id) {
    _unschedule(id);
    state = [for (final t in state) if (t.id != id) t];
  }
}

final cookTimersProvider = NotifierProvider<CookTimersNotifier, List<CookTimer>>(CookTimersNotifier.new);
