import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart' show getSetting, setSetting;
import '../../core/notifications/notifications.dart';
import '../../core/providers.dart' show dbProvider;
import '../../core/serial_queue.dart';
import 'cook_timer.dart';

/// Settings key (local to this phone) the running timers are kept under, as end times, so a reload or a
/// restart does not lose them.
const cookTimersKey = 'cook.timers';

/// Concurrent named timers. Lives for the whole app session so timers keep running if the
/// cook screen is left, and is saved to Settings so they survive a reload. Android also gets a
/// scheduled notification per timer.
class CookTimersNotifier extends Notifier<List<CookTimer>> {
  Timer? _ticker;
  final _saves = SerialQueue();
  bool _touched = false;

  @override
  List<CookTimer> build() {
    ref.onDispose(() => _ticker?.cancel());
    Future<void>.microtask(_restore);
    return const [];
  }

  Future<void> _restore() async {
    try {
      final raw = await getSetting(ref.read(dbProvider), cookTimersKey);
      if (raw == null || raw.isEmpty || _touched) return;
      final now = DateTime.now();
      final list = [
        for (final j in (jsonDecode(raw) as List)) ?CookTimer.fromJson(j),
      ].where((t) => t.paused || t.endAt!.isAfter(now.subtract(const Duration(minutes: 10)))).toList();
      if (list.isEmpty) return;
      state = list;
      _ensureTicker();
    } catch (_) {
      // no database (a bare test) or a bad value: start empty
    }
  }

  void _persist() {
    _touched = true;
    final json = jsonEncode([for (final t in state) t.toJson()]);
    _saves.run(() async {
      try {
        await setSetting(ref.read(dbProvider), cookTimersKey, json);
      } catch (_) {}
    });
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
    if (changed) {
      state = next;
      _persist();
    }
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
    // The same timer is never started twice (a double tap, or the voice command next to a tap).
    if (state.any((t) => t.label == label && !t.alerted)) return true;
    final id = nextTimerId(state.map((t) => t.id));
    if (id == null) return false;
    final t = CookTimer.start(id, label, seconds, DateTime.now());
    state = [...state, t];
    _persist();
    _schedule(t);
    _ensureTicker();
    return true;
  }

  void _replace(int id, CookTimer Function(CookTimer) f) {
    state = [for (final t in state) t.id == id ? f(t) : t];
    _persist();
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
    _persist();
  }
}

final cookTimersProvider = NotifierProvider<CookTimersNotifier, List<CookTimer>>(CookTimersNotifier.new);
