// Planner extras: "This week's house sauces" chips and the breakfast flags line.
import '../../core/l10n/person_names.dart' show personLabelById;
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../library/library_repository.dart';
import '../library/library_widgets.dart' show tlabel;
import '../prep/prep_list.dart' show isAssembly;
import 'rules/breakfast_rules.dart';
import 'rules/house_sauces.dart';

/// Component ids of the week's house set (empty when none was chosen yet).
final houseSetProvider = StreamProvider.family<List<String>, DateTime>((ref, week) {
  final db = ref.watch(dbProvider);
  return (db.select(db.settings)..where((t) => t.key.equals(houseKey(week)))).watchSingleOrNull().map((r) {
    final ids = r == null ? null : decodeStrings(r.value);
    return ids ?? const <String>[];
  });
});

class HouseSaucesRow extends ConsumerWidget {
  final DateTime week;
  const HouseSaucesRow({super.key, required this.week});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comps = ref.watch(componentsProvider).value ?? const <Component>[];
    final set = ref.watch(houseSetProvider(week)).value ?? const <String>[];
    final byId = {for (final c in comps) c.id: c};
    final eligible = [for (final c in comps) if ({...houseSauceRoles, ...houseExtraRoles}.contains(c.role)) c];
    if (eligible.isEmpty && set.isEmpty) return const SizedBox.shrink();
    final db = ref.read(dbProvider);
    String name(Component c) => context.isArabic && (c.nameAr ?? '').isNotEmpty ? c.nameAr! : c.name;

    Future<void> suggest() async {
      final dishes = await (db.select(db.dishes)..where((t) => t.deleted.equals(false) & t.mealType.equals('dinner'))).get();
      final picked = pickHouseSet(
        dishes: [
          for (final d in dishes)
            if (isAssembly(d)) HouseDish(d.id, [for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson)) r.componentId]),
        ],
        sauceIds: {for (final c in comps) if (houseSauceRoles.contains(c.role)) c.id},
        extraIds: {for (final c in comps) if (houseExtraRoles.contains(c.role)) c.id},
      );
      await writeHouseSet(db, week, picked);
    }

    Future<void> add() async {
      final chosen = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => ListView(padding: const EdgeInsets.only(bottom: AppSpace.l), children: [
          for (final c in eligible.where((c) => !set.contains(c.id)))
            ListTile(
              minTileHeight: 56,
              title: Text(name(c)),
              subtitle: Text(tlabelRole(ctx, c.role)),
              onTap: () => popOnce(ctx, c.id),
            ),
        ]),
      );
      if (chosen != null) await writeHouseSet(db, week, [...set, chosen]);
    }

    final sauceIds = [for (final id in set) if (byId[id] != null && !isSpiceBlend(byId[id]!)) id];
    final spiceIds = [for (final id in set) if (byId[id] != null && isSpiceBlend(byId[id]!)) id];
    Widget chip(String id) => InputChip(
          label: Text(name(byId[id]!)),
          tooltip: context.tr('Tap to remove', 'اضغط للإزالة'),
          onPressed: () => writeHouseSet(db, week, [for (final x in set) if (x != id) x]),
          onDeleted: () => writeHouseSet(db, week, [for (final x in set) if (x != id) x]),
        );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('This week\'s house sauces', 'صوصات الأسبوع'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final id in sauceIds) chip(id),
          ActionChip(avatar: const Icon(Icons.add, size: 18), label: Text(context.tr('Add', 'ضيف')), onPressed: add),
          ActionChip(avatar: const Icon(Icons.auto_awesome, size: 18), label: Text(context.tr('Suggest', 'اقترح')), onPressed: suggest),
        ]),
        if (spiceIds.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(context.tr('Spice blends', 'خلطات البهارات'), style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [for (final id in spiceIds) chip(id)]),
        ],
      ]),
    );
  }
}

String tlabelRole(BuildContext c, String role) => switch (role) {
      'sauce' => c.tr('Sauce', 'صوص'),
      'dressing' => c.tr('Dressing', 'دريسنج'),
      'pickle' => c.tr('Pickle', 'مخلل'),
      'rub' => c.tr('Spice blend', 'خلطة بهارات'),
      _ => tlabel(c, role),
    };

/// Flags for the week's breakfasts: egg on her plate, him-only dish in the shared slot.
class BreakfastFlagsRow extends ConsumerWidget {
  final List<PlanEntry> entries;
  final Map<String, Dish> dishById;
  const BreakfastFlagsRow({super.key, required this.entries, required this.dishById});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final limit = (ref.watch(settingProvider(herEggsKey)).value ?? 'limit') == 'limit';
    final planned = <Dish>{
      for (final e in entries)
        if (e.slot == 'breakfast' && e.status != 'skipped' && e.dishId != null && dishById[e.dishId] != null) dishById[e.dishId]!,
    };
    final flags = breakfastFlags(planned, limitEggs: limit);
    if (flags.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final f in flags)
          Row(children: [
            const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.saffron),
            const SizedBox(width: 6),
            Expanded(
              child: Text(f.startsWith('egg:')
                  ? context.tr('${f.substring(4)} has egg and ${personLabelById(context, 'her')} limits eggs.', '${f.substring(4)} فيه بيض و${personLabelById(context, 'her')} بتقلل البيض.')
                  : context.tr('${f.substring(8)} is for ${personLabelById(context, 'him')} only, not a shared breakfast.', '${f.substring(8)} لـ${personLabelById(context, 'him')} بس، مش فطار مشترك.')),
            ),
          ]),
      ]),
    );
  }
}
