// SHARED CONTRACT (interface I1) — one clock for the whole app.
//
// Any provider that decides by date or hour must `ref.watch(clockProvider)` or
// `ref.watch(todayProvider)` instead of calling DateTime.now(), so the screen moves on by
// itself (the Thursday jump to next week, "tonight" after 20:30) without a restart.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Holds "now" to the minute. It does not run a timer itself (a timer inside a provider would
/// stay pending in every widget test): [ClockTicker], started once by the app shell, and the
/// app-resume hook call [refresh]. Tests override [now] to control the time.
class ClockNotifier extends Notifier<DateTime> {
  /// The real time. Tests override this to control the clock.
  DateTime now() => DateTime.now();

  @override
  DateTime build() => _minute(now());

  /// Re-reads the time (minute tick, app resume). Only notifies when the minute changed.
  void refresh() {
    final n = _minute(now());
    if (n != state) state = n;
  }

  static DateTime _minute(DateTime d) => DateTime(d.year, d.month, d.day, d.hour, d.minute);
}

/// Calls [ClockNotifier.refresh] every [period] (default one minute) until [stop].
class ClockTicker {
  ClockTicker(this._notifier, {this.period = const Duration(minutes: 1)});
  final ClockNotifier _notifier;
  final Duration period;
  Timer? _timer;

  void start() => _timer ??= Timer.periodic(period, (_) => _notifier.refresh());

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

/// The current time, to the minute.
final clockProvider = NotifierProvider<ClockNotifier, DateTime>(ClockNotifier.new);

/// Today at local midnight. Only notifies when the date changes.
final todayProvider = Provider<DateTime>((ref) => _dateOnly(ref.watch(clockProvider)));
