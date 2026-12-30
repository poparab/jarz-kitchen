// Today: the home screen. One glance = what to cook, what to move, what to log.
import '../../core/l10n/person_names.dart' show personLabelById;
import '../../core/widgets/snack_on_navigation.dart' show showUndoSnackBar;
import '../freezer/freezer_logic.dart' show atThawBody, bagConflictText, bagExpiredOutsideFreezer, bagUseByBeforeDinner, bagsToDeal, rawSeafoodAction, RawSeafoodAction, tomorrowBagConflict, tomorrowProteinNote;
import '../freezer/freezer_repository.dart' show bagArabicProvider, freezerBagsProvider, freezerRepoProvider;
import '../freezer/thaw_move.dart' show moveBagToFridge;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/media/media.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../../core/widgets/person_chip.dart';
import '../../core/sync/backend.dart';
import '../../core/sync/sync_warning_card.dart';
import '../auth/sign_in_panel.dart';
import '../coach/sprint.dart' show sprintProgress;
import '../coach/sprint_repository.dart' show sprintAutoStartProvider, sprintListProvider;
import '../coach/sprint_screen.dart' show sprintName;
import '../track/health_sync.dart';
import '../train/train_models.dart';
import '../train/train_i18n.dart' show modeLabelTr;
import '../train/train_repository.dart' show scheduleProvider, programStartProvider, phaseAckProvider;
import '../track/track_repository.dart';
import '../track/track_screen.dart' show verdictColor, verdictLabelOf;
import '../track/track_widgets.dart';
import '../track/trend_math.dart';
import '../cook/dish_status.dart';
import '../cook/service_widgets.dart' show serviceText;
import '../../core/l10n/fmt.dart' show fmtInt, fmtList, fmtTime;
import '../planner/rich_note.dart';
import '../planner/rules/calorie_mode.dart' show isRichDinner;
import '../planner/swipe/swipe_repository.dart';
import '../planner/swipe/swipe_state.dart' show nextUnconfirmedWeek, swipeRoute;
import '../prep/prep_constants.dart';
import '../prep/prep_summary.dart';
import 'active_time_chip.dart';
import 'mise_cards.dart';
import 'quick_fill_button.dart';
import 'sprint_today_card.dart';
import 'service_on_today.dart';
import 'today_logic.dart';
import 'today_repository.dart';

String _greeting(BuildContext c, int hour) => switch (dayPartFor(hour)) {
      'morning' => c.tr('Good morning', 'صباح الخير'),
      'afternoon' => c.tr('Good afternoon', 'نهارك سعيد'),
      _ => c.tr('Good evening', 'مساء الخير'),
    };

/// The phone owner, or him until it is chosen.
final _personProvider = Provider<String>((ref) => ref.watch(devicePersonProvider).value ?? him);

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final device = ref.watch(devicePersonProvider);
    final person = ref.watch(_personProvider);
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    ref.watch(healthAutoSyncProvider);
    ref.watch(sprintAutoStartProvider); // Sprint 02 starts by itself when Sprint 01 has ended (R2-U7)
    // One clock: the screen moves on at midnight, at 17:00, at 20:30 and on resume without a restart.
    final now = ref.watch(clockProvider);
    final name = (person == him || person == her) ? PersonChip.localizedLabel(context, person) : personById(people, person)?.name;
    final isWeekend = now.weekday == DateTime.friday || now.weekday == DateTime.saturday;

    final cards = <Widget>[
      if (ref.watch(backendStatusProvider) == BackendStatus.signedOut) const _SignInCard(),
      if (ref.watch(syncWarningVisibleProvider)) const SyncWarningCard(),
      if (device.hasValue && device.value == null) const DevicePersonCard(),
      if (_planNextWeekDue(now)) const _PlanNextWeekCard(),
      const _DinnerCard(),
      _RateCard(person: person),
      const _MoveBagCard(),
      const _DiscardBagCard(),
      const NightBeforeCard(),
      const SoakTonightCard(),
      const ThawWaveCard(),
      const AtThawCard(),
      const UseFirstCard(),
      const MidweekPrepCard(),
      BreakfastFeedbackCard(person: person),
      _WeighInCard(person: person),
      const SprintTodayCard(),
      if (isWeekend && _prepDayCardDue(now)) _PrepDayCard(weekday: now.weekday),
      const _MealsCard(),
      const _TrainCard(),
      _StepsWaterCard(person: person),
    ];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.m),
          children: [
            Text('${_greeting(context, now.hour)}${name == null || name.isEmpty ? '' : context.tr(', $name', '، $name')}',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text(fmtDate(context, 'EEEE d MMMM', now), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpace.m),
            TwoColumn(children: cards),
            const SizedBox(height: AppSpace.xl),
          ],
        ),
      ),
    );
  }
}

/// Friday's prep card stays until the prep night is over; Saturday's until the evening.
bool _prepDayCardDue(DateTime now) => now.weekday == DateTime.friday ? now.hour < 22 : now.hour < 21;

// ------------------------------------------------------------------ plan next week

/// Wednesday to Friday: time to plan the week that starts on the coming Friday (today on Friday).
bool _planNextWeekDue(DateTime now) => now.weekday >= DateTime.wednesday && now.weekday <= DateTime.friday;

DateTime _comingFriday(DateTime now) => addDays(dateOnly(now), (DateTime.friday - now.weekday) % 7);

