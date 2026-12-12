// Shared helpers for the W3 widget tests: a fake clock and a pump that sets the app language.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';

class FakeClock extends ClockNotifier {
  FakeClock(this.t);
  DateTime t;
  @override
  DateTime now() => t;
}

void quietDrift() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

/// Pumps [screen] in a phone-sized view. [at] fixes the clock; [arabic] switches the app language.
Future<ProviderContainer> pumpScreen(
  WidgetTester t,
  AppDatabase db,
  Widget screen, {
  DateTime? at,
  FakeClock? clock,
  bool arabic = false,
  Size size = const Size(400, 1400),
  List<Override> overrides = const [],
  Widget Function(Widget child)? wrap,
}) async {
  SerialQueue.resetAll(); // global queue: a finished test's tail never completes in this test's zone
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fake = clock ?? (at == null ? null : FakeClock(at));
  final home = wrap == null ? screen : wrap(screen);
  await t.pumpWidget(ProviderScope(
    overrides: [dbProvider.overrideWithValue(db), if (fake != null) clockProvider.overrideWith(() => fake), ...overrides],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: arabic ? const Locale('ar') : const Locale('en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  ));
  await t.pump(const Duration(milliseconds: 300));
  return ProviderScope.containerOf(t.element(find.byType(MaterialApp)));
}

Future<void> unmountAll(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 100));
}
