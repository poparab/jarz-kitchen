import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../library/library_repository.dart';
import '../library/library_widgets.dart';
import '../shop/shop_repository.dart' show shopUiProvider;
import '../prep/prep_list.dart' show isReheatEntry, isReheatOk;
import 'dish_picker.dart';
import 'house_row.dart';
import 'plan_repository.dart';
import 'rules/auto_plan.dart';
import 'rules/household_rules.dart';
import 'rules/plates.dart';
import 'rules/protein_fix.dart';
import 'swipe/swipe_repository.dart';
import 'swipe/swipe_state.dart';

const _slots = ['breakfast', 'dinner', 'snack'];
const _entryStatuses = ['planned', 'cooked', 'skipped', 'eaten_out'];

class _Drag {
  final DateTime day;
  final String slot;
  const _Drag(this.day, this.slot);
}

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});
  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  int _seed = 0;
  bool _showIssues = false;
  final _hScroll = ScrollController();

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  PlanRepository get repo => ref.read(planRepositoryProvider);

  Set<String> _lockedIds(List<PlanEntry> entries) => {for (final e in entries) if (e.status != 'planned') e.id};

  Future<void> _draft(DateTime week, List<PlanEntry> entries) async {
    final planned = entries.where((e) => e.status == 'planned' && !e.day.isBefore(planClock())).length;
    if (planned > 0) {
      final ok = await _confirm(
        context.tr('Draft this week?', 'نخطط الأسبوع ده؟'),
        context.tr('This replaces $planned planned slot(s). Cooked, skipped and eaten-out slots and past days stay.', 'ده هيستبدل $planned خانة مخططة. الخانات اللي اتطبخت أو اتخطت أو أكل برة هتفضل زي ما هي.'),
        context.tr('Draft', 'خطط'),
      );
      if (!ok) return;
    }
    final locked = _lockedIds(entries);
    final draft = await draftWeek(ref.read(dbProvider), week, lockedIds: locked, seed: _seed++);
    if (draft.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('No eligible dishes found. Add dinners to the library first.', 'مفيش أطباق مناسبة. ضيف أطباق عشا للمكتبة الأول.'))));
      return;
    }
    await repo.applyDraft(draft, lockedIds: locked);
  }

  /// Past days of the week are greyed: planning never touches them.
  Widget _past(DateTime d, Widget child) => d.isBefore(planClock())
      ? Opacity(opacity: 0.55, child: Stack(children: [child, PositionedDirectional(top: 8, end: 10, child: Chip(visualDensity: VisualDensity.compact, label: Text(context.tr('Past', 'عدّى'))))]))
      : child;

  /// An issue tile; a protein shortfall gets a one-tap "Fix" (best protein snack, else a swap).
  Widget _issueTile(RuleIssue i, List<PlanEntry> entries, List<Dish> dishes, List<Person> people) {
    if (i.code != 'protein_short' || i.day == null || i.personId == null) return IssueTile(i);
    final ing = ref.read(ingredientMapProvider);
    final comps = ref.read(componentMapProvider);
    final fix = planProteinFix(
      day: i.day!,
      personId: i.personId!,
      weekEntries: entries,
      dishes: dishes,
      people: people,
      allowed: (d) => !hasBlock(checkDish(d, people: people, ingredients: ing, components: comps)),
    );
    if (fix == null) return IssueTile(i);
    final label = fix.isSnack
        ? context.tr('Fix: add ${fix.snack!.name}', 'صلّح: ضيف ${fix.snack!.nameAr ?? fix.snack!.name}')
        : context.tr('Fix: swap to ${fix.swapTo!.name}', 'صلّح: بدّل بـ ${fix.swapTo!.nameAr ?? fix.swapTo!.name}');
    return IssueTile(i, fixLabel: label, onFix: () => _applyFix(fix));
  }

  Future<void> _applyFix(ProteinFix fix) async {
    if (fix.isSnack) {
      await repo.setSlot(fix.day, 'snack', fix.snack!.id);
    } else {
      await repo.setSlot(fix.day, 'dinner', fix.swapTo!.id);
    }
    if (!mounted) return;
    final left = fix.remainingShortG.round();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(left <= 0
          ? context.tr('Protein covered for that day.', 'البروتين كمل لليوم ده.')
          : context.tr('Added. Still $left g short: no single snack in the library covers it. Tap Fix again to swap the dinner.', 'اتضاف. لسه ناقص $left جم: مفيش سناك لوحده يغطيها. دوس صلّح تاني نبدّل العشا.')),
    ));
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.tr('Cancel', 'إلغاء'))), FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action))],
      ),
    );
    return r == true;
  }

  Future<void> _pick(DateTime day, String slot, List<PlanEntry> entries, List<int> swim) async {
    final id = await showDishPicker(context, slot: slot, day: day, weekEntries: entries, swimDays: swim);
    if (id == null) return;
    await repo.setSlot(day, slot, id.isEmpty ? null : id);
  }

  @override
  Widget build(BuildContext context) {
    final week = ref.watch(planWeekProvider);
    final entriesAsync = ref.watch(weekEntriesProvider(week));
    final entries = entriesAsync.value ?? const <PlanEntry>[];
    final dishes = ref.watch(dishesProvider).value ?? const <Dish>[];
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    final swim = ref.watch(swimDaysProvider).value ?? const <int>[];
    final dishById = {for (final d in dishes) d.id: d};
    final issues = [...checkWeek(entries, dishes, swimDays: swim), ...proteinIssues(entries, dishById, people, today: planClock())]..sort(compareIssues);
    final rhythm = weekRhythm(entries, dishes);
    final loc = Localizations.localeOf(context).toLanguageTag();
    final df = DateFormat('d MMM', loc);
    final isThisWeek = week == prepWeekStart(today());
    final days = [for (var i = 0; i < 7; i++) week.add(Duration(days: i))];

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Plan', 'الخطة')),
          Text('${df.format(week)} - ${df.format(week.add(const Duration(days: 6)))}${isThisWeek ? context.tr(' (this week)', ' (الأسبوع ده)') : ''}', style: Theme.of(context).textTheme.bodySmall),
        ]),
        actions: [
          IconButton(tooltip: context.tr('Previous week', 'الأسبوع اللي فات'), icon: const Icon(Icons.chevron_left), onPressed: () => ref.read(planWeekProvider.notifier).shift(-1)),
          if (!isThisWeek) TextButton(onPressed: () => ref.read(planWeekProvider.notifier).set(prepWeekStart(today())), child: Text(context.tr('This week', 'الأسبوع ده'))),
          IconButton(tooltip: context.tr('Next week', 'الأسبوع الجاي'), icon: const Icon(Icons.chevron_right), onPressed: () => ref.read(planWeekProvider.notifier).shift(1)),
        ],
      ),
      body: Column(children: [
        _Banner(
          rhythm: rhythm,
          issues: issues,
          expanded: _showIssues,
          onToggle: () => setState(() => _showIssues = !_showIssues),
          tileFor: (i) => _issueTile(i, entries, dishes, people),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 4),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => context.push(swipeRoute(week)),
              icon: const Icon(Icons.swipe),
              label: Text(context.tr('Plan the week', 'خطط الأسبوع بالسحب')),
            ),
            OutlinedButton.icon(onPressed: () => _draft(week, entries), icon: const Icon(Icons.auto_awesome), label: Text(context.tr('Draft week', 'خطط الأسبوع'))),
            OutlinedButton.icon(
              onPressed: entries.isEmpty
                  ? null
                  : () async {
                      if (await _confirm(context.tr('Clear this week?', 'نمسح الأسبوع ده؟'), context.tr('Planned slots are removed. Cooked, skipped and eaten-out slots stay.', 'الخانات المخططة هتتمسح. الخانات اللي اتطبخت أو اتخطت أو أكل برة هتفضل.'), context.tr('Clear', 'امسح'))) {
                        await repo.clearWeek(week, lockedIds: _lockedIds(entries));
                      }
                    },
              icon: const Icon(Icons.clear_all),
              label: Text(context.tr('Clear', 'امسح')),
            ),
            OutlinedButton.icon(onPressed: () => context.push('/shop'), icon: const Icon(Icons.shopping_cart_outlined), label: Text(context.tr('Shopping', 'التسوق'))),
            OutlinedButton.icon(onPressed: () => context.push('/prep'), icon: const Icon(Icons.timer_outlined), label: Text(context.tr('Prep', 'التحضير'))),
          ]),
        ),
        if (entriesAsync.hasValue) _ConfirmStrip(week: week, entries: entries),
        HouseSaucesRow(week: week),
        BreakfastFlagsRow(entries: entries, dishById: dishById),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            Widget card(DateTime d) => _past(d, _DayCard(
                  day: d,
                  entries: entries.where((e) => e.day == d).toList(),
                  dishById: dishById,
                  people: people,
                  swim: swim,
                  onPick: (slot) => _pick(d, slot, entries, swim),
                  repo: repo,
                  weekDays: days,
                  allEntries: entries,
                  compact: c.maxWidth >= 600,
                ));
            if (c.maxWidth >= 600) {
              final colW = ((c.maxWidth - 16) / 7).clamp(150.0, 400.0);
              return Scrollbar(
                controller: _hScroll,
                thumbVisibility: colW * 7 + 16 > c.maxWidth,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(8),
                  child: SingleChildScrollView(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final d in days) SizedBox(width: colW, child: card(d))]),
                  ),
                ),
              );
            }
            return ListView(padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 24), children: [for (final d in days) card(d)]);
          }),
        ),
      ]),
    );
  }
}

