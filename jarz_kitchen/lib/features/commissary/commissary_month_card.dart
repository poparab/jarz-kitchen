// Month plan + session budget cards shown on top of the Commissary screen.
import 'package:flutter/material.dart';

import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'commissary_logic.dart';

String _hm(BuildContext context, int min) {
  final h = min ~/ 60;
  final m = min % 60;
  if (h == 0) return context.tr('${fmtInt(context, m)} min', '${fmtInt(context, m)} د');
  if (m == 0) return context.tr('${fmtInt(context, h)} h', '${fmtInt(context, h)} س');
  return context.tr('${fmtInt(context, h)} h ${fmtInt(context, m)} min', '${fmtInt(context, h)} س ${fmtInt(context, m)} د');
}

class MonthPlanCard extends StatelessWidget {
  final MonthPlan month;
  final SessionBudget budget;
  final List<Sitting>? split;
  final ValueChanged<bool>? onIncludeSeafood;
  const MonthPlanCard({super.key, required this.month, required this.budget, this.split, this.onIncludeSeafood});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final frozenDinners = fmtInt(context, month.quota);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              month.includeSeafood
                  ? context.tr('Month plan · $frozenDinners dinners', 'خطة الشهر · $frozenDinners عشا')
                  : context.tr('Month plan · $frozenDinners frozen dinners', 'خطة الشهر · $frozenDinners عشا متجمد'),
              style: tt.titleMedium,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              context.tr(
                '${fmtInt(context, month.stocked)} frozen + ${fmtInt(context, month.planned)} planned of $frozenDinners.',
                '${fmtInt(context, month.stocked)} متجمد + ${fmtInt(context, month.planned)} مخطط من $frozenDinners.',
              ),
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpace.s),
            LinearProgressIndicator(value: month.coverage, minHeight: 6),
            const SizedBox(height: AppSpace.s),
            for (final r in month.rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.protein.label(ar), style: tt.bodyMedium),
                    Text(
                      context.tr(
                        '${fmtInt(context, r.stocked)} stocked · ${fmtInt(context, r.planned)} planned · need ${fmtInt(context, r.remaining)} of ${fmtInt(context, r.quota)}'
                            '${r.braises > 0 ? ' · ${fmtInt(context, r.braises)} braise' : ''}',
                        '${fmtInt(context, r.stocked)} موجود · ${fmtInt(context, r.planned)} مخطط · ناقص ${fmtInt(context, r.remaining)} من ${fmtInt(context, r.quota)}'
                            '${r.braises > 0 ? ' · ${fmtInt(context, r.braises)} طاجن' : ''}',
                      ),
                      style: tt.bodySmall?.copyWith(color: r.covered ? AppColors.herb : cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            if (!month.includeSeafood)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('Seafood · weekly fresh', 'سي فود · طازة كل أسبوع'), style: tt.bodyMedium),
                    Text(
                      context.tr(
                        '${fmtInt(context, month.seafoodWeeklyFresh)} dinners a month from the fish shop (fish + shrimp / seafood soup), thawed the night before if frozen',
                        '${fmtInt(context, month.seafoodWeeklyFresh)} عشا في الشهر من محل السمك (سمك + جمبري / شوربة بحرية)، وبيتفك ليلتها لو متجمد',
                      ),
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            if (onIncludeSeafood != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: month.includeSeafood,
                onChanged: onIncludeSeafood,
                title: Text(context.tr('Include seafood in the month session', 'ضمّ السي فود لجلسة الشهر')),
                subtitle: Text(context.tr('Off = buy fish and shrimp fresh each week from the fish shop', 'مقفول = اشتري السمك والجمبري طازة كل أسبوع من محل السمك')),
              ),
            const Divider(height: AppSpace.l),
            SessionBudgetBar(budget: budget, split: split),
          ],
        ),
      ),
    );
  }
}

class SessionBudgetBar extends StatelessWidget {
  final SessionBudget budget;
  final List<Sitting>? split;
  const SessionBudgetBar({super.key, required this.budget, this.split});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // an honest estimate, never an over-budget warning (try it for real, then adjust)
    const color = AppColors.herb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.timer_outlined, color: color, size: 20),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(
                budget.isEmpty
                    ? context.tr('Session budget: pick bags to see your time (target 3–4 h)', 'ميزانية الجلسة: اختار أكياس عشان تشوف الوقت (الهدف 3–4 ساعات)')
                    : context.tr(
                        'Session ~${_hm(context, budget.wallMin)} (target 3–4 h, try it for real)',
                        'الجلسة ~${_hm(context, budget.wallMin)} (الهدف 3–4 ساعات، جرّبها فعلاً)',
                      ),
                style: tt.titleSmall?.copyWith(color: budget.isEmpty ? null : color),
              ),
            ),
          ],
        ),
        if (!budget.isEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          LinearProgressIndicator(
            value: (budget.wallMin / sessionBudgetMaxMin).clamp(0.0, 1.0),
            color: color,
            minHeight: 6,
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            context.tr(
              '${_hm(context, budget.activeMin)} hands-on${budget.batchSavedMin > 0 ? ' (−${budget.batchSavedMin} min batching each wave)' : ''} · ${_hm(context, budget.passiveMin)} passive (braise pots overlap other work)',
              '${_hm(context, budget.activeMin)} شغل يدوي${budget.batchSavedMin > 0 ? ' (−${budget.batchSavedMin} د بتجميع كل موجة)' : ''} · ${_hm(context, budget.passiveMin)} انتظار (الطواجن بتتطبخ وإنت بتجهز الباقي)',
            ),
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            context.tr('Order: ', 'الترتيب: ') +
                [for (final (w, m) in budget.order) '${w.label(ar)} (${fmtInt(context, m)}${context.tr(' min', ' د')})'].join('  →  '),
            style: tt.bodySmall,
          ),
          if (split != null) ...[
            const SizedBox(height: AppSpace.s),
            Text(context.tr('Tip: you can split it into two sittings', 'نصيحة: ممكن تقسّمها على جلستين'), style: tt.titleSmall),
            for (var i = 0; i < split!.length; i++)
              Text(
                context.tr('Sitting ${i + 1}: ', 'الجلسة ${i + 1}: ') +
                    split![i].waves.map((w) => w.label(ar)).join(' + ') +
                    ' · ~${_hm(context, split![i].budget.wallMin)}',
                style: tt.bodySmall,
              ),
          ],
        ],
      ],
    );
  }
}
