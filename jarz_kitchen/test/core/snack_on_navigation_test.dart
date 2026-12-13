// R2-U11: a snackbar does not follow the user to another screen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarz_kitchen/core/widgets/snack_on_navigation.dart';

void main() {
  testWidgets('the Swapped ... Undo snackbar is gone after going to another route, and stays while on the same one', (t) async {
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (c, s) => Scaffold(
              body: Column(children: [
                TextButton(onPressed: () => ScaffoldMessenger.of(c).showSnackBar(const SnackBar(duration: Duration(minutes: 5), content: Text('Swapped Fri dinner'))), child: const Text('swap')),
                TextButton(onPressed: () => c.go('/freezer'), child: const Text('go')),
              ]))),
      GoRoute(path: '/freezer', builder: (c, s) => const Scaffold(body: Text('freezer'))),
    ]);
    final stop = clearSnackbarsOnNavigation(router, appMessengerKey);
    addTearDown(stop);
    await t.pumpWidget(MaterialApp.router(routerConfig: router, scaffoldMessengerKey: appMessengerKey));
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
}
