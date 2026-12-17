// Service info on Today: the dinner's her-plate line, fridge checklist, finish lines and steps, and
// the breakfast rows with their appliance/minutes subtitle and bottom sheet.
import '../planner/rules/household_rules.dart' show weeknightTargetActiveMin;
import '../../core/service_card_of.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/settings_repo.dart' show getSetting, setSetting;
import '../../core/serial_queue.dart';
import '../../core/widgets/tap_guard.dart';
import '../library/library_repository.dart' show componentsProvider, ingredientNamesArProvider;
import '../prep/prep_list.dart' show MiseComponent;
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../cook/doneness.dart';
import '../freezer/freezer_logic.dart' show frozenBagForDinner, stillFrozenNote;
import '../freezer/freezer_repository.dart' show freezerBagsProvider;
import '../cook/cook_repository.dart' show needQtyByComponent;
import '../cook/from_fridge.dart';
import '../cook/service_widgets.dart';
import '../planner/rules/breakfast_rules.dart' show isHimOnly;
import '../prep/prep_repository.dart' show scheduledBatchDaysProvider;
import '../prep/prep_stock.dart' show prepBatchesProvider, stockForPull, stockLeftFor;
import '../track/track_repository.dart' show dayKey, settingProvider;
import '../track/track_widgets.dart' show dishTitle;

/// Settings key of the fridge checklist ticks: shared with the household (the prefix is in
/// `isSharedSettingKey`), one per day and dish.
String pullTicksKey(DateTime day, String dishId) => 'cook.pullTicks.${dayKey(day)}.$dishId';

final _tickQueue = SerialQueue();

/// Flips one pull tick. Reads the stored set inside a queue, so two quick ticks both persist
/// (the old code wrote back the set it had captured at build time).
Future<void> setPullTick(AppDatabase db, String key, int i, bool on) => _tickQueue.run(() async {
      final next = decodeTicks(await getSetting(db, key));
      on ? next.add(i) : next.remove(i);
      await setSetting(db, key, jsonEncode(next.toList()..sort()));
    });

Set<int> decodeTicks(String? raw) {
  if (raw == null || raw.isEmpty) return <int>{};
  try {
    final v = jsonDecode(raw);
    return v is List ? {for (final x in v) if (x is int) x} : <int>{};
  } catch (_) {
    return <int>{};
  }
}

/// The lines of the "Her plate" card: the service card's note and her doneness temperature.
List<String> herPlateLines(BuildContext c, Dish dish, ServiceCard card) {
  final note = serviceText(c, card.herNote ?? '', card.herNoteAr).trim();
  final d = donenessFor(dish);
  final lines = <String>[
    if (note.isNotEmpty) note,
    if (d != null && !(note.isNotEmpty && note.contains('${d.herTempC}'))) d.textFor(arabic: c.isArabic),
  ];
  return lines;
}

