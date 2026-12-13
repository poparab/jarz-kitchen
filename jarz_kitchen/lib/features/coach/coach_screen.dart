import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/sync/backend.dart';
import '../../core/theme/app_theme.dart';
import '../discover/discover_i18n.dart';
import '../planner/plan_repository.dart';
import '../track/track_widgets.dart' show fmtDate, personLabelOf;
import 'coach_repository.dart';
import 'sprint.dart';
import 'sprint_repository.dart';
import 'sprint_screen.dart' show sprintStatusLabel;
import 'weekly_review.dart';

class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});
  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  late DateTime _week = defaultReviewWeek(ref.read(clockProvider));
  bool _asking = false;

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _ask(WeeklyReview r) async {
    setState(() => _asking = true);
    try {
      await ref.read(coachRepositoryProvider).askCoach(r);
      _snack(context.tr('Coach reply saved to history.', 'رد المدرب اتحفظ في السجل.'));
    } catch (e) {
      if (!mounted) return;
      _snack(e is StateError ? localizedMessage(context, e.message) : context.tr('Coach unavailable: $e', 'المدرب مش متاح: $e'));
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final review = ref.watch(weeklyReviewProvider(_week));
    final backend = ref.watch(backendControllerProvider);
    final ready = backend.status == BackendStatus.ready;
    final history = ref.watch(coachHistoryProvider).value ?? const [];
    final fmt = DateFormat('d MMM', Localizations.localeOf(context).toLanguageTag());
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Coach', 'المدرب'))),
      body: ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
        Row(children: [
          IconButton(tooltip: context.tr('Previous week', 'الأسبوع اللي فات'), onPressed: () => setState(() => _week = DateTime(_week.year, _week.month, _week.day - 7)), icon: const Icon(Icons.chevron_left)),
          Expanded(child: Text(context.tr('${fmt.format(_week)} to ${fmt.format(DateTime(_week.year, _week.month, _week.day + 6))}', '${fmt.format(_week)} إلى ${fmt.format(DateTime(_week.year, _week.month, _week.day + 6))}'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
          IconButton(tooltip: context.tr('Next week', 'الأسبوع الجاي'), onPressed: () => setState(() => _week = DateTime(_week.year, _week.month, _week.day + 7)), icon: const Icon(Icons.chevron_right)),
        ]),
        review.when(
          loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          error: (e, _) => Text(context.tr('Could not build the review: $e', 'مقدرناش نعمل المراجعة: $e')),
          data: (r) => _ReviewCard(
            r: r,
            ready: ready,
            backend: backend,
            asking: _asking,
            onSave: () async {
              await ref.read(coachRepositoryProvider).saveLocal(r);
              _snack(context.tr('Review saved.', 'المراجعة اتحفظت.'));
            },
            onAsk: () => _ask(r),
            onSnack: _snack,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(height: 56, child: FilledButton.icon(onPressed: () => context.go('/plan'), icon: const Icon(Icons.edit_calendar_outlined), label: Text(context.tr('Draft next week', 'خطط الأسبوع الجاي')))),
        const SizedBox(height: 20),
        const _SprintsSection(),
        const SizedBox(height: 20),
        Text(context.tr('History', 'السجل'), style: Theme.of(context).textTheme.titleMedium),
        if (history.isEmpty)
          Padding(padding: const EdgeInsets.all(12), child: Text(context.tr('No saved reviews yet. Save this week\'s review to start the history.', 'مفيش مراجعات محفوظة لسه. احفظ مراجعة الأسبوع ده علشان يبدأ السجل.'))),
        for (final n in history)
          Card(
            child: ExpansionTile(
              // Rows are labelled by their date range, in the app language, so no second week count competes.
              title: Text(n.kind == 'review' ? context.tr('Week of ${fmtDate(context, 'EEE d MMM', n.weekStart)}', 'أسبوع ${fmtDate(context, 'EEE d MMM', n.weekStart)}') : n.title),
              subtitle: Text('${fmt.format(n.weekStart)} · ${_source(context, n.payloadJson)}'),
              childrenPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(n.body)],
            ),
          ),
      ]),
    );
  }

  String _source(BuildContext context, String? p) {
    try {
      return jsonDecode(p ?? '{}')['source'] == 'ai' ? context.tr('Coach AI', 'المدرب الذكي') : context.tr('Local review', 'مراجعة محلية');
    } catch (_) {
      return context.tr('Review', 'مراجعة');
    }
  }
}

class _ReviewCard extends ConsumerWidget {
  const _ReviewCard({required this.r, required this.ready, required this.backend, required this.asking, required this.onSave, required this.onAsk, required this.onSnack});
  final void Function(String) onSnack;
  final WeeklyReview r;
  final bool ready;
  final BackendState backend;
  final bool asking;
  final VoidCallback onSave;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget chip(String t, [Color? c]) => Chip(label: Text(t), backgroundColor: c?.withValues(alpha: 0.15));
    String w(String p) {
      final x = r.weight[p]!;
      final kg = context.tr('kg', 'كجم');
      if (x.changeKg != null) return '${x.latestKg == null ? '' : '${x.latestKg!.toStringAsFixed(1)} $kg · '}${x.changeKg! > 0 ? '+' : ''}${x.changeKg!.toStringAsFixed(1)} $kg';
      if (x.latestKg != null) return context.tr('${x.latestKg!.toStringAsFixed(1)} kg (first weigh-in)', '${x.latestKg!.toStringAsFixed(1)} كجم (أول وزن)');
      return context.tr('no weigh-in', 'مفيش وزن');
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 4, children: [
            chip('${personLabelOf(context, him)} ${w('him')}', AppColors.him),
            chip('${personLabelOf(context, her)} ${w('her')}', AppColors.her),
            chip(context.tr('Dinners ${r.dinnersCooked}/${r.dinnersPlanned}', 'العشا ${r.dinnersCooked}/${r.dinnersPlanned}')),
            chip(context.tr('Keep ${r.keep} · Tweak ${r.tweak} · Drop ${r.drop}', 'نحتفظ ${r.keep} · نعدّل ${r.tweak} · نستبعد ${r.drop}')),
            chip(context.tr('Swims ${r.swims['him']! + r.swims['her']!}', 'السباحة ${r.swims['him']! + r.swims['her']!}')),
          ]),
          const SizedBox(height: 12),
          Text(context.isArabic ? (r.bodyAr ?? r.body) : r.body),
          if (r.swaps.isNotEmpty) _SwapList(swaps: r.swaps, onSnack: onSnack),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: onSave, icon: const Icon(Icons.save_outlined), label: Text(context.tr('Save review', 'احفظ المراجعة')))),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: (ready && !asking) ? onAsk : null,
                icon: const Icon(Icons.psychology_alt_outlined),
                label: Text(asking ? context.tr('Asking...', 'بنسأل...') : context.tr('Ask Coach', 'اسأل المدرب')),
              ),
            ),
          ]),
          if (coachBackendHint(backend, arabic: context.isArabic) case final hint?)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 8),
              child: Row(children: [
                Expanded(child: Text(hint, key: const Key('coach-backend-hint'))),
                TextButton(onPressed: () => context.push('/settings'), child: Text(context.tr('Settings', 'الإعدادات'))),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Swap suggestions with Apply / Apply all, applied to the coming planning week.
class _SwapList extends ConsumerWidget {
  const _SwapList({required this.swaps, required this.onSnack});
  final List<SwapSuggestion> swaps;
  final void Function(String) onSnack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = planningWeekStart(ref.watch(todayProvider));
    final applied = ref.watch(appliedSwapsProvider(week)).value ?? const <String>{};
    bool isDone(SwapSuggestion s) => s.replacementId != null && applied.contains(coachSwapNoteId(week, s.dropDishId, s.replacementId!));
    final open = [for (final s in swaps) if (s.replacementId != null && !isDone(s)) s];
    final weekLabel = fmtDate(context, 'd MMM', week);

    Future<void> apply(List<SwapSuggestion> list) async {
      final changed = await ref.read(planRepositoryProvider).applyCoachSwaps(week, [for (final s in list) (dropDishId: s.dropDishId, replacementId: s.replacementId)]);
      if (!context.mounted) return;
      onSnack(changed > 0
          ? context.tr('Applied — update the shopping list from the Plan tab', 'اتطبّق — حدّث قائمة التسوق من تبويب الخطة')
          : context.tr('Nothing to swap: no planned dish of that kind in the week of $weekLabel.', 'مفيش حاجة تتبدّل: مفيش طبق مخطط من النوع ده في أسبوع $weekLabel.'));
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('Swap suggestions', 'اقتراحات التبديل'), style: Theme.of(context).textTheme.titleSmall),
        Text(context.tr('Applies to planned dishes in the week of $weekLabel. Cooked ones stay.', 'بيتطبّق على الأطباق المخططة في أسبوع $weekLabel. اللي اتطبخ بيفضل زي ما هو.'), style: Theme.of(context).textTheme.bodySmall),
        for (final s in swaps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            minVerticalPadding: 8,
            title: Text(s.replacementName == null ? s.dropName : '${s.dropName} → ${s.replacementName}'),
            subtitle: Text(s.replacementName == null ? context.tr('No same-protein replacement yet', 'مفيش بديل بنفس البروتين لسه') : s.reason),
            trailing: s.replacementId == null
                ? null
                : isDone(s)
                    ? Chip(avatar: const Icon(Icons.check, size: 18), label: Text(context.tr('Applied', 'اتطبّق')))
                    : FilledButton.tonal(style: FilledButton.styleFrom(minimumSize: const Size(72, 48)), onPressed: () => apply([s]), child: Text(context.tr('Apply', 'طبّق'))),
          ),
        if (open.length > 1)
          SizedBox(height: 48, child: FilledButton.icon(onPressed: () => apply(open), icon: const Icon(Icons.done_all), label: Text(context.tr('Apply all', 'طبّق الكل')))),
      ]),
    );
  }
}

