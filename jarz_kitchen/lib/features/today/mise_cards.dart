// Today cards of the weekly mise en place: use-first stock, mid-week prep, night-before breakfast
// steps and breakfast feedback.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../planner/rules/breakfast_rules.dart';
import '../../core/clock.dart';
import '../../core/l10n/fmt.dart';
import '../library/library_repository.dart' show componentsProvider;
import '../prep/at_thaw.dart' show AtThawItem, atThawItemsProvider;
import '../freezer/freezer_logic.dart' show hasBagFor, planThawWave, ThawWavePlan;
import '../freezer/freezer_repository.dart' show cookedDishIdsProvider, freezerBagsProvider, freezerRepoProvider;
import '../prep/prep_constants.dart';
import '../prep/prep_list.dart' show FitNote;
import '../prep/prep_repository.dart' hide upcomingDinnersProvider;
import '../prep/prep_summary.dart';
import '../prep/prep_stock.dart';
import '../track/track_repository.dart';
import '../track/track_widgets.dart';
import 'today_logic.dart';
import 'today_repository.dart';

/// Prepped jars that must be used within two days.
class UseFirstCard extends ConsumerWidget {
  const UseFirstCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[];
    final now = ref.watch(clockProvider);
    // R8-U6: a marinade or rub jar that no planned dinner uses any more (its dish left the plan) is not "use first".
    final upcoming = ref.watch(upcomingDinnersProvider(dateOnly(now))).value;
    final dishMap = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final comps = ref.watch(componentsProvider).value ?? const <Component>[];
    final wanted = <String>{
      for (final e in upcoming ?? const <(String?, DateTime)>[])
        for (final r in decodeList(dishMap[e.$1]?.componentsJson ?? '[]', DishComponentRef.fromJson)) r.componentId,
    };
    final roleOf = {for (final c in comps) c.id: c.role};
    final due = [
      for (final b in useFirstBatches(all, now))
        if (upcoming == null || wanted.contains(b.componentId) || !const {'marinade', 'rub'}.contains(roleOf[b.componentId])) b
    ];
    final cn = ref.watch(componentNamesProvider);
    String nm(PrepBatch b) => jarName(b, cn.en, cn.ar, context.isArabic);
    if (due.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: context.tr('Use first', 'استخدم الأول'),
      icon: Icons.hourglass_top,
      accent: AppColors.saffron,
      onTap: () => context.push('/prep-fridge'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final b in due.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(context.tr('${b.name}: ${b.qtyLeft.round()} ${b.unit} left, use by ${fmtDate(context, 'EEE d', b.useBy)}',
                '${nm(b)}: فاضل ${fmtQty(context, b.qtyLeft.round(), b.unit)}، قبل ${fmtDate(context, 'EEE d', b.useBy)}')),
          ),
      ]),
    );
  }
}

/// "N to make, about X min hands-on, done by HH:MM" (or "about X min" when waiting is short): the
/// one wording every screen uses for a prep session, from the shared [PrepSummary].
String prepSummaryText(BuildContext context, PrepSummary s, {required String nounEn, required String nounAr}) {
  final min = s.longerThanHands
      ? context.tr('about ${s.handsMin} min hands-on${s.doneBy == null ? '' : ', done by ${fmtTime(context, s.doneBy!)}'}', 'حوالي ${s.handsMin} دقيقة شغل${s.doneBy == null ? '' : '، تخلص ${fmtTime(context, s.doneBy!)}'}')
      : context.tr('about ${s.handsMin} min', 'حوالي ${s.handsMin} دقيقة');
  return context.tr('${s.taskCount} $nounEn, $min', '${s.taskCount} $nounAr، $min');
}

/// The Prep route for the session of the week of [week] (`/prep?week=2026-12-18`).
String prepRouteFor(DateTime week) => '/prep?week=${week.year}-${week.month.toString().padLeft(2, '0')}-${week.day.toString().padLeft(2, '0')}';

/// Whether Today shows the mid-week prep card (R3-B1). On the mid-week day itself: when the session has jobs.
/// Later in the week (every session past): only as "catch-up", and only when a session left work undone
/// and a planned dinner is still ahead; a normal week (Friday and Tuesday done) shows nothing.
bool showMidweekPrepCard({required bool onMidweekDay, required bool lateWindow, required PrepSummary? sum, required bool dinnersAhead}) {
  if (sum == null || sum.isEmpty || sum.past) return false;
  // R6-U3: the same count as Friday's card and the Prep header: nothing left to do, no card.
  if (sum.doneCount >= sum.taskCount) return false;
  if (onMidweekDay) return true;
  return lateWindow && dinnersAhead;
}