class _PlanNextWeekCard extends ConsumerWidget {
  const _PlanNextWeekCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    // The same week `#/plan/swipe` opens on: the next one not confirmed yet (R2-U16).
    final week = nextUnconfirmedWeek(today, (w) => ref.watch(confirmStampProvider(w)) != null);
    if (week.isAfter(_comingFriday(today))) return const SizedBox.shrink();
    return SectionCard(
      title: context.tr('Plan next week', 'خطط الأسبوع الجاي'),
      icon: Icons.swipe,
      onTap: () => context.push(swipeRoute(week)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('One tap fills the dinners and breakfasts and builds the shopping list. Or swipe and choose, about 3 minutes.',
            'ضغطة واحدة تملا العشا والفطار وتعمل قائمة التسوق. أو اسحب واختار بنفسك، حوالي 3 دقايق.')),
        const SizedBox(height: AppSpace.s),
        QuickFillButton(week: week, label: context.tr('Fill and confirm my week', 'املا الأسبوع وأكده')),
        TextButton(
          key: const Key('choose-myself'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => context.push(swipeRoute(week)),
          child: Text(context.tr('Choose myself', 'أختار بنفسي')),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ dinner

class _DinnerCard extends ConsumerWidget {
  const _DinnerCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final entries = (ref.watch(planDayProvider(today)).value ?? const <PlanEntry>[]).where((e) => e.slot == 'dinner').toList();
    if (entries.isEmpty) {
      return SectionCard(
        title: context.tr('Tonight\'s dinner', 'عشاء النهارده'),
        icon: Icons.dinner_dining,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('No dinner planned for tonight.', 'مفيش عشاء متخطط له النهارده.')),
          const SizedBox(height: AppSpace.s),
          // Wed-Fri the plan card already offers next week; this one fills the rest of the current week.
          QuickFillButton(week: prepWeekStart(today), label: context.tr('Fill and confirm this week', 'املا الأسبوع ده وأكده')),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => context.go('/plan'),
            child: Text(context.tr('Plan it', 'خطّطه')),
          ),
        ]),
      );
    }
    // Every dinner entry is shown and can be marked (an extra dinner or a reheat is not hidden).
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < entries.length; i++) _DinnerEntryCard(entry: entries[i], first: i == 0),
    ]);
  }
}

