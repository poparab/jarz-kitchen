// Kitchen tab: big tiles to every kitchen tool, with cheap live counts.
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';

final _dishCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  final q = db.dishes.count(where: (t) => t.deleted.equals(false));
  return q.watchSingle();
});

final _openShoppingProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  // the same week the Shopping screen opens on (on Thursday that is the coming week)
  final week = planningWeekStart(ref.watch(todayProvider));
  // -1 = no list yet this week; 0 = list exists and everything is bought.
  final q = db.shoppingItems.select()..where((t) => t.deleted.equals(false) & t.weekStart.equals(week));
  return q.watch().map((rows) => rows.isEmpty ? -1 : rows.where((r) => !r.checked).length);
});

final _freezerCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  final q = db.freezerBags.count(
    where: (t) => t.deleted.equals(false) & t.status.isIn(const ['frozen', 'thawing']),
  );
  return q.watchSingle();
});

final _prepStockCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  final q = db.prepBatches.count(where: (t) => t.deleted.equals(false) & t.status.equals('active'));
  return q.watchSingle();
});

class _Tile {
  const _Tile(this.title, this.icon, this.route, this.color, [this.count]);
  final String title;
  final IconData icon;
  final String route;
  final Color color;
  final StreamProvider<int>? count;
}

final _tiles = <_Tile>[
  _Tile('Library', Icons.menu_book_rounded, '/library', AppColors.ember, _dishCountProvider),
  _Tile('Shopping list', Icons.shopping_basket_rounded, '/shop', AppColors.herb, _openShoppingProvider),
  const _Tile('Prep session', Icons.timer_rounded, '/prep', AppColors.charcoal),
  _Tile('Prep fridge', Icons.soup_kitchen_rounded, '/prep-fridge', AppColors.herb, _prepStockCountProvider),
  _Tile('Fridge & freezer', Icons.ac_unit_rounded, '/freezer', AppColors.him, _freezerCountProvider),
  const _Tile('Discover & import', Icons.travel_explore_rounded, '/discover', AppColors.saffron),
  const _Tile('Coach', Icons.psychology_alt_rounded, '/coach', AppColors.her),
  const _Tile('Settings', Icons.settings_rounded, '/settings', Color(0xFF5E5650)),
];

String? _countLabel(BuildContext c, String route, int n) => switch (route) {
      '/library' => c.tr(n == 1 ? '1 dish' : '$n dishes', n == 1 ? 'أكلة واحدة' : '$n أكلة'),
      '/shop' => n < 0
          ? c.tr('No list yet · Make it from the plan', 'مفيش قائمة لسه · اعملها من الخطة')
          : c.tr(n == 0 ? 'All done this week' : '$n to buy', n == 0 ? 'خلصت الأسبوع ده' : '$n للشراء'),
      '/prep-fridge' => c.tr(n == 1 ? '1 jar' : '$n jars', n == 1 ? 'وعاء واحد' : '$n أوعية'),
      '/freezer' => c.tr(n == 1 ? '1 bag' : '$n bags', n == 1 ? 'كيس واحد' : '$n أكياس'),
      _ => null,
    };

String _tileTitle(BuildContext c, _Tile t) => switch (t.route) {
      '/library' => c.tr('Library', 'المكتبة'),
      '/shop' => c.tr('Shopping list', 'قائمة التسوق'),
      '/prep' => c.tr('Prep session', 'جلسة التجهيز'),
      '/prep-fridge' => c.tr('Prep fridge', 'تلاجة التحضير'),
      '/freezer' => c.tr('Fridge & freezer', 'التلاجة والفريزر'),
      '/discover' => c.tr('Discover & import', 'اكتشف واستورد'),
      '/coach' => c.tr('Coach', 'المدرّب'),
      '/settings' => c.tr('Settings', 'الإعدادات'),
      _ => t.title,
    };

class KitchenHubScreen extends ConsumerWidget {
  const KitchenHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Kitchen', 'المطبخ'))),
      body: LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 1100 ? 4 : (c.maxWidth >= 840 ? 3 : 2);
        const gap = AppSpace.m;
        final width = (c.maxWidth - AppSpace.m * 2 - gap * (cols - 1)) / cols;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final t in _tiles)
                    SizedBox(width: width.floorToDouble(), child: _HubTile(tile: t)),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _HubTile extends ConsumerWidget {
  const _HubTile({required this.tile});
  final _Tile tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    String? sub;
    if (tile.count != null) {
      final v = ref.watch(tile.count!);
      sub = v.hasValue ? _countLabel(context, tile.route, v.requireValue) : null;
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(tile.route),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 132),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: tile.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(tile.icon, size: 30, color: tile.color),
                ),
                const SizedBox(height: AppSpace.m),
                Text(_tileTitle(context, tile), style: tt.titleMedium),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(sub, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
