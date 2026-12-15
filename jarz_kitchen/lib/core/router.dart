// SHARED CONTRACT — routes. Module workers must NOT edit this file; navigate with
// context.go/push using the paths below. Ask in your report for a new route.
//
//   /                      Today            (features/today)
//   /plan                  Planner          (features/planner)
//   /plan/week[?week=yyyy-mm-dd]   Swipe to plan the week (features/planner/swipe); /plan/swipe is an alias
//   /plan/shopping         Shopping list (same screen as /shop)
//   /kitchen               Kitchen hub      (features/kitchen)
//   /library               Library          (features/library)
//   /library/dish/:id      Dish detail
//   /library/edit/:id      Dish editor      (id == 'new' for a new dish)
//   /shop                  Shopping list    (features/shop)
//   /cook/:dishId          Cook mode        (features/cook)
//   /prep[?week=yyyy-mm-dd] Prep session of the week (features/prep)
//   /commissary            Monthly commissary waves (features/commissary)
//   /freezer               Fridge & freezer (features/freezer)
//   /prep-fridge           Prep fridge: stock of prepped components (features/prep)
//   /prep-guide            Prep & storage guide (features/prep)
//   /train                 Train            (features/train)
//   /train/session/:id     Live workout     (id == 'new?mode=home|gym|swim')
//   /track                 Track            (features/track)
//   /discover              Discover/import  (features/discover)
//   /coach                 Coach            (features/coach)
//   /coach/sprint/:id      Sprint review    (features/coach)
//   /coach/sprint-new[?after=id]  Start next sprint form (features/coach)
//   /settings              Settings         (features/settings)
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'l10n/l10n.dart';

import '../features/coach/coach_screen.dart';
import '../features/coach/sprint_screen.dart';
import '../features/commissary/commissary_screen.dart';
import '../features/cook/cook_mode_screen.dart';
import '../features/discover/discover_screen.dart';
import '../features/freezer/freezer_screen.dart';
import '../features/kitchen/kitchen_hub_screen.dart';
import '../features/library/dish_detail_screen.dart';
import '../features/library/dish_edit_screen.dart';
import '../features/library/library_screen.dart';
import '../features/planner/planner_screen.dart';
import '../features/planner/swipe/swipe_screen.dart';
import '../features/prep/prep_fridge_screen.dart';
import '../features/prep/prep_screen.dart';
import '../features/prep/prep_storage_guide_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shop/shop_screen.dart';
import '../features/today/today_screen.dart';
import '../features/track/track_screen.dart';
import '../features/train/train_screen.dart';
import '../features/train/workout_session_screen.dart';

/// Makes the browser address follow pushed pages too (the swipe planner at `/plan/week`, the library, ...), so
/// back, refresh and a copied link land on the same screen (R2-U11). Call once before the router is used.
void reflectPushedRoutesInUrl() => GoRouter.optionURLReflectsImperativeAPIs = true;

final appRouter = GoRouter(
  initialLocation: '/',
  // Unknown paths (old links, typos) go home instead of showing a raw error page.
  onException: (context, state, router) => router.go('/'),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/', builder: (c, s) => const TodayScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/plan', builder: (c, s) => const PlannerScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/kitchen', builder: (c, s) => const KitchenHubScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/train', builder: (c, s) => const TrainScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/track', builder: (c, s) => const TrackScreen())]),
      ],
    ),
    // /plan/week and /plan/shopping are the addresses of the Plan sub-screens (reload and links
    // land on them); /plan/swipe and /shop stay as aliases for old notifications and links.
    for (final path in const ['/plan/week', '/plan/swipe'])
      GoRoute(
        path: path,
        builder: (c, s) => SwipeScreen(week: DateTime.tryParse(s.uri.queryParameters['week'] ?? '')),
      ),
    // R5-U10: the Library pages are framed: opened by their address (a refresh) they get the bottom navigation, and their
    // back arrow (deepLinkBack) leads to the Library instead of nowhere.
    GoRoute(path: '/library', builder: (c, s) => const DeepLinkFrame(tab: 2, child: LibraryScreen())),
    GoRoute(path: '/library/dish/:id', builder: (c, s) => DeepLinkFrame(tab: 2, child: DishDetailScreen(id: s.pathParameters['id']!))),
    GoRoute(path: '/library/edit/:id', builder: (c, s) => DeepLinkFrame(tab: 2, child: DishEditScreen(id: s.pathParameters['id']!))),
    for (final path in const ['/plan/shopping', '/shop']) GoRoute(path: path, builder: (c, s) => const ShopScreen()),
    GoRoute(path: '/cook/:dishId', builder: (c, s) => CookModeScreen(dishId: s.pathParameters['dishId']!)),
    GoRoute(
      path: '/prep',
      builder: (c, s) {
        final w = DateTime.tryParse(s.uri.queryParameters['week'] ?? '');
        return PrepScreen(weekFriday: w == null ? null : DateTime(w.year, w.month, w.day));
      },
    ),
    GoRoute(path: '/freezer', builder: (c, s) => const FreezerScreen()),
    GoRoute(path: '/commissary', builder: (c, s) => DeepLinkFrame(tab: 2, child: const CommissaryScreen())),
    GoRoute(path: '/prep-fridge', builder: (c, s) => const PrepFridgeScreen()),
    GoRoute(path: '/prep-guide', builder: (c, s) => DeepLinkFrame(tab: 2, child: const PrepStorageGuideScreen())),
    GoRoute(
      path: '/train/session/:id',
      builder: (c, s) => WorkoutSessionScreen(
        id: s.pathParameters['id'] == 'new' ? 'new:${s.uri.queryParameters['mode'] ?? 'home'}' : s.pathParameters['id']!,
      ),
    ),
    GoRoute(path: '/discover', builder: (c, s) => const DiscoverScreen()),
    GoRoute(path: '/coach', builder: (c, s) => const CoachScreen()),
    GoRoute(path: '/coach/sprint/:id', builder: (c, s) => DeepLinkFrame(tab: 4, child: SprintReviewScreen(id: s.pathParameters['id']!))),
    GoRoute(path: '/coach/sprint-new', builder: (c, s) => DeepLinkFrame(tab: 4, child: SprintFormScreen(afterId: s.uri.queryParameters['after']))),
    GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
  ],
);

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: _tabDestinations(context),
      ),
    );
  }
}

const _tabPaths = ['/', '/plan', '/kitchen', '/train', '/track'];

List<NavigationDestination> _tabDestinations(BuildContext context) => [
      NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: context.tr('Today', 'اليوم')),
      NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: context.tr('Plan', 'الخطة')),
      NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: context.tr('Kitchen', 'المطبخ')),
      NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: context.tr('Train', 'التمرين')),
      NavigationDestination(icon: Icon(Icons.monitor_weight_outlined), selectedIcon: Icon(Icons.monitor_weight), label: context.tr('Track', 'المتابعة')),
    ];

/// A page that is normally pushed on top of a tab. When it is the only page (opened by its address after a refresh or
/// from a copied link) it gets the bottom navigation of [tab], so the app is not a dead end (R5-U10); pushed from a
/// tab it is shown as it is.
class DeepLinkFrame extends StatelessWidget {
  const DeepLinkFrame({super.key, required this.tab, required this.child});
  final int tab;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.canPop()) return child;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        key: const Key('deep-link-nav'),
        selectedIndex: tab,
        onDestinationSelected: (i) => context.go(_tabPaths[i]),
        destinations: _tabDestinations(context),
      ),
    );
  }
}