class _DinnerEntryCard extends ConsumerWidget {
  const _DinnerEntryCard({required this.entry, required this.first});
  final PlanEntry entry;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final now = ref.watch(clockProvider);
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final theme = Theme.of(context);
    final dish = e.dishId == null ? null : dishes[e.dishId];
    final title = dish != null ? dishTitle(context, dish) : (e.freeText ?? context.tr('Dinner', 'العشاء'));
    final cardTitle = first ? context.tr('Tonight\'s dinner', 'عشاء النهارده') : context.tr('Also tonight', 'كمان النهارده');
    final bags = ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[];
    final notPrepped = dish == null ? null : notPreppedNote(dish, bags, e.day, dateOnly(now), arabic: context.isArabic);
    final tasks = dish == null
        ? const <PrepTask>[]
        : [
            for (final t in decodeList(dish.prepTasksJson, PrepTask.fromJson))
              // no bag: the "move it from the freezer" thaw step does not apply (R3-U3)
              if ((t.when == 'cook_day' || t.when == 'at_thaw') && !(notPrepped != null && t.when == 'at_thaw' && RegExp('freezer', caseSensitive: false).hasMatch(t.title))) t
          ];
    final guard = _statusGuard;
    final menu = PopupMenuButton<String>(
      tooltip: context.tr('Mark', 'علّم'),
      onSelected: (s) => guard.run(() => setPlanStatus(ref.read(dbProvider), e.id, s)),
      itemBuilder: (_) => [
        // "Cooked" only after the Cook flow is done or when it is being corrected, never next to the Cook button.
        if (e.status != 'planned') PopupMenuItem(value: 'cooked', child: Text(context.tr('We cooked it', 'طبخناه'))),
        PopupMenuItem(value: 'eaten_out', child: Text(context.tr('Ate out', 'أكلنا برّه'))),
        PopupMenuItem(value: 'skipped', child: Text(context.tr('Skipped', 'اتخطّى'))),
        PopupMenuItem(value: 'planned', child: Text(context.tr('Back to planned', 'رجّعه للمخطط'))),
      ],
    );
    // Cooked: one quiet row, no checklist and steps to scroll past.
    if (e.status == 'cooked') {
      return SectionCard(
        title: cardTitle,
        icon: Icons.dinner_dining,
        trailing: menu,
        child: Row(children: [
          const Icon(Icons.check_circle, color: AppColors.herb),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text('${context.tr('Cooked', 'اتطبخ')}: $title', style: theme.textTheme.titleMedium)),
          if (dish != null) TextButton(onPressed: () => context.push('/cook/${dish.id}'), child: Text(context.tr('Open recipe', 'افتح الوصفة'))),
        ]),
      );
    }
    // Skipped / ate out (R3-U5): one quiet row with Undo, no Cook button, pull list or steps.
    if (e.status == 'skipped' || e.status == 'eaten_out') {
      return SectionCard(
        title: cardTitle,
        icon: Icons.dinner_dining,
        trailing: menu,
        child: Row(children: [
          const Icon(Icons.remove_circle_outline),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text('${e.status == 'skipped' ? context.tr('Skipped', 'اتخطّى') : context.tr('Ate out', 'أكلنا برّه')}: $title', style: theme.textTheme.titleMedium)),
          TextButton(
            key: const Key('dinner-undo-status'),
            onPressed: () => guard.run(() => setPlanStatus(ref.read(dbProvider), e.id, 'planned')),
            child: Text(context.tr('Undo', 'تراجع')),
          ),
        ]),
      );
    }
    Widget who(String w, String fallback) {
      final mine = tasks.where((t) => t.who == w).map((t) => serviceText(context, t.title, t.titleAr)).toList();
      final color = w == her ? AppColors.her : AppColors.him;
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text('${personLabelOf(context, w)}: ${mine.isEmpty ? fallback : fmtList(context, mine)}')),
        ]),
      );
    }

    final eitherTasks = tasks.where((t) => t.who == 'either').map((t) => serviceText(context, t.title, t.titleAr)).toList();
    final cook = dish == null || dinnerPrimaryAction(status: e.status, now: now) != 'cook'
        ? null
        : SizedBox(
            width: double.infinity,
            height: 60,
            child: FilledButton.icon(
              onPressed: () => context.push('/cook/${dish.id}'),
              icon: const Icon(Icons.local_fire_department),
              label: Text(context.tr('Cook', 'اطبخ'), style: const TextStyle(fontSize: 18)),
            ),
          );
    // R7-B2: the bag of this dinner expires before the dinner (a thaw moved early "anyway", or a hand edit): red card
    final conflictBag = dish == null
        ? null
        : bags.where((b) => b.dishId == dish.id && b.cookDay != null && dateOnly(b.cookDay!) == dateOnly(e.day) && bagUseByBeforeDinner(b)).firstOrNull;
    return SectionCard(
      title: cardTitle,
      icon: Icons.dinner_dining,
      trailing: menu,
      semanticLabel: '$cardTitle: $title',
      accent: conflictBag == null ? null : AppColors.chili,
      tint: conflictBag == null ? null : AppColors.chili.withValues(alpha: 0.14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (conflictBag != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.chili),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  bagConflictText(conflictBag.useBy!, e.day, arabic: context.isArabic),
                  key: const Key('dinner-bag-conflict'),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.chili),
                ),
              ),
            ]),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (dish != null) Padding(padding: const EdgeInsetsDirectional.only(end: AppSpace.m), child: DishPhoto(dishId: dish.id, proteinType: dish.proteinType, size: 64)),
          Expanded(child: Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (dish?.activeMin != null) activeTimeChip(context, dish!.activeMin!, dishTotalMin(dish, null), compact: true),
          if (e.status != 'planned') Chip(avatar: const Icon(Icons.check_circle_outline, size: 18), label: Text(switch (e.status) { 'cooked' => context.tr('Cooked', 'اتطبخ'), 'eaten_out' => context.tr('Ate out', 'أكلنا برّه'), _ => context.tr('Skipped', 'اتخطّى') }), visualDensity: VisualDensity.compact),
          if (e.carbDay) Chip(label: Text(context.tr('Carb side day', 'يوم النشويات')), visualDensity: VisualDensity.compact),
        ]),
        if (dish != null && isRichDinner(dish)) const RichDinnerNote(),
        // The Cook button comes first: it is the one action, and it must not sit below the checklist.
        if (cook != null) ...[const SizedBox(height: AppSpace.s), cook],
        if (dish != null && cook == null) ...[
          const SizedBox(height: AppSpace.s),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/cook/${dish.id}'),
              icon: const Icon(Icons.local_fire_department_outlined),
              label: Text(context.tr('Cook', 'اطبخ'), style: const TextStyle(fontSize: 18)),
            ),
          ),
        ],
        if (notPrepped != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: Row(children: [
              const Icon(Icons.shopping_basket_outlined, size: 18, color: AppColors.chili),
              const SizedBox(width: 6),
              Expanded(child: Text(notPrepped, key: const Key('not-prepped-note'), style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
          ),
        const SizedBox(height: AppSpace.s),
        who(her, eitherTasks.isEmpty ? context.tr('chop the salad veg and set out the protein', 'تقطّع خضار السلطة وتطلّع البروتين') : fmtList(context, eitherTasks)),
        who(him, context.tr('cook it', 'يطبخه')),
        if (dish != null) DinnerServiceSection(dish: dish, day: dateOnly(e.day)),
      ]),
    );
  }
}

/// One status change at a time (a double tap on "We cooked it" must not run twice).
final _statusGuard = OnceGuard();

// ------------------------------------------------------------------ rate

/// R8-U1: the dinner was marked skipped or eaten out: rating it means it was eaten at home, so ask first.
Future<bool> _confirmAte(BuildContext context, String dishName) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.tr('Did you eat it?', 'أكلتوه؟')),
        content: Text(c.tr('$dishName was marked as not cooked. Rating it marks it as cooked.', '$dishName كان متعلّم إنه مااتطبخش. التقييم هيعلّمه اتطبخ.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.tr('Cancel', 'إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(c.tr('Yes, we ate it', 'أيوه، أكلناه'))),
        ],
      ),
    ) ??
    false;

/// Marks last night's dinner cooked or skipped, and rates; one at a time per tap.
final _rateGuard = OnceGuard();