/// "Confirmed" chip, or the amber banner when the plan changed after confirming.
class _ConfirmStrip extends ConsumerStatefulWidget {
  final DateTime week;
  final List<PlanEntry> entries;
  const _ConfirmStrip({required this.week, required this.entries});

  @override
  ConsumerState<_ConfirmStrip> createState() => _ConfirmStripState();
}

class _ConfirmStripState extends ConsumerState<_ConfirmStrip> {
  bool _busy = false;

  Future<void> _update() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final msg = context.tr('Shopping list updated', 'قائمة التسوق اتحدثت');
    try {
      await ref.read(swipeRepositoryProvider).refreshShopping(widget.week, includeBuffer: ref.read(shopUiProvider).buffer);
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stamp = ref.watch(confirmStampProvider(widget.week));
    if (stamp == null) return const SizedBox.shrink();
    if (stamp.hash == planHash(widget.entries)) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
          child: Chip(
            avatar: const Icon(Icons.check_circle, size: 18, color: AppColors.herb),
            label: Text(context.tr('Confirmed', 'متأكد')),
          ),
        ),
      );
    }
    return Material(
      color: AppColors.saffron.withValues(alpha: 0.22),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 8, 6),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.saffron),
          const SizedBox(width: 8),
          Expanded(child: Text(context.tr('Plan changed after confirming — update shopping list', 'الخطة اتغيرت بعد التأكيد — حدّث قائمة التسوق'), style: const TextStyle(fontWeight: FontWeight.w600))),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _busy ? null : _update,
            child: Text(context.tr('Update', 'حدّث')),
          ),
        ]),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final WeekRhythm rhythm;
  final List<RuleIssue> issues;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget Function(RuleIssue) tileFor;
  const _Banner({required this.rhythm, required this.issues, required this.expanded, required this.onToggle, required this.tileFor});

  @override
  Widget build(BuildContext context) {
    final worst = issues.isEmpty ? null : issues.first.severity;
    final color = worst == null ? AppColors.herb : severityColor(worst);
    final warns = issues.where((i) => i.severity != Severity.info).length;
    return Material(
      color: color.withValues(alpha: 0.12),
      child: Column(children: [
        InkWell(
          onTap: issues.isEmpty ? null : onToggle,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(worst == null ? Icons.check_circle : severityIcon(worst), color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.isArabic
                      ? '${rhythm.summaryAr} · ${rhythm.carbDays} يوم نشويات${warns > 0 ? ' · $warns للمراجعة' : ''}'
                      : '${rhythm.summary} · ${rhythm.carbDays} carb day${rhythm.carbDays == 1 ? '' : 's'}${warns > 0 ? ' · $warns to check' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              if (issues.isNotEmpty) Icon(expanded ? Icons.expand_less : Icons.expand_more),
            ]),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
            child: Column(children: [for (final i in issues) tileFor(i)]),
          ),
      ]),
    );
  }
}

