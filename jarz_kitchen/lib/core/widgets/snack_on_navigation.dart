// R2-U11: a snackbar with an Undo (for example "Swapped Fri dinner ... Undo") belongs to the screen that raised
// it. Clear it when the route changes, so an Undo cannot follow the user to a screen that has nothing to do
// with it. R3-B2: only those contextual snackbars are cleared (shown through [showUndoSnackBar]); a plain
// confirmation shown just before a `go` ("Week confirmed ...") stays, and so does an Undo snackbar shown in
// the same frame as the navigation.
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';

/// Messenger key of the app; pass it to `MaterialApp.router(scaffoldMessengerKey: ...)`.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _contextual;
bool _shownThisFrame = false;

/// Shows [bar] (replacing the current snackbar) and marks it as tied to the current screen: the next route
/// change clears it, unless the change happens in the same frame it was shown in.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showUndoSnackBar(ScaffoldMessengerState messenger, SnackBar bar) {
  messenger.hideCurrentSnackBar();
  final c = messenger.showSnackBar(bar);
  _contextual = c;
  _shownThisFrame = true;
  SchedulerBinding.instance.addPostFrameCallback((_) => _shownThisFrame = false);
  SchedulerBinding.instance.scheduleFrame();
  c.closed.then((_) {
    if (identical(_contextual, c)) _contextual = null;
  });
  return c;
}

/// Clears the contextual (Undo) snackbar whenever [router]'s location changes (tab switch, push, pop, go).
/// Returns the function that stops listening.
VoidCallback clearSnackbarsOnNavigation(GoRouter router, GlobalKey<ScaffoldMessengerState> key) {
  var last = router.routeInformationProvider.value.uri.toString();
  void onChange() {
    final now = router.routeInformationProvider.value.uri.toString();
    if (now == last) return;
    last = now;
    final c = _contextual;
    if (c == null || _shownThisFrame) return;
    _contextual = null;
    key.currentState?.removeCurrentSnackBar();
  }

  router.routerDelegate.addListener(onChange);
  return () => router.routerDelegate.removeListener(onChange);
}