class _RateCard extends ConsumerWidget {
  const _RateCard({required this.person});
  final String person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final today = ref.watch(todayProvider);
    final tonight = ref.watch(planDayProvider(today)).value ?? const <PlanEntry>[];
    final lastNight = ref.watch(planDayProvider(addDays(today, -1))).value ?? const <PlanEntry>[];
    final ratings = ref.watch(ratingsProvider).value ?? const <Rating>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};

    PlanEntry? dinner(List<PlanEntry> l) {
      for (final e in l) {
        if (e.slot == 'dinner' && e.dishId != null && e.status != 'skipped' && e.status != 'eaten_out') return e;
      }
      return null;
    }

    Rating? ratedBy(PlanEntry e, String who) {
      for (final r in ratings) {
        if (r.person == who && r.dishId == e.dishId && dateOnly(r.day) == dateOnly(e.day)) return r;
      }
      return null;
    }

    // Tonight's dinner is ratable once cooked or from 20:30. Last night's only when it was cooked; a
    // dinner nobody marked asks "Did you cook it?" first (a rating for a dinner that never happened
    // would skew what returns next month).
    final t = dinner(tonight);
    final l = dinner(lastNight);
    final tonightReady = t != null && tonightRatable(status: t.status, now: now);
    // Before cooking, tonight's own rating stays hidden (Cook is the primary action), but last night's
    // "Did you cook it?" / rating stays visible until it is answered (R2-C10).
    final lastKind = l == null ? LastNightKind.none : lastNightKind(l.status);
    // R8-U1: last night's dinner that nobody marked asks "Did you cook it?" first, rated or not.
    final askFirst = l != null && lastKind == LastNightKind.askCooked ? l : null;
    final candidates = <PlanEntry>[if (tonightReady) t, if (l != null && lastKind != LastNightKind.none) l];
    final ratedAt = [for (final c in candidates) ratedBy(c, person)?.updatedAt];
    final askIdx = askFirst == null ? null : candidates.indexOf(askFirst);
    final targetIdx = askIdx != null && askIdx >= 0 ? askIdx : firstUnratedIndex(ratedAt);
    final partner = partnerOf(person);
    if (targetIdx == null) {
      if (candidates.isEmpty) return const SizedBox.shrink();
      // Tonight is still to cook and last night is answered: nothing to ask, nothing to confirm.
      if (t != null && !tonightReady) return const SizedBox.shrink();
      // Everything is rated: confirm the dish rated most recently (the one the user just rated).
      final doneIdx = latestRatedIndex(ratedAt);
      final done = doneIdx == null ? null : candidates[doneIdx];
      final doneDish = done == null ? null : dishes[done.dishId];
      final verdict = done == null ? '' : verdictLabelOf(context, ratedBy(done, person)?.verdict ?? '');
      final doneTonight = done != null && dateOnly(done.day) == today;
      final waiting = done != null && ratedBy(done, partner) == null;
      final partnerVerdict = done == null || waiting ? null : verdictLabelOf(context, ratedBy(done, partner)?.verdict ?? '');
      final dishName = doneDish == null ? context.tr('dinner', 'العشاء') : dishTitle(context, doneDish);
      return SectionCard(
        title: doneTonight ? context.tr('Rate tonight\'s dinner', 'قيّم عشاء النهارده') : context.tr('Rate last night', 'قيّم عشاء إمبارح'),
        icon: Icons.thumbs_up_down_outlined,
        child: Text(done == null
            ? context.tr('No dinner was planned last night.', 'مكانش فيه عشاء متخطط إمبارح.')
            : waiting
                ? context.tr('Rated: $dishName ($verdict). Waiting for ${personLabelOf(context, partner)}.', 'تم التقييم: $dishName ($verdict). مستنيين ${personLabelOf(context, partner)}.')
                : (partnerVerdict != null && partnerVerdict != verdict)
                    // R7-U4: both ratings when they differ
                    ? context.tr('Rated: $dishName (${personLabelOf(context, person)}: $verdict, ${personLabelOf(context, partner)}: $partnerVerdict). Thank you.',
                        'تم التقييم: $dishName (${personLabelOf(context, person)}: $verdict، ${personLabelOf(context, partner)}: $partnerVerdict). شكرًا.')
                    : context.tr('Rated: $dishName ($verdict). Thank you.', 'تم التقييم: $dishName ($verdict). شكرًا.')),
      );
    }
    final entry = candidates[targetIdx];
    final dish = dishes[entry.dishId];
    final isTonight = dateOnly(entry.day) == today;
    final dishName = dish != null ? dishTitle(context, dish) : context.tr('Dinner', 'العشاء');
    if (!isTonight && lastNightKind(entry.status) == LastNightKind.askCooked) {
      return SectionCard(
        title: context.tr('Did you cook it?', 'طبختوه؟'),
        icon: Icons.help_outline,
        accent: AppColors.saffron,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(dishName, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(context.tr('Last night\'s dinner was never marked. Rating comes after.', 'عشاء إمبارح محدش علّمه. التقييم بييجي بعد كده.')),
          const SizedBox(height: AppSpace.m),
          Row(children: [
            Expanded(
              child: SizedBox(
                height: 56,
                child: FilledButton.tonal(
                  onPressed: () => _rateGuard.run(() => setPlanStatus(ref.read(dbProvider), entry.id, 'cooked')),
                  child: Text(context.tr('Yes, we cooked it', 'أيوه، طبخناه'), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: () => _rateGuard.run(() => setPlanStatus(ref.read(dbProvider), entry.id, 'skipped')),
                  child: Text(context.tr('No', 'لأ'), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ]),
        ]),
      );
    }
    return SectionCard(
      title: isTonight ? context.tr('Rate tonight\'s dinner', 'قيّم عشاء النهارده') : context.tr('Rate last night', 'قيّم عشاء إمبارح'),
      icon: Icons.thumbs_up_down_outlined,
      accent: AppColors.saffron,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(dishName, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(context.tr('Keep it, tweak it or drop it? This decides what returns next month.', 'نخليه ولا نعدّله ولا نشيله؟ ده اللي بيحدد إيه يرجع الشهر الجاي.')),
        const SizedBox(height: AppSpace.m),
        Row(children: [
          for (final v in const ['keep', 'tweak', 'drop']) ...[
            Expanded(
              child: SizedBox(
                height: 56,
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(foregroundColor: verdictColor(v), side: BorderSide(color: verdictColor(v))),
                  onPressed: () => _rateGuard.run(() async {
                    final db = ref.read(dbProvider);
                    if (v == 'drop' && await wouldDropDish(db, entry.dishId!, {person: v})) {
                      if (!context.mounted) return;
                      if (!await confirmDropDialog(context, dishName)) return;
                    }
                    if (!await rateDinnerEntry(db, entry, person, v)) {
                      if (!context.mounted) return;
                      if (!await _confirmAte(context, dishName)) return;
                      await rateDinnerEntry(db, entry, person, v, confirmedAte: true);
                    }
                  }),
                  child: Text(verdictLabelOf(context, v), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            if (v != 'drop') const SizedBox(width: AppSpace.s),
          ],
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ bag

/// R7-U2: a thawed raw bag (or fridge spare) that is past its use-by, or that no dinner inside its life can use (its
/// dinner was skipped or eaten out): Today names it and offers Discard (and Freeze for a raw seafood spare still in date),
/// on the day it happens, not only on Fridge & freezer.
class _DiscardBagCard extends ConsumerWidget {
  const _DiscardBagCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final bags = ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[];
    final dinners = ref.watch(upcomingDinnersProvider(today)).value ?? const <(String?, DateTime)>[];
    final todo = bagsToDeal(bags, today, dinners);
    if (todo.isEmpty) return const SizedBox.shrink();
    final repo = ref.read(freezerRepoProvider);
    return SectionCard(
      key: const Key('discard-bag-card'),
      title: context.tr('Bag to deal with today', 'كيس لازم نتصرف فيه النهاردة'),
      icon: Icons.delete_outline,
      accent: AppColors.chili,
      tint: AppColors.chili.withValues(alpha: 0.10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final b in todo)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.label, style: Theme.of(context).textTheme.titleMedium),
              Text(
                bagExpiredOutsideFreezer(b, today)
                    ? context.tr('Past its use-by (${fmtDate(context, 'EEE d MMM', b.useBy!)}): discard it.', 'عدّى تاريخ الاستخدام (${fmtDate(context, 'EEE d MMM', b.useBy!)}): ارميه.')
                    : context.tr('No dinner can use it before ${fmtDate(context, 'EEE d MMM', b.useBy!)}: discard it, or freeze it today if it is raw seafood.',
                        'مفيش عشا يستخدمه قبل ${fmtDate(context, 'EEE d MMM', b.useBy!)}: ارميه، أو جمّده النهاردة لو مأكولات بحرية نيّة.'),
              ),
              const SizedBox(height: AppSpace.s),
              Wrap(spacing: AppSpace.s, children: [
                FilledButton.icon(
                  key: Key('discard-bag-${b.id}'),
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: AppColors.chili),
                  onPressed: () => repo.discard(b.id),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(context.tr('Discard', 'رمي')),
                ),
                if (rawSeafoodAction(b, today) == RawSeafoodAction.freeze)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: () => repo.freezeNow(b.id, now: today),
                    icon: const Icon(Icons.ac_unit),
                    label: Text(context.tr('Freeze it today', 'جمّده النهاردة')),
                  ),
              ]),
            ]),
          ),
      ]),
    );
  }
}

class _MoveBagCard extends ConsumerWidget {
  const _MoveBagCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tomorrow = addDays(ref.watch(todayProvider), 1);
    final bags = ref.watch(frozenBagsForDayProvider(DateTime(tomorrow.year, tomorrow.month, tomorrow.day))).value ?? const <FreezerBag>[];
    if (bags.isEmpty) {
      // Say it once, and only when there is a dinner tomorrow that would have wanted a bag.
      final dinners = (ref.watch(planDayProvider(tomorrow)).value ?? const <PlanEntry>[]).where((e) => e.slot == 'dinner' && e.dishId != null && e.status == 'planned');
      if (dinners.isEmpty) {
        // R8-U6: tomorrow is shopping day and next week is not planned yet: still say so
        if (tomorrow.weekday != DateTime.friday) return const SizedBox.shrink();
        return SectionCard(
          title: context.tr('Tomorrow is shopping day', 'بكرة يوم الشراء'),
          icon: Icons.shopping_basket_outlined,
          child: Text(context.tr('The protein is bought and prepped fresh. Plan next week in Plan.', 'البروتين بيتشترى ويتجهّز طازة. خطّط الأسبوع الجاي من الخطة.')),
        );
      }
      // Fridge-marinated or Friday-bought protein is not "nothing in the freezer" (R2-U3/U4).
      final bagsNow = ref.watch(freezerBagsProvider).value ?? const <FreezerBag>[];
      final dishIdsTomorrow = {for (final e in dinners) e.dishId!};
      final note = tomorrowProteinNote(tomorrow, bagsNow, dishIdsTomorrow, arabic: context.isArabic);
      // R7-U4: a dinner whose base / sauce is made in a prep session has nothing to thaw and nothing to buy fresh
      final dishMap = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
      final madeInPrep = dinners.any((e) => decodeList(dishMap[e.dishId]?.componentsJson ?? '[]', DishComponentRef.fromJson).isNotEmpty);
      final conflict = tomorrowBagConflict(tomorrow, bagsNow, dishIdsTomorrow);
      return SectionCard(
        title: context.tr('Tomorrow\'s bag', 'كيس بُكرة'),
        icon: Icons.ac_unit,
        accent: conflict ? AppColors.chili : null,
        child: Text(note ??
            (madeInPrep
                ? context.tr('Nothing to thaw: its base is made in a prep session (see Prep).', 'مفيش حاجة تتفك: الأساس بيتعمل في جلسة تحضير (شوف التحضير).')
                : context.tr('No frozen bag for tomorrow: buy fresh.', 'مفيش كيس مجمّد لبُكرة: اشتري طازة.'))),
      );
    }
    return SectionCard(
      title: context.tr('Move tomorrow\'s bag to the fridge', 'انقل كيس بُكرة للتلاجة'),
      icon: Icons.ac_unit,
      accent: AppColors.him,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final b in bags)
          Builder(builder: (context) {
            final ar = context.isArabic ? ref.watch(bagArabicProvider(b)).value : null;
            return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ar?.title ?? b.label, style: Theme.of(context).textTheme.titleMedium),
              if ((b.atThaw ?? '').isNotEmpty) Text(context.tr('At thaw: ${atThawBody(b.atThaw!)}', 'عند الفك: ${atThawBody(ar?.note ?? b.atThaw!)}'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpace.s),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: () => moveBagToFridge(context, ref.read(freezerRepoProvider), b, ref.read(clockProvider)),
                  icon: const Icon(Icons.check),
                  label: Text(context.tr('Moved', 'اتنقل'), style: const TextStyle(fontSize: 17)),
                ),
              ),
            ]),
          );
          }),
      ]),
    );
  }
}