class _SprintsSection extends ConsumerWidget {
  const _SprintsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sprints = ref.watch(sprintListProvider);
    final now = ref.watch(clockProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.tr('Sprints', 'السبرنتات'), style: Theme.of(context).textTheme.titleMedium),
      for (final s in sprints.reversed)
        Card(
          child: ListTile(
            minVerticalPadding: 12,
            leading: const Icon(Icons.flag_outlined),
            title: Text(s.name),
            subtitle: Text('${fmtDate(context, 'd MMM y', s.start)} - ${fmtDate(context, 'd MMM y', s.end)} · ${sprintStatusLabel(context, sprintStatus(s, now))}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/coach/sprint/${s.id}'),
          ),
        ),
    ]);
  }
}


/// What the Coach card says when the AI coach cannot be asked (R6-P3). Nothing while the connection is being checked
/// or once it is ready; "connect" only when no backend is configured at all; a configured backend that is signed out or
/// unreachable says so, never "Connect backend".
String? coachBackendHint(BackendState s, {required bool arabic}) {
  if (s.ready || s.checking) return null;
  return switch (s.status) {
    BackendStatus.notConfigured => arabic ? 'اربط السيرفر من الإعدادات علشان تسأل المدرب الذكي.' : 'Connect backend in Settings to ask the AI coach.',
    BackendStatus.signedOut => arabic ? 'سجّل الدخول من الإعدادات علشان تسأل المدرب الذكي.' : 'Sign in from Settings to ask the AI coach.',
    BackendStatus.error => arabic ? 'السيرفر مش بيرد دلوقتي. بص على الإعدادات.' : 'The server is not answering right now. Check Settings.',
    BackendStatus.ready => null,
  };
}