class _DayCard extends StatelessWidget {
  final DateTime day;
  final List<PlanEntry> entries;
  final Map<String, Dish> dishById;
  final List<Person> people;
  final List<int> swim;
  final void Function(String slot) onPick;
  final PlanRepository repo;
  final List<DateTime> weekDays;
  final List<PlanEntry> allEntries;
  final bool compact;
  const _DayCard({
    required this.day,
    required this.entries,
    required this.dishById,
    required this.people,
    required this.swim,
    required this.onPick,
    required this.repo,
    required this.weekDays,
    required this.allEntries,
    required this.compact,
  });

  PlanEntry? _entry(String slot) {
    for (final e in entries) {
      if (e.slot == slot) return e;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isToday = day == today();
    double himK = 0, himP = 0, herK = 0, herP = 0;
    for (final e in entries) {
      if (e.status == 'skipped') continue;
      final d = e.dishId == null ? null : dishById[e.dishId];
      if (d == null) continue;
      final him = himPlate(d), her = herPlate(d);
      himK += him.kcal;
      himP += him.proteinG;
      herK += her.kcal;
      herP += her.proteinG;
    }
    Person? p(String id) => people.where((x) => x.id == id).firstOrNull;
    final himMax = p('him')?.kcalMax;
    final himPerson = p('him'), herPerson = p('her');
    final himShort = himPerson == null ? null : proteinShortfall(entries, dishById, himPerson);
    final herShort = herPerson == null ? null : proteinShortfall(entries, dishById, herPerson);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpace.radius), side: isToday ? const BorderSide(color: AppColors.ember, width: 2) : BorderSide.none),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat(compact ? 'EEE d' : 'EEEE d MMM', Localizations.localeOf(context).toLanguageTag()).format(day), style: Theme.of(context).textTheme.titleMedium?.copyWith(color: isToday ? AppColors.ember : null)),
          if (himK > 0 || herK > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Wrap(spacing: 8, children: [
                Text.rich(TextSpan(style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), children: [
                  TextSpan(
                      text: context.tr('Abdelrahman ${himK.round()} kcal', 'عبد الرحمن ${himK.round()} سعرة'),
                      style: TextStyle(color: himMax != null && himK > himMax ? AppColors.chili : AppColors.him)),
                  TextSpan(
                      text: context.tr(' · ${himP.round()} g', ' · ${himP.round()} جم'),
                      style: TextStyle(color: himShort != null ? AppColors.saffron : AppColors.him)),
                ])),
                Text.rich(TextSpan(style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), children: [
                  TextSpan(text: context.tr('Reem ${herK.round()} kcal', 'ريم ${herK.round()} سعرة'), style: const TextStyle(color: AppColors.her)),
                  TextSpan(
                      text: context.tr(' · ${herP.round()} g', ' · ${herP.round()} جم'),
                      style: TextStyle(color: herShort != null ? AppColors.saffron : AppColors.her)),
                ])),
              ]),
            ),
          for (final slot in [..._slots, if (_entry('lunch') != null) 'lunch'])
            _SlotTile(
              day: day,
              slot: slot,
              entry: _entry(slot),
              dish: _entry(slot)?.dishId == null ? null : dishById[_entry(slot)!.dishId],
              onPick: () => onPick(slot),
              repo: repo,
              weekDays: weekDays,
              carbCount: allEntries.where((x) => x.slot == 'dinner' && x.carbDay && x.status != 'skipped').length,
              hasReheat: slot == 'dinner' &&
                  allEntries.any((r) =>
                      r.slot == 'lunch' && isReheatEntry(r) && r.dishId == _entry('dinner')?.dishId && r.day == day.add(const Duration(days: 1))),
            ),
        ]),
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  final DateTime day;
  final String slot;
  final PlanEntry? entry;
  final Dish? dish;
  final VoidCallback onPick;
  final PlanRepository repo;
  final List<DateTime> weekDays;
  final bool hasReheat;

  /// Dinners of the week already flagged as carb days (the rule is 2-3 a week).
  final int carbCount;
  const _SlotTile({required this.day, required this.slot, required this.entry, required this.dish, required this.onPick, required this.repo, required this.weekDays, this.carbCount = 0, this.hasReheat = false});

  Future<void> _openMenu(BuildContext context, PlanEntry e) async {
    final loc = Localizations.localeOf(context).toLanguageTag();
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        Widget head(String t) => Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 4),
              child: Text(t, style: Theme.of(ctx).textTheme.labelLarge?.copyWith(color: Colors.grey.shade600)),
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
                child: Text(dish != null ? dishTitle(ctx, dish!) : (e.freeText ?? ''), style: Theme.of(ctx).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              ListTile(leading: const Icon(Icons.swap_horiz), title: Text(ctx.tr('Change dish', 'غيّر الطبق')), onTap: () => Navigator.pop(ctx, 'change')),
              if (dish != null) ListTile(leading: const Icon(Icons.open_in_new), title: Text(ctx.tr('Open dish', 'افتح الطبق')), onTap: () => Navigator.pop(ctx, 'open')),
              if (slot == 'dinner')
                ListTile(
                  leading: const Icon(Icons.grain),
                  title: Text(e.carbDay ? ctx.tr('Remove carb day', 'شيل يوم النشويات') : ctx.tr('Make it a carb day', 'خليه يوم نشويات')),
                  onTap: () => Navigator.pop(ctx, 'carb'),
                ),
              if (slot == 'dinner' && dish != null && isReheatOk(dish!))
                ListTile(
                  leading: const Icon(Icons.restaurant_menu),
                  title: Text(hasReheat ? ctx.tr('Remove next-day lunch', 'شيل غدا بكره') : ctx.tr('Cook once, eat twice', 'اطبخ مرة وكُل مرتين')),
                  subtitle: Text(hasReheat ? '' : ctx.tr('Adds a lunch box for the next day and scales shopping and prep by 4/3', 'بيضيف علبة غدا المكتب بكره وبيكبّر التسوق والتحضير 4/3')),
                  onTap: () => Navigator.pop(ctx, hasReheat ? 'unreheat' : 'reheat'),
                ),
              const Divider(),
              head(ctx.tr('Status', 'الحالة')),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final s in _entryStatuses)
                    ChoiceChip(
                      label: Text(tlabel(ctx, s)),
                      selected: e.status == s,
                      selectedColor: statusFor(s).withValues(alpha: 0.25),
                      onSelected: (_) => Navigator.pop(ctx, 'status:$s'),
                    ),
                ]),
              ),
              const Divider(),
              head(ctx.tr('Swap with', 'بدّل مع')),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final d in weekDays.where((d) => d != day))
                    ActionChip(label: Text(DateFormat('EEE d', loc).format(d)), onPressed: () => Navigator.pop(ctx, 'swap:${d.toIso8601String()}')),
                ]),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.chili),
                title: Text(ctx.tr('Clear slot', 'امسح الخانة'), style: const TextStyle(color: AppColors.chili)),
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
              const SizedBox(height: 8),
            ]),
          ),
        );
      },
    );
    if (v == null) return;
    if (v == 'change') {
      onPick();
    } else if (v == 'open' && dish != null) {
      if (context.mounted) context.push('/library/dish/${dish!.id}');
    } else if (v == 'carb') {
      if (!e.carbDay && carbCount >= 3) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Already 3 carb days this week. Remove one first.', 'فيه 3 أيام نشويات الأسبوع ده. شيل واحد الأول.'))));
        }
        return;
      }
      await repo.setCarbDay(e.id, !e.carbDay);
    } else if (v == 'reheat') {
      final ok = await repo.cookOnceEatTwice(e);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('The lunch slot tomorrow is already taken.', 'خانة غدا بكره مشغولة.'))));
      }
    } else if (v == 'unreheat') {
      await repo.removeReheat(e);
    } else if (v == 'clear') {
      await repo.setSlot(day, slot, null);
    } else if (v.startsWith('status:')) {
      await repo.setStatus(e.id, v.substring(7));
    } else if (v.startsWith('swap:')) {
      await repo.swapDays(day, DateTime.parse(v.substring(5)), slot);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final filled = e != null && (dish != null || e.freeText != null);
    final title = (dish == null ? null : dishTitle(context, dish!)) ?? e?.freeText ?? context.tr('Add ${slot}', 'ضيف ${tlabel(context, slot)}');
    final done = e != null && e.status != 'planned';

    Widget tile = Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 8),
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: filled ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5) : null,
        border: filled ? null : Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tlabel(context, slot), style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            Tooltip(message: title, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: filled ? FontWeight.w600 : FontWeight.normal, color: filled ? null : Colors.grey.shade600, decoration: e?.status == 'skipped' ? TextDecoration.lineThrough : null))),
            if (filled)
              Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (done) _MiniChip(tlabel(context, e.status), statusFor(e.status)),
                if (e.carbDay) _MiniChip(context.tr('Carb day', 'يوم نشويات'), AppColors.saffron),
              ]),
          ]),
        ),
        if (filled)
          IconButton(
            tooltip: context.tr('Slot options', 'خيارات الخانة'),
            icon: const Icon(Icons.more_vert),
            onPressed: () => _openMenu(context, e),
          )
        else
          const Icon(Icons.add, color: Colors.grey),
      ]),
    );

    tile = InkWell(borderRadius: BorderRadius.circular(12), onTap: filled && dish != null && done ? () => context.push('/library/dish/${dish!.id}') : onPick, child: tile);

    return DragTarget<_Drag>(
      onWillAcceptWithDetails: (d) => d.data.slot == slot && d.data.day != day,
      onAcceptWithDetails: (d) => repo.swapDays(d.data.day, day, slot),
      builder: (context, cand, _) {
        final hover = cand.isNotEmpty;
        final body = DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: hover ? Border.all(color: AppColors.ember, width: 2) : null),
          child: tile,
        );
        if (!filled) return body;
        return LongPressDraggable<_Drag>(
          data: _Drag(day, slot),
          feedback: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            child: Container(padding: const EdgeInsets.all(12), width: 200, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis)),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: body),
          child: body,
        );
      },
    );
  }
}

Color statusFor(String s) => switch (s) {
      'cooked' => AppColors.herb,
      'skipped' => Colors.grey,
      'eaten_out' => AppColors.him,
      _ => Colors.blueGrey,
    };

class _MiniChip extends StatelessWidget {
  final String text;
  final Color color;
  const _MiniChip(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10), border: Border.all(color: color)),
        child: Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
      );
}