/// Everything under the who-does-what lines of tonight's dinner. Never renders an empty header.
class DinnerServiceSection extends ConsumerWidget {
  final Dish dish;
  final DateTime day;
  const DinnerServiceSection({super.key, required this.dish, required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = serviceCardOf(dish, cookDay: day, namesAr: ref.watch(ingredientNamesArProvider));
    final ar = context.isArabic;
    final her = herPlateLines(context, dish, card);
    final key = pullTicksKey(day, dish.id);
    final ticks = decodeTicks(ref.watch(settingProvider(key)).value);
    final finish = [for (final f in card.finish) f.of(ar)].where((s) => s.trim().isNotEmpty).toList();
    final stock = ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[];
    final frozenBag = frozenBagForDinner(ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[], dish.id, day);
    // Same stock lookup as the checklist below: a make-step of an in-stock component reads "from the fridge".
    final needQty = needQtyByComponent(dish);
    final fire = fireWithStock(card, (id) => stockForPull(stock, id, day, needQty: needQty[id]) != null);

    Future<void> toggle(int i, bool on) => setPullTick(ref.read(dbProvider), key, i, on);
    final scheduled = ref.watch(scheduledBatchDaysProvider(day)).value ?? const <String, DateTime>{};
    final components = {for (final c in ref.watch(componentsProvider).value ?? const <Component>[]) c.id: MiseComponent.fromRow(c)};

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (her.isNotEmpty) HerPlateNote(lines: her, fontSize: 16, margin: const EdgeInsets.only(top: AppSpace.m)),
      if (frozenBag != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.m),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.ac_unit, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(stillFrozenNote(arabic: ar), key: const Key('still-frozen-note'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          ]),
        ),
      if (card.pull.isNotEmpty) ...[
        // R6-U4: a bag that is still frozen is not "from the fridge"
        ServiceHeading(
            text: frozenBag != null ? context.tr('Pull list', 'قائمة السحب') : context.tr('From the fridge', 'من التلاجة'),
            icon: Icons.kitchen_outlined,
            compact: true),
        for (var i = 0; i < card.pull.length; i++)
          Builder(builder: (context) {
            final item = card.pull[i];
            final id = item.componentId;
            final need = pullNeedFor(item: item, dish: dish, components: components, cookDay: day, plannedOnCookDay: true, scheduledOn: id == null ? null : scheduled[id]);
            if (need == PullNeed.inBag) return const SizedBox.shrink(); // the marinade is on the protein already (R3-U9)
            final line = pullStockLine(context, item, id == null ? null : stockForPull(stock, id, day, needQty: needQty[id]), need: need, needQty: id == null ? null : needQty[id], totalLeft: id == null ? null : stockLeftFor(stock, id, day), plannedOn: id == null ? null : scheduled[id]);
            return PullTile(
              text: serviceText(context, item.text, item.textAr),
              done: ticks.contains(i),
              onChanged: (v) => toggle(i, v),
              fontSize: 16,
              subtitle: line?.text,
              subtitleColor: line != null && line.missing ? AppColors.chili : null,
            );
          }),
      ],
      if (finish.isNotEmpty) ...[
        ServiceHeading(text: context.tr('Finish', 'اللمسة الأخيرة'), icon: Icons.auto_awesome, compact: true),
        FinishList(lines: finish, fontSize: 16),
      ],
      if (fire.isNotEmpty)
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsetsDirectional.only(bottom: AppSpace.s),
            leading: const Icon(Icons.local_fire_department, color: AppColors.ember),
            title: Text(context.tr('Steps (${fire.length})', 'الخطوات (${fire.length})'), style: Theme.of(context).textTheme.titleMedium),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final f in fire) FireStepTile(step: f, compact: true)],
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ breakfast

/// "Air fryer · 9 min", "Grab · 0 min": appliance (or mode) plus hands-off or active minutes.
String? breakfastSubtitle(BuildContext c, ServiceCard card) {
  final hasAppliance = (card.appliance ?? '').isNotEmpty && card.appliance != 'none';
  final hasMode = (card.mode ?? '').isNotEmpty;
  if (!hasAppliance && !hasMode) return null;
  final label = hasAppliance
      ? serviceApplianceLabel(c, card.appliance!)
      : switch (card.mode) {
          'grab' => c.tr('Grab', 'خد وامشي'),
          'set_and_forget' => c.tr('Set and forget', 'شغّل وسيبه'),
          _ => c.tr('Cook fresh', 'طازة'),
        };
  final min = card.waitMin ?? card.activeMin ?? 0;
  return '$label · ${c.tr('$min min', '$min د')}';
}

/// One breakfast row on Today: opens the sheet when the dish has a service card, else the dish page.
class BreakfastRow extends StatelessWidget {
  final String slotLabel;
  final Dish dish;
  const BreakfastRow({super.key, required this.slotLabel, required this.dish});

  @override
  Widget build(BuildContext context) {
    final card = serviceCardOf(dish);
    final sub = breakfastSubtitle(context, card);
    return InkWell(
      onTap: () => card.isEmpty ? context.push('/library/dish/${dish.id}') : showBreakfastSheet(context, dish),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          ConstrainedBox(constraints: const BoxConstraints(minWidth: 64, maxWidth: 120), child: Text(slotLabel, style: const TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(width: 8),
          if (sub != null) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: Icon(serviceApplianceIcon(card.appliance), size: 20, color: AppColors.ember)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(dishTitle(context, dish)),
                if (sub != null) Text(sub, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
          const Icon(Icons.chevron_right, size: 20).mirrorIfRtl(context),
        ]),
      ),
    );
  }
}