class MidweekPrepCard extends ConsumerWidget {
  const MidweekPrepCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final week = prepWeekStart(today);
    final idx = ref.watch(midweekIndexProvider);
    // Only on the mid-week sauce day itself.
    final catchUp = isCatchUpSession(week, 'midweek', idx, today);
    final onDay = sessionDayOf(week, 'midweek', idx) == today;
    if (!onDay && !catchUp) return const SizedBox.shrink();
    final sum = ref.watch(prepSummaryProvider((fridayOfWeek: week, kind: 'midweek'))).value;
    final ahead = ref.watch(catchUpDinnersAheadProvider(week)).value ?? false;
    if (!showMidweekPrepCard(onMidweekDay: onDay, lateWindow: catchUp, sum: sum, dinnersAhead: ahead)) return const SizedBox.shrink();
    if (sum == null) return const SizedBox.shrink();
    final over = sum.handsMin > midweekHandsCapMin;
    // R4-U2: open the week this card counts (on Thursday the Prep screen would otherwise open next week)
    final prepRoute = prepRouteFor(week);
    return SectionCard(
      title: catchUp ? context.tr('Prep catch-up today', 'تحضير تعويضي النهارده') : context.tr('Mid-week prep tonight', 'تحضير منتصف الأسبوع الليلة'),
      icon: Icons.soup_kitchen_outlined,
      accent: AppColors.ember,
      onTap: () => context.push(prepRoute),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(prepSummaryText(context, sum, nounEn: 'to make', nounAr: 'للتحضير') +
            (sum.startAt == null ? '' : context.tr(' Starts ${fmtTime(context, sum.startAt!)}.', ' بيبدأ ${fmtTime(context, sum.startAt!)}.'))),
        if (over) ...[
          const SizedBox(height: 4),
          Text(context.tr('More than the usual $midweekHandsCapMin min tonight; the Prep screen names the jobs.', 'أكتر من $midweekHandsCapMin دقيقة المعتادة الليلة؛ شاشة التحضير بتسمّي الشغل.')),
        ],
        const SizedBox(height: AppSpace.s),
        FilledButton.tonal(onPressed: () => context.push(prepRoute), child: Text(context.tr('Open the session', 'افتح الجلسة'))),
      ]),
    );
  }
}

class AtThawCard extends ConsumerWidget {
  const AtThawCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final today = ref.watch(todayProvider);
    final days = atThawCardDays(now);
    final ar = context.isArabic;
    List<({String dish, String text})> notes(DateTime d, {bool nightBefore = false}) {
      // An acid that goes on 2-4 h before cooking is a cook-day job: never listed the night before.
      final items = [for (final i in ref.watch(atThawItemsProvider(d)).value ?? const <AtThawItem>[]) if (!(nightBefore && i.onCookDay)) i];
      final entries = ref.watch(planDayProvider(d)).value ?? const <PlanEntry>[];
      final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
      final done = {for (final e in entries) if (e.slot == 'dinner' && e.status != 'planned') e.dishId};
      final bags = ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[];
      return [
        for (final i in items)
          // The night before, only a protein that exists: a dinner with no bag (bought on Friday) has nothing to marinate.
          if (!done.contains(i.dishId) && dishes[i.dishId] != null && (!nightBefore || hasBagFor(bags, i.dishId, d)))
            (dish: dishTitle(context, dishes[i.dishId]!), text: i.text(ar)),
      ];
    }

    final todayNotes = days.showToday ? notes(today) : const <({String dish, String text})>[];
    final tomorrowNotes = days.showTomorrow ? notes(addDays(today, 1), nightBefore: true) : const <({String dish, String text})>[];
    if (todayNotes.isEmpty && tomorrowNotes.isEmpty) return const SizedBox.shrink();
    Widget section(String title, List<({String dish, String text})> list) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          for (final n in list)
            Padding(padding: const EdgeInsets.only(top: 4, bottom: 4), child: Text('${n.dish}: ${n.text}', style: const TextStyle(fontSize: 17))),
        ]);
    return SectionCard(
      title: context.tr('At thaw', 'وقت الفك'),
      icon: Icons.ac_unit,
      accent: AppColors.him,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (todayNotes.isNotEmpty) section(context.tr('Marinade for tonight', 'تتبيلة النهارده'), todayNotes),
        if (todayNotes.isNotEmpty && tomorrowNotes.isNotEmpty) const SizedBox(height: AppSpace.s),
        if (tomorrowNotes.isNotEmpty) section(context.tr('Tonight, for tomorrow\'s marinade', 'الليلة، لتتبيلة بكره'), tomorrowNotes),
      ]),
    );
  }
}

/// The thaw wave due tonight: the bags of the next 2-3 days that are safe to move from the freezer to the fridge now
/// (raw seafood and chicken that would outlive their thawed shelf life wait for the night before). Shown from the
/// evening, only when a wave of more than one bag is due (a single bag for tomorrow is the "move it" card's job).
bool thawWaveDue(ThawWavePlan plan, DateTime today) =>
    plan.moveNow.length > 1 || plan.moveNow.any((b) => b.cookDay != null && dateOnly(b.cookDay!).difference(dateOnly(today)).inDays > 1);