// ------------------------------------------------------------------ weigh-in

/// One weigh-in sheet at a time (a double tap opened two).
final _weighGuard = OnceGuard();

class _WeighInCard extends ConsumerWidget {
  const _WeighInCard({required this.person});
  final String person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weighIns = ref.watch(weighInsProvider(person)).value ?? const <WeighIn>[];
    final nowD = ref.watch(todayProvider);
    final todays = weighIns.where((w) => dateOnly(w.day) == nowD).toList();
    final color = personColor(person);
    final db = ref.read(dbProvider);
    final messenger = ScaffoldMessenger.of(context);

    final startKg = personById(ref.watch(peopleProvider).value ?? const <Person>[], person)?.startKg;
    Future<void> log(WeighIn? last) => _weighGuard.run(() async {
      final r = await askWeighIn(context, person, lastKg: last?.kg, lastWaist: last?.waistCm, startKg: startKg);
      if (r == null || !context.mounted) return;
      final before = todays.isEmpty ? null : todays.first;
      await saveWeighIn(db, person, r.kg, waistCm: r.waist);
      showUndoSnackBar(messenger, SnackBar(
        content: Text(context.tr('Weigh-in saved: ${fmtNum(r.kg)} kg', 'تم حفظ الوزن: ${fmtNum(r.kg)} كجم')),
        // An action SnackBar persists until dismissed by default (web especially): give it a normal life.
        persist: false,
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
        action: SnackBarAction(
          label: context.tr('Undo', 'تراجع'),
          onPressed: () async {
            if (before == null) {
              await deleteWeighIn(db, 'wi-$person-${dayKey(nowD)}');
            } else {
              await saveWeighIn(db, person, before.kg, waistCm: before.waistCm);
            }
          },
        ),
      ));
    });