extension on Widget {
  Widget mirrorIfRtl(BuildContext c) => Directionality.of(c) == TextDirection.rtl ? Transform.flip(flipX: true, child: this) : this;
}

Future<void> showBreakfastSheet(BuildContext context, Dish dish) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _BreakfastSheet(dish: dish, outer: context),
    );

class _BreakfastSheet extends StatelessWidget {
  final Dish dish;
  final BuildContext outer;
  const _BreakfastSheet({required this.dish, required this.outer});

  @override
  Widget build(BuildContext context) {
    final card = serviceCardOf(dish);
    final ar = context.isArabic;
    final hasAppliance = (card.appliance ?? '').isNotEmpty && card.appliance != 'none';
    final finish = [for (final f in card.finish) f.of(ar)].where((s) => s.trim().isNotEmpty).toList();
    final hp = card.himPlate;
    final himExtra = hp == null
        ? null
        : ((ar ? hp.extraAr : hp.extra) ?? '').trim().isNotEmpty
            ? (ar ? hp.extraAr! : hp.extra!)
            : context.tr('+ 2 boiled eggs, double salad', '+ بيضتين مسلوقين وسلطة دبل');
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(padding: const EdgeInsets.fromLTRB(AppSpace.m, 0, AppSpace.m, AppSpace.m), shrinkWrap: true, children: [
          Text(dishTitle(context, dish), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.s),
          Wrap(spacing: 8, runSpacing: 4, children: [
            if ((card.mode ?? '').isNotEmpty) Chip(label: Text(serviceModeLabel(context, card.mode!))),
            if (hasAppliance) Chip(avatar: Icon(serviceApplianceIcon(card.appliance), size: 18), label: Text(serviceApplianceLabel(context, card.appliance!))),
            if (card.activeMin != null) Chip(
              avatar: Icon(Icons.timer_outlined, size: 18, color: card.activeMin! <= weeknightTargetActiveMin ? AppColors.herb : null),
              label: Text(card.activeMin! <= weeknightTargetActiveMin
                  ? context.tr('≤10 min · ${card.activeMin} min active', '≤10 د · ${card.activeMin} د شغل فعلي')
                  : context.tr('${card.activeMin} min active', '${card.activeMin} د شغل فعلي')),
              side: card.activeMin! <= weeknightTargetActiveMin ? const BorderSide(color: AppColors.herb) : null),
            if (card.waitMin != null) Chip(avatar: const Icon(Icons.hourglass_bottom, size: 18), label: Text(context.tr('${card.waitMin} min hands-off', '${card.waitMin} د من غير تدخل'))),
            if (isHimOnly(dish)) Chip(avatar: const Icon(Icons.person, size: 18, color: AppColors.him), label: Text(context.tr('Him only', 'له بس'))),
          ]),
          if (card.fire.isNotEmpty) ...[
            ServiceHeading(text: context.tr('Steps', 'الخطوات'), icon: Icons.local_fire_department, compact: true),
            for (final f in card.fire) FireStepTile(step: f, compact: true),
          ],
          if (finish.isNotEmpty) ...[
            ServiceHeading(text: context.tr('Finish', 'اللمسة الأخيرة'), icon: Icons.auto_awesome, compact: true),
            FinishList(lines: finish, fontSize: 16),
          ],
          if (himExtra != null) ...[
            ServiceHeading(text: context.tr('His plate', 'طبقه'), icon: Icons.person, compact: true),
            ServiceBullet(himExtra, fontSize: 16),
          ],
          const SizedBox(height: AppSpace.m),
          SizedBox(
            height: 52,
            child: FilledButton.tonalIcon(
              onPressed: () {
                // A second tap on the closing sheet must not push the recipe twice.
                if (ModalRoute.of(context)?.isCurrent != true) return;
                popOnce(context);
                outer.push('/library/dish/${dish.id}');
              },
              icon: const Icon(Icons.menu_book_outlined),
              label: Text(context.tr('Open recipe', 'افتح الوصفة'), style: const TextStyle(fontSize: 17)),
            ),
          ),
        ]),
      ),
    );
  }
}