class ThawWaveCard extends ConsumerWidget {
  const ThawWaveCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(clockProvider).hour < eveningHour) return const SizedBox.shrink();
    final today = ref.watch(todayProvider);
    final bags = ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[];
    final plan = planThawWave(bags, today, cookedDishIds: ref.watch(cookedDishIdsProvider).value ?? const {});
    if (!thawWaveDue(plan, today)) return const SizedBox.shrink();
    String day(DateTime d) => fmtDate(context, 'EEE', d);
    String name(FreezerBag b) => '${(b.treatment ?? '').isNotEmpty ? b.treatment! : b.label} (${day(b.cookDay!)})';
    return SectionCard(
      title: context.tr('Thaw wave tonight', 'موجة الفك الليلة'),
      icon: Icons.ac_unit,
      accent: AppColors.him,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('Move to the fridge now: ${plan.moveNow.map(name).join(', ')}.', 'انقل للتلاجة دلوقتي: ${plan.moveNow.map(name).join('، ')}.'),
            style: const TextStyle(fontSize: 17)),
        if (plan.holdForNightBefore.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(context.tr('Keep frozen until the night before: ${plan.holdForNightBefore.map(name).join(', ')}.',
              'سيبهم مجمّدين لحد الليلة اللي قبل: ${plan.holdForNightBefore.map(name).join('، ')}.')),
        ],
        const SizedBox(height: AppSpace.s),
        FilledButton.tonal(
          key: const Key('thaw-wave-move'),
          onPressed: () => ref.read(freezerRepoProvider).moveWaveToFridge([for (final b in plan.moveNow) b.id], now: today),
          child: Text(context.tr('Move them to the fridge', 'انقلهم للتلاجة')),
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
    if (ref.watch(clockProvider).hour < eveningHour) return const SizedBox.shrink();
    final tomorrow = addDays(ref.watch(todayProvider), 1);
    final entries = ref.watch(planDayProvider(tomorrow)).value ?? const <PlanEntry>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final bags = ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[];
    final batches = ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[];
    final steps = <BiText>[];
    for (final e in entries) {
      if (e.slot != 'breakfast' || e.dishId == null || e.status == 'skipped') continue;
      final d = dishes[e.dishId];
      if (d == null) continue;
      final compIds = {for (final r in decodeList(d.componentsJson, DishComponentRef.fromJson)) r.componentId};
      final stocked = bags.any((b) => b.dishId == d.id && b.status == 'frozen' && !b.deleted) || batches.any((b) => compIds.contains(b.componentId) && b.qtyLeft > 0 && b.location == 'freezer' && b.status == 'active'); // R4-U4: only something that is really in the freezer
      final eggs = ref.watch(boiledEggsMadeProvider(tomorrow)).value ?? false;
      steps.addAll([
        for (final s in nightBeforeSteps(ServiceCard.parse(d.serviceJson).nightBefore, hasFrozenStock: stocked))
          // "Peel 2 boiled eggs" only when eggs were actually boiled (R2-U3).
          if (eggs || !RegExp(r'boiled egg|بيض مسلوق', caseSensitive: false).hasMatch('${s.text} ${s.textAr ?? ''}')) s,
      ]);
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

/// R3-U6: tonight's soak for tomorrow's prep session ("Thursday night: soak 400 g dried fava beans"), from the evening on.
final soakTonightProvider = FutureProvider.autoDispose.family<List<FitNote>, DateTime>((ref, night) async {
  ref.watch(prepPlanTickProvider(prepWeekStart(addDays(night, 1))));
  return PrepRepository(ref.watch(dbProvider)).soakNotesForNight(night);
});

class SoakTonightCard extends ConsumerWidget {
  const SoakTonightCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(clockProvider).hour < eveningHour) return const SizedBox.shrink();
    final notes = ref.watch(soakTonightProvider(ref.watch(todayProvider))).value ?? const <FitNote>[];
    if (notes.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: context.tr('Tonight, for tomorrow\'s prep', 'الليلة، لتحضير بكره'),
      icon: Icons.water_drop_outlined,
      accent: AppColors.him,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${context.isArabic && (n.nameAr ?? '').isNotEmpty ? n.nameAr! : n.name} (${n.minutes} ${context.tr('min', 'د')})',
                key: const Key('soak-tonight'), style: const TextStyle(fontSize: 17)),
          ),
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
    final today = ref.watch(todayProvider);
    // The question belongs to the morning: at 21:00 "How was breakfast?" is stale.
    if (ref.watch(clockProvider).hour >= breakfastFeedbackUntilHour) return const SizedBox.shrink();
    final entries = ref.watch(planDayProvider(today)).value ?? const <PlanEntry>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final ratings = ref.watch(ratingsProvider).value ?? const <Rating>[];
    final e = entries.where((x) => x.slot == 'breakfast' && x.dishId != null && x.status != 'skipped' && x.status != 'eaten_out').firstOrNull;
    final dish = e == null ? null : dishes[e.dishId];
    if (e == null || dish == null || !isBreakfastV2(dish)) return const SizedBox.shrink();
    final mine = ratings.where((r) => r.person == person && r.dishId == dish.id && dateOnly(r.day) == today).firstOrNull;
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