    if (todays.isNotEmpty) {
      final w = todays.first;
      final rate = ratePerWeek(ewmaTrend([for (final x in weighIns) WeightPoint(x.day, x.kg)]));
      final trend = rate == null
          ? ''
          : context.tr(' · trend ${rate > 0 ? '+' : '−'}${rate.abs().toStringAsFixed(1)} kg/week', ' · الاتجاه ${rate > 0 ? '+' : '−'}${rate.abs().toStringAsFixed(1)} كجم/أسبوع');
      return Card(
        child: ListTile(
          leading: Icon(Icons.monitor_weight_outlined, color: color),
          title: Text(context.tr('Weighed today: ${w.kg.toStringAsFixed(1)} kg$trend', 'اتوزنت النهارده: ${w.kg.toStringAsFixed(1)} كجم$trend')),
          trailing: const Icon(Icons.edit_outlined, size: 20),
          onTap: () => log(w),
        ),
      );
    }
    final show = showWeighInCard(now: ref.watch(clockProvider), weighInDays: [for (final w in weighIns) w.day]);
    if (!show) return const SizedBox.shrink();
    final last = weighIns.isEmpty ? null : weighIns.last;
    return SectionCard(
      title: context.tr('Weigh-in', 'الوزن'),
      icon: Icons.monitor_weight_outlined,
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(last == null
            ? context.tr('No weigh-ins yet. Morning, after the bathroom, before food.', 'لسه مفيش وزن متسجل. الصبح بعد الحمام وقبل الأكل.')
            : context.tr('Last: ${fmtNum(last.kg)} kg on ${fmtDate(context, 'EEE d MMM', last.day)}.', 'آخر وزن: ${fmtNum(last.kg)} كجم يوم ${fmtDate(context, 'EEE d MMM', last.day)}.')),
        const SizedBox(height: AppSpace.s),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppColors.onColor(color)),
            icon: const Icon(Icons.scale),
            label: Text(context.tr('Log weight', 'سجّل الوزن'), style: const TextStyle(fontSize: 17)),
            onPressed: () => log(last),
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ prep day

class _PrepDayCard extends ConsumerWidget {
  const _PrepDayCard({required this.weekday});
  final int weekday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friday = weekday == DateTime.friday;
    final today = ref.watch(todayProvider);
    final week = prepWeekStart(today);
    final sum = ref.watch(prepSummaryProvider((fridayOfWeek: week, kind: friday ? 'friday' : 'saturday'))).value;
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final tonight = (ref.watch(planDayProvider(today)).value ?? const <PlanEntry>[]).where((e) => e.slot == 'dinner' && e.dishId != null).firstOrNull;
    final tonightDish = tonight == null ? null : dishes[tonight.dishId];
    final String body;
    if (sum == null) {
      body = friday
          ? context.tr('Shop, portion, marinate and freeze the week: about $fridayStartText to $fridayEndText.', 'شراء وتقسيم وتتبيل وتفريز الأسبوع: من $fridayStartText لحد $fridayEndText تقريبًا.')
          : context.tr('Nothing to prep this morning.', 'مفيش تجهيز الصبح.');
    } else if (sum.isEmpty) {
      body = tonightDish == null
          ? context.tr('No prep this morning.', 'مفيش تجهيز الصبح.')
          : context.tr('No prep this morning. Chef\'s night: ${dishTitle(context, tonightDish)}.', 'مفيش تجهيز الصبح. ليلة الشيف: ${dishTitle(context, tonightDish)}.');
    } else if (sum.past) {
      body = context.tr('Past, not prepped: its jobs moved to the next session.', 'عدّى من غير تجهيز: شغله اتنقل للجلسة الجاية.');
    } else if (sum.doneCount >= sum.taskCount) {
      body = context.tr('Prep is done.', 'التجهيز خلص.');
    } else {
      final start = sum.startAt == null ? '' : context.tr(' Starts ${fmtTime(context, sum.startAt!)}.', ' بيبدأ ${fmtTime(context, sum.startAt!)}.');
      final left = sum.taskCount - sum.doneCount;
      body = '${prepSummaryText(context, sum, nounEn: sum.doneCount > 0 ? 'jobs, $left left' : 'jobs', nounAr: sum.doneCount > 0 ? 'شغلانة، فاضل $left' : 'شغلانة')}.$start'
          '${friday ? context.tr(' ${personLabelById(context, 'her')} preps and packs, ${personLabelById(context, 'him')} cooks.', ' ${personLabelById(context, 'her')} بتجهّز وتعبّي و${personLabelById(context, 'him')} بيطبخ.') : ''}';
    }
    return SectionCard(
      title: friday ? context.tr('Prep night', 'ليلة التجهيز') : (sum != null && sum.isEmpty ? context.tr('Chef\'s night', 'ليلة الشيف') : context.tr('Short prep, then chef\'s night', 'تجهيز خفيف وبعدين ليلة الشيف')),
      icon: Icons.kitchen,
      onTap: () => context.push('/prep'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(body),
        const SizedBox(height: AppSpace.s),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.tonal(onPressed: () => context.push('/prep'), child: Text(context.tr('Open the prep plan', 'افتح خطة التجهيز'))),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ breakfast / snacks

String _slotName(BuildContext c, String slot) => switch (slot) {
      'breakfast' => c.tr('Breakfast', 'فطار'),
      'lunch' => c.tr('Lunch', 'غدا'),
      'snack' => c.tr('Snack', 'سناك'),
      _ => slot,
    };

class _MealsCard extends ConsumerWidget {
  const _MealsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(planDayProvider(ref.watch(todayProvider))).value ?? const <PlanEntry>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    String label(PlanEntry e) => dishes[e.dishId] != null ? dishTitle(context, dishes[e.dishId]!) : (e.freeText ?? '');
    final rows = <(String, String, Dish?)>[];
    for (final slot in const ['breakfast', 'lunch', 'snack']) {
      for (final e in entries.where((e) => e.slot == slot)) {
        final l = label(e);
        if (l.isNotEmpty) rows.add((_slotName(context, slot), l, slot == 'breakfast' ? dishes[e.dishId] : null));
      }
    }
    return SectionCard(
      title: context.tr('Breakfast and snacks', 'الفطار والسناكس'),
      icon: Icons.free_breakfast_outlined,
      child: rows.isEmpty
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('Nothing planned for breakfast or snacks today.', 'مفيش فطار أو سناكس متخطط النهارده.')),
              const SizedBox(height: AppSpace.s),
              FilledButton.tonal(onPressed: () => context.go('/plan'), child: Text(context.tr('Open the plan', 'افتح الخطة'))),
            ])
          : Column(children: [
              for (final r in rows)
                if (r.$3 != null)
                  BreakfastRow(slotLabel: r.$1, dish: r.$3!)
                else
                  Padding(
                  padding: const EdgeInsetsDirectional.symmetric(vertical: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ConstrainedBox(constraints: const BoxConstraints(minWidth: 64, maxWidth: 120), child: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w600))),
                    const SizedBox(width: 8),
                    Expanded(child: Text(r.$2)),
                  ]),
                ),
            ]),
    );
  }
}

