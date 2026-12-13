// R2-U11: a snackbar (for example "Swapped Fri dinner ... Undo") belongs to the screen that raised it.
// Clear it when the route changes, so an Undo cannot follow the user to a screen that has nothing to do with it.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Messenger key of the app; pass it to `MaterialApp.router(scaffoldMessengerKey: ...)`.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Clears the visible snackbar whenever [router]'s location changes (tab switch, push, pop, go).
/// Returns the function that stops listening.
VoidCallback clearSnackbarsOnNavigation(GoRouter router, GlobalKey<ScaffoldMessengerState> key) {
  var last = router.routeInformationProvider.value.uri.toString();
  void onChange() {
    final now = router.routeInformationProvider.value.uri.toString();
    if (now == last) return;
    last = now;
    key.currentState?.clearSnackBars();
  }

  router.routerDelegate.addListener(onChange);
  return () => router.routerDelegate.removeListener(onChange);
}
