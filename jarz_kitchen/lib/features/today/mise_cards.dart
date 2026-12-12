// Today cards of the weekly mise en place: use-first stock, mid-week prep, night-before breakfast
// steps and breakfast feedback.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../planner/plan_repository.dart';
import '../planner/rules/breakfast_rules.dart';
import '../prep/at_thaw_repo.dart';
import '../prep/prep_list.dart';
import '../prep/prep_repository.dart';
import '../prep/prep_stock.dart';
import '../track/track_repository.dart';
import '../track/track_widgets.dart';
import 'today_repository.dart';

/// Prepped jars that must be used within two days.
class UseFirstCard extends ConsumerWidget {
  const UseFirstCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[];
    final due = useFirstBatches(all, DateTime.now());
    if (due.isEmpty) return const SizedBox.shrink();
    final df = DateFormat('EEE d', Localizations.localeOf(context).toLanguageTag());
    return SectionCard(
      title: context.tr('Use first', 'استخدم الأول'),
      icon: Icons.hourglass_top,
      accent: AppColors.saffron,
      onTap: () => context.push('/prep-fridge'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final b in due.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(context.tr('${b.name}: ${b.qtyLeft.round()} ${b.unit} left, use by ${df.format(b.useBy)}',
                '${b.name}: فاضل ${b.qtyLeft.round()} ${b.unit}، قبل ${df.format(b.useBy)}')),
          ),
      ]),
    );
  }
}

/// Batches planned for the mid-week session of the current prep week (null off the mid-week day).
final midweekTonightProvider = FutureProvider<List<PlannedBatch>>((ref) async {
  final db = ref.watch(dbProvider);
  final week = prepWeekStart(today());
  ref.watch(weekEntriesProvider(week));
  ref.watch(prepBatchesProvider);
  final repo = PrepRepository(db);
  final idx = await repo.midweekIndex();
  if (dayIndexOfWeekday(today().weekday) != idx) return const [];
  return (await repo.computePrepList(week, ignoreOwnWeekBatches: false)).forSession('midweek');
});

/// Marinades planned for the mid-week day that are mixed on the cook day (no prep task for them).
final midweekAtThawProvider = FutureProvider<List<PlannedBatch>>((ref) async {
  final db = ref.watch(dbProvider);
  final week = prepWeekStart(today());
  ref.watch(weekEntriesProvider(week));
  final repo = PrepRepository(db);
  final idx = await repo.midweekIndex();
  if (dayIndexOfWeekday(today().weekday) != idx) return const [];
  return (await repo.computePrepList(week, ignoreOwnWeekBatches: false)).atThawFor('midweek');
});

class MidweekPrepCard extends ConsumerWidget {
  const MidweekPrepCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batches = ref.watch(midweekTonightProvider).value ?? const <PlannedBatch>[];
    final atThaw = ref.watch(midweekAtThawProvider).value ?? const <PlannedBatch>[];
    if (batches.isEmpty && atThaw.isEmpty) return const SizedBox.shrink();
    final mins = batches.fold<int>(0, (m, b) => m + b.activeMin);
    String nm(PlannedBatch b) => context.isArabic && (b.nameAr ?? '').isNotEmpty ? b.nameAr! : b.name;
    return SectionCard(
      title: context.tr('Mid-week prep tonight', 'تحضير منتصف الأسبوع الليلة'),
      icon: Icons.soup_kitchen_outlined,
      accent: AppColors.ember,
      onTap: () => context.push('/prep'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (batches.isNotEmpty) ...[
          Text(context.tr('${batches.length} to make, about $mins min active', '${batches.length} للتحضير، حوالي $mins دقيقة شغل')),
          const SizedBox(height: 4),
          Text(batches.map(nm).join(context.tr(', ', '، '))),
        ],
        if (atThaw.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(context.tr('Not a prep job, mixed on the cook day as the protein thaws: ${atThaw.map(nm).join(', ')}.',
              'مش شغل تحضير، بتتخلط يوم الطبخ وقت فك البروتين: ${atThaw.map(nm).join('، ')}.')),
        ],
        const SizedBox(height: AppSpace.s),
        FilledButton.tonal(onPressed: () => context.push('/prep'), child: Text(context.tr('Open the session', 'افتح الجلسة'))),
      ]),
    );
  }
}

