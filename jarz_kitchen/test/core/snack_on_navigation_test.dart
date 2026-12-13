// R2-U11 / R3-B2: only the contextual Undo snackbar is cleared by navigation; a confirmation raised just
// before a `go` stays.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarz_kitchen/core/widgets/snack_on_navigation.dart';

Future<void> _app(WidgetTester t) async {
  void plain(BuildContext c, String text) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(duration: const Duration(minutes: 5), content: Text(text)));
  void undo(BuildContext c, String text) =>
      showUndoSnackBar(ScaffoldMessenger.of(c), SnackBar(duration: const Duration(minutes: 5), content: Text(text), action: SnackBarAction(label: 'Undo', onPressed: () {})));
  final router = GoRouter(routes: [
    GoRoute(
        path: '/',
        builder: (c, s) => Scaffold(
                body: Column(children: [
              TextButton(onPressed: () => undo(c, 'Swapped Fri dinner'), child: const Text('swap')),
              TextButton(onPressed: () => c.go('/freezer'), child: const Text('go')),
              // confirmation shown, then navigate in the same handler (swipe_screen / shop_screen)
              TextButton(
                  onPressed: () {
                    plain(c, 'Week confirmed');
                    c.go('/freezer');
                  },
                  child: const Text('confirm')),
              // an Undo snackbar raised in the same handler as the navigation
              TextButton(
                  onPressed: () {
                    undo(c, 'Saved, Undo');
                    c.go('/freezer');
                  },
                  child: const Text('save-and-go')),
            ]))),
    GoRoute(path: '/freezer', builder: (c, s) => const Scaffold(body: Text('freezer'))),
  ]);
  final stop = clearSnackbarsOnNavigation(router, appMessengerKey);
  addTearDown(stop);
  await t.pumpWidget(MaterialApp.router(routerConfig: router, scaffoldMessengerKey: appMessengerKey));
}

void main() {
  testWidgets('the Swapped ... Undo snackbar is gone after going to another route, and stays while on the same one', (t) async {
    await _app(t);
    await t.tap(find.text('swap'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Swapped Fri dinner'), findsOneWidget);
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('freezer'), findsOneWidget);
    expect(find.text('Swapped Fri dinner'), findsNothing);
  });

  testWidgets('R3-B2: a confirmation shown just before go stays visible on the next screen', (t) async {
    await _app(t);
    await t.tap(find.text('confirm'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('freezer'), findsOneWidget);
    expect(find.text('Week confirmed'), findsOneWidget);
  });

  testWidgets('R3-B2: an Undo snackbar shown in the same frame as the navigation is not cleared', (t) async {
    await _app(t);
    await t.tap(find.text('save-and-go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('freezer'), findsOneWidget);
    expect(find.text('Saved, Undo'), findsOneWidget);
  });
}