// ------------------------------------------------------------------ training

class _TrainCard extends ConsumerWidget {
  const _TrainCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final schedule = ref.watch(scheduleProvider).value ?? TrainSchedule.defaults;
    final start = ref.watch(programStartProvider).value ?? kDefaultProgramStart;
    final ack = ref.watch(phaseAckProvider).value;
    final plan = trainTodayPlan(schedule, programClock(start, now), now, phaseAck: ack);
    final icon = switch (plan.mode) { 'swim' => Icons.pool, 'gym' => Icons.fitness_center, _ => plan.kind == TrainTodayKind.rest ? Icons.self_improvement : Icons.home_work_outlined };
    final sp = sprintProgress(ref.watch(sprintListProvider), now);
    final wk = sp != null
        ? context.tr('${sprintName(context, sp.sprint)} · week ${sp.week} · day ${sp.day} of ${sp.days}', '${sprintName(context, sp.sprint)} · الأسبوع ${sp.week} · يوم ${sp.day} من ${sp.days}')
        : context.tr('Training week ${plan.week} · month ${plan.month}', 'أسبوع التمرين ${plan.week} · الشهر ${plan.month}');
    final (String title, String? sub, String button) = switch (plan.kind) {
      TrainTodayKind.session => (modeLabelTr(context, plan.mode!), wk, context.tr('Open', 'افتح')),
      TrainTodayKind.rest => (context.tr('Rest day. A walk still counts.', 'يوم راحة. والمشي بيحتسب برضه.'), wk, context.tr('Train', 'التمرين')),
      TrainTodayKind.setSwimDays => (context.tr('Swim time: set your swim days', 'وقت السباحة: حدد أيام السباحة'), wk, context.tr('Set swim days', 'حدد أيام السباحة')),
    };
    return SectionCard(
      title: context.tr('Training', 'التمرين'),
      icon: icon,
      onTap: () => context.go('/train'),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: plan.kind == TrainTodayKind.session ? Theme.of(context).textTheme.titleLarge : Theme.of(context).textTheme.bodyLarge),
            if (sub != null) Text(sub, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        const SizedBox(width: AppSpace.s),
        plan.kind == TrainTodayKind.session
            ? FilledButton(onPressed: () => context.go('/train'), child: Text(button))
            : OutlinedButton(onPressed: () => context.go('/train'), child: Text(button)),
      ]),
    );
  }
}

