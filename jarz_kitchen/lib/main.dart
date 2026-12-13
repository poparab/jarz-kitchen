// App entry: database, seeding, notifications, reminders, home widget, sync.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/clock.dart';
import 'core/data/seeder.dart';
import 'core/l10n/person_names.dart';
import 'core/data/settings_repo.dart';
import 'core/db/database.dart';
import 'core/l10n/l10n.dart';
import 'core/notifications/notifications.dart';
import 'core/notifications/payload_routes.dart';
import 'core/providers.dart';
import 'core/router.dart';
import 'core/sync/sync_providers.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/snack_on_navigation.dart';
import 'core/widgets/tap_guard.dart';
import 'features/coach/sprint_repository.dart' show autoStartNextSprint;
import 'features/freezer/freezer_repository.dart';
import 'features/security/app_lock.dart';
import 'features/track/reminders.dart';
import 'features/track/track_repository.dart' show dedupeRatingsOnce;
import 'features/widget/home_widget_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();

  try {
    // On the web the database lives in a shared worker that can outlive a page reload, and
    // drift runs its migration hooks only for the first page that opened it. Check the schema
    // explicitly so an app update always gets its columns before seeding.
    await db.healSchema();
  } catch (e, st) {
    debugPrint('Schema check failed: $e\n$st');
  }
  try {
    await seedIfEmpty(db);
    await reseedMissing(db);
  } catch (e, st) {
    debugPrint('Seeding failed: $e\n$st');
  }

  if (!kIsWeb) {
    try {
      await NotificationsService.instance.init();
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
  }

  reflectPushedRoutesInUrl();
  clearSnackbarsOnNavigation(appRouter, appMessengerKey);
  runApp(ProviderScope(
    overrides: [dbProvider.overrideWithValue(db)],
    child: const JarzKitchenApp(),
  ));
}

class JarzKitchenApp extends ConsumerWidget {
  const JarzKitchenApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Jarz Kitchen',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: appRouter,
      scaffoldMessengerKey: appMessengerKey,
      locale: ref.watch(appLocaleProvider),
      supportedLocales: supportedAppLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => PersonNamesScope(child: AppLock(child: _AppLifecycle(child: SyncLifecycle(child: child!)))),
    );
  }
}

/// Runs the device-side housekeeping on start and every resume: reminders, thaw
/// alerts and the home-screen widget. Routes taps on notifications and the widget.
class _AppLifecycle extends ConsumerStatefulWidget {
  const _AppLifecycle({required this.child});
  final Widget child;

  @override
  ConsumerState<_AppLifecycle> createState() => _AppLifecycleState();
}

class _AppLifecycleState extends ConsumerState<_AppLifecycle> with WidgetsBindingObserver {
  final _subs = <StreamSubscription<String>>[];
  ClockTicker? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = ClockTicker(ref.read(clockProvider.notifier))..start();
    _subs.add(NotificationsService.instance.onTap.listen(_go));
    if (!kIsWeb) _subs.add(widgetClicks().listen(_go));
    WidgetsBinding.instance.addPostFrameCallback((_) => _onStart());
  }

  Future<void> _onStart() async {
    final launch = NotificationsService.instance.launchPayload;
    if (launch != null && launch.isNotEmpty) {
      NotificationsService.instance.launchPayload = null;
      _go(launch);
    } else if (!kIsWeb) {
      final r = await widgetLaunchRoute();
      if (r != null && r.isNotEmpty) _go(r);
    }
    await _askNotificationsOnce();
    await _housekeeping();
  }

  Future<void> _askNotificationsOnce() async {
    if (!NotificationsService.instance.supported) return;
    final db = ref.read(dbProvider);
    if (await getSetting(db, 'notifications.asked') != null) return;
    await NotificationsService.instance.requestPermission();
    await setSetting(db, 'notifications.asked', 'true');
  }

  final _housekeepingGuard = CoalescingGuard();

  /// One run at a time: start and resume can overlap, and the jobs are not re-entrant.
  Future<void> _housekeeping() => _housekeepingGuard.run(_housekeepingNow);

  Future<void> _housekeepingNow() async {
    final db = ref.read(dbProvider);
    for (final job in <Future<void> Function()>[
      () => backfillSharedSettings(db),
      () => autoStartNextSprint(db, today()),
      () => dedupeRatingsOnce(db),
      () => applyReminders(db),
      () => scheduleThawReminders(db),
      () => updateHomeWidget(db),
    ]) {
      try {
        await job();
      } catch (e) {
        debugPrint('Housekeeping step failed: $e');
      }
    }
  }

  void _go(String payload) {
    final route = routeForPayload(payload);
    if (route == null) return;
    appRouter.go(route);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(clockProvider.notifier).refresh();
      _housekeeping();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.stop();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A finished sync may bring bags, plans and settings from the other device: re-plan the
    // thaw / breakfast / reminder notifications from the merged data.
    ref.listen<SyncState>(syncControllerProvider, (prev, next) {
      if (!next.running && next.lastAt != null && next.lastAt != prev?.lastAt) _housekeeping();
    });
    return widget.child;
  }
}