/// Dinners whose marinade is mixed on the cook day: shown the evening before and on the morning of.
final atThawNotesProvider = FutureProvider<List<({String dish, String text})>>((ref) async {
  final db = ref.watch(dbProvider);
  final now = DateTime.now();
  final day = now.hour >= 17 ? today().add(const Duration(days: 1)) : (now.hour < 15 ? today() : null);
  if (day == null) return const [];
  final entries = ref.watch(planDayProvider(day)).value ?? const <PlanEntry>[];
  final out = <({String dish, String text})>[];
  for (final e in entries) {
    if (e.slot != 'dinner' || e.dishId == null || e.status == 'skipped' || e.status == 'eaten_out' || e.status == 'cooked') continue;
    final d = await (db.select(db.dishes)..where((t) => t.id.equals(e.dishId!))).getSingleOrNull();
    if (d == null) continue;
    final text = await atThawNoteFor(db, d, e.day);
    if (text != null) out.add((dish: d.name, text: text));
  }
  return out;
});

class AtThawCard extends ConsumerWidget {
  const AtThawCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(atThawNotesProvider).value ?? const [];
    if (notes.isEmpty) return const SizedBox.shrink();
    final evening = DateTime.now().hour >= 17;
    return SectionCard(
      title: evening ? context.tr('Tonight, for tomorrow\'s marinade', 'الليلة، لتتبيلة بكره') : context.tr('Marinade for tonight', 'تتبيلة النهارده'),
      icon: Icons.ac_unit,
      accent: AppColors.him,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${n.dish}: ${n.text}', style: const TextStyle(fontSize: 17)),
          ),
      ]),
    );
  }
}

/// Evening reminder: tonight's set-up for tomorrow's breakfast (e.g. burritos to the fridge).
class NightBeforeCard extends ConsumerWidget {
  const NightBeforeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (DateTime.now().hour < 17) return const SizedBox.shrink();
    final tomorrow = today().add(const Duration(days: 1));
    final entries = ref.watch(planDayProvider(tomorrow)).value ?? const <PlanEntry>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final steps = <BiText>[];
    for (final e in entries) {
      if (e.slot != 'breakfast' || e.dishId == null || e.status == 'skipped') continue;
      final d = dishes[e.dishId];
      if (d != null) steps.addAll(ServiceCard.parse(d.serviceJson).nightBefore);
    }
    if (steps.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: context.tr('Tonight, for tomorrow\'s breakfast', 'الليلة، لفطار بكره'),
      icon: Icons.nights_stay_outlined,
      accent: AppColors.him,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final s in steps) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(s.of(context.isArabic), style: const TextStyle(fontSize: 17))),
      ]),
    );
  }
}

/// Feedback on today's breakfast: again / ok / no / too weird. Feeds the novelty budget.
class BreakfastFeedbackCard extends ConsumerWidget {
  final String person;
  const BreakfastFeedbackCard({super.key, required this.person});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(planDayProvider(today())).value ?? const <PlanEntry>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final ratings = ref.watch(ratingsProvider).value ?? const <Rating>[];
    final e = entries.where((x) => x.slot == 'breakfast' && x.dishId != null && x.status != 'skipped' && x.status != 'eaten_out').firstOrNull;
    final dish = e == null ? null : dishes[e.dishId];
    if (e == null || dish == null || !isBreakfastV2(dish)) return const SizedBox.shrink();
    final mine = ratings.where((r) => r.person == person && r.dishId == dish.id && dateOnly(r.day) == today()).firstOrNull;
    final db = ref.read(dbProvider);
    String label(String v) => switch (v) {
          'again' => context.tr('Again', 'تاني'),
          'ok' => context.tr('OK', 'عادي'),
          'no' => context.tr('No', 'لا'),
          _ => context.tr('Too weird', 'غريب'),
        };
    const icons = {'again': '👍', 'ok': '👌', 'no': '👎', 'weird': '🤨'};
    return SectionCard(
      title: context.tr('How was breakfast?', 'الفطار كان إزاي؟'),
      icon: Icons.free_breakfast_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.isArabic && (dish.nameAr ?? '').isNotEmpty ? dish.nameAr! : dish.name, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpace.s),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final v in breakfastVerdicts)
            ChoiceChip(
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Text('${icons[v]} ${label(v)}', style: const TextStyle(fontSize: 16)),
              selected: mine?.verdict == v,
              onSelected: (_) => saveRating(db, dish.id, person, v),
            ),
        ]),
      ]),
    );
  }
}
