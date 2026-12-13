// R2-U11: a pushed page (the swipe planner) shows in the address, so refresh and back land on it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarz_kitchen/core/router.dart';

void main() {
  tearDown(() => GoRouter.optionURLReflectsImperativeAPIs = false);

  testWidgets('push updates the router location once reflectPushedRoutesInUrl ran', (t) async {
    reflectPushedRoutesInUrl();
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (c, s) => Scaffold(body: TextButton(onPressed: () => c.push('/plan/week?week=2026-12-18'), child: const Text('plan')))),
      GoRoute(path: '/plan/week', builder: (c, s) => const Scaffold(body: Text('swipe'))),
    ]);
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    await t.tap(find.text('plan'));
    await t.pumpAndSettle();
    expect(find.text('swipe'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/plan/week');
    expect(router.routeInformationProvider.value.uri.queryParameters['week'], '2026-12-18');
  });

  test('main() turns it on, and the app has the swipe route', () {
    expect(File('lib/main.dart').readAsStringSync(), contains('reflectPushedRoutesInUrl();'));
    expect(File('lib/core/router.dart').readAsStringSync(), contains("'/plan/week'"));
  });
}
