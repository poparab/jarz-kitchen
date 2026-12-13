// SHARED CONTRACT (interface I2) — one tap, one action.
//
// A tap handler that awaits and then pops or navigates must not run twice (a double tap used
// to pop two routes or save two rows). Use [OnceGuard] around the work and [popOnce] to pop.
import 'dart:async';

import 'package:flutter/widgets.dart';

/// Lets one run of an async job at a time. A call made while a run is in progress is ignored.
class OnceGuard {
  bool _running = false;

  /// True while a run is in progress (use it to disable a button).
  bool get running => _running;

  /// Runs [f] unless a run is already in progress. The guard opens again when [f] finishes,
  /// also when it throws (the error goes to the caller).
  Future<void> run(Future<void> Function() f) async {
    if (_running) return;
    _running = true;
    try {
      await f();
    } finally {
      _running = false;
    }
  }
}

/// One pass at a time, but a call made during a pass is never lost: it marks the guard dirty and
/// exactly one more pass runs after the current one (many calls in a row coalesce into one re-run).
/// For housekeeping and reminder scheduling, where the running pass may already have read stale data.
class CoalescingGuard {
  Future<void>? _current;
  bool _dirty = false;
  Future<void> Function()? _latest;

  bool get running => _current != null;

  /// Runs [f] now, or schedules one re-run after the running pass. The returned future completes
  /// when the pass (including the queued re-run) is done.
  Future<void> run(Future<void> Function() f) {
    _latest = f;
    final cur = _current;
    if (cur != null) {
      _dirty = true;
      return cur;
    }
    return _current = _loop();
  }

  Future<void> _loop() async {
    try {
      do {
        _dirty = false;
        await _latest!();
      } while (_dirty);
    } finally {
      _current = null;
    }
  }
}

/// Pops the route that owns [context] only if it is still the current route, so a second tap
/// (or a pop after an await) cannot remove the screen underneath.
void popOnce(BuildContext context, [Object? result]) {
  if (!context.mounted) return;
  if (ModalRoute.of(context)?.isCurrent != true) return;
  Navigator.of(context).pop(result);
}