// ------------------------------------------------------------------ steps + water

class _StepsWaterCard extends ConsumerWidget {
  const _StepsWaterCard({required this.person});
  final String person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(metricsProvider(person)).value ?? const <DailyMetric>[];
    final byDay = <DateTime, int>{for (final m in metrics) if (m.steps != null) dateOnly(m.day): m.steps!};
    final now = ref.watch(todayProvider);
    final steps = byDay[now] ?? 0;
    final tier = stepTier(averageSteps(byDay, now));
    final water = metrics.where((m) => dateOnly(m.day) == now).map((m) => m.waterL ?? 0).fold<double>(0, (a, b) => a + b);
    final color = personColor(person);
    final target = ref.watch(waterTargetProvider(person));
    final targetTxt = fmtNum(target, places: 2);
    Future<void> editTarget() async {
      final r = await showKeypadSheet(context, title: context.tr('Daily water target', 'هدف المياه اليومي'), color: color, fields: [
        KeypadField(label: context.tr('Litres', 'لتر'), unit: 'L', initial: target, min: minWaterTargetL, max: 8, step: 0.25),
      ]);
      if (r == null || r[0] == null) return;
      await writeSetting(ref.read(dbProvider), waterTargetKey(person), r[0]!.toString());
    }

    Future<void> addWater(double l) => saveMetric(ref.read(dbProvider), person, now, addWaterL: l);
    return SectionCard(
      title: context.tr('Steps and water', 'الخطوات والمياه'),
      icon: Icons.directions_walk,
      accent: color,
      onTap: () => context.go('/track'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(context.tr('${fmtInt(context, steps)} / ${fmtInt(context, tier.target)} steps', '${fmtInt(context, steps)} / ${fmtInt(context, tier.target)} خطوة'), style: Theme.of(context).textTheme.titleMedium)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (steps / tier.target).clamp(0.0, 1.0), minHeight: 8, color: color)),
        const SizedBox(height: AppSpace.m),
        Row(children: [
          Expanded(child: Text(context.tr('Water ${water.toStringAsFixed(water == water.roundToDouble() ? 0 : 2)} of $targetTxt L', 'المياه ${water.toStringAsFixed(water == water.roundToDouble() ? 0 : 2)} من $targetTxt لتر'), style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
            tooltip: context.tr('Change the water target', 'غيّر هدف المياه'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: editTarget,
          ),
        ]),
        const SizedBox(height: 4),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (water / target).clamp(0.0, 1.0), minHeight: 8, color: AppColors.him)),
        const SizedBox(height: AppSpace.s),
        Row(children: [
          Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)), onPressed: () => addWater(0.25), child: Text(context.tr('+250 ml', '+250 مل')))),
          const SizedBox(width: AppSpace.s),
          Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)), onPressed: () => addWater(0.5), child: Text(context.tr('+500 ml', '+500 مل')))),
        ]),
      ]),
    );
  }
}


/// Non-blocking nudge: a backend is set up but nobody is signed in on this phone.
class _SignInCard extends StatelessWidget {
  const _SignInCard();
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          minVerticalPadding: 12,
          leading: const Icon(Icons.cloud_sync_outlined),
          title: Text(context.tr('Sign in as Abdelrahman or Reem to sync', 'سجّل الدخول كعبد الرحمن أو ريم للمزامنة')),
          subtitle: Text(context.tr('The app works offline without it.', 'التطبيق شغّال بدون إنترنت من غير ده.')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showSignInSheet(context),
        ),
      );
}
