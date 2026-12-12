// SHARED CONTRACT (interface I3) — run async jobs one at a time, in call order.
import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// Runs the jobs given to [run] strictly one after another, in the order they were added.
/// A job that throws does not stop the queue; the error goes to that job's caller only.
class SerialQueue {
  SerialQueue() {
    _all.add(this);
  }

  static final _all = <SerialQueue>[];
  Future<void> _tail = Future<void>.value();

  /// Forgets earlier jobs. Widget tests run each test in its own fake-async zone; a global queue's
  /// tail from a finished test never completes in the next one.
  @visibleForTesting
  void reset() => _tail = Future<void>.value();

  /// [reset] on every queue in the app (the stock queue, the tick queue, ...).
  @visibleForTesting
  static void resetAll() {
    for (final q in _all) {
      q.reset();
    }
  }

  Future<T> run<T>(Future<T> Function() f) {
    final result = _tail.then((_) => f());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }
}
