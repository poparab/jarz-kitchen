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
  const MonthPlanCard({super.key, required this.month, required this.budget});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr('Month plan · $monthDinnerQuota dinners', 'خطة الشهر · $monthDinnerQuota عشا'), style: tt.titleMedium),
            const SizedBox(height: AppSpace.xs),
            Text(
              context.tr(
                '${fmtInt(context, month.stocked)} frozen + ${fmtInt(context, month.planned)} planned of ${fmtInt(context, month.quota)}. '
                    'Fish and shrimp can stay weekly-fresh from the fish shop; frozen raw seafood thaws the night before only.',
                '${fmtInt(context, month.stocked)} متجمد + ${fmtInt(context, month.planned)} مخطط من ${fmtInt(context, month.quota)}. '
                    'السمك والجمبري ممكن يفضلوا طازة كل أسبوع من محل السمك؛ السي فود النيء المتجمد بيتفك ليلة الاستخدام بس.',
              ),
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpace.s),
            LinearProgressIndicator(value: month.coverage, minHeight: 6),
            const SizedBox(height: AppSpace.s),
            for (final r in month.rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(r.protein.label(ar))),
                    Text(
                      context.tr(
                        '${fmtInt(context, r.stocked)} stocked · ${fmtInt(context, r.planned)} planned · need ${fmtInt(context, r.remaining)} of ${fmtInt(context, r.quota)}'
                            '${r.braises > 0 ? ' · ${fmtInt(context, r.braises)} braise' : ''}',
                        '${fmtInt(context, r.stocked)} موجود · ${fmtInt(context, r.planned)} مخطط · ناقص ${fmtInt(context, r.remaining)} من ${fmtInt(context, r.quota)}'
                            '${r.braises > 0 ? ' · ${fmtInt(context, r.braises)} طاجن' : ''}',
                      ),
                      style: tt.bodySmall?.copyWith(
                        color: r.covered ? AppColors.herb : (r.protein.freshWeeklyOk ? cs.onSurfaceVariant : null),
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: AppSpace.l),
            SessionBudgetBar(budget: budget),
          ],
        ),
      ),
    );
  }
}

class SessionBudgetBar extends StatelessWidget {
  final SessionBudget budget;
  const SessionBudgetBar({super.key, required this.budget});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ok = budget.withinTarget;
    final color = ok ? AppColors.herb : AppColors.saffron;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(ok ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded, color: color, size: 20),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(
                budget.isEmpty
                    ? context.tr('Session budget: pick bags to see your time (target 3–4 h)', 'ميزانية الجلسة: اختار أكياس عشان تشوف الوقت (الهدف 3–4 ساعات)')
                    : context.tr(
                        'Session ~${_hm(context, budget.wallMin)} of 3–4 h target',
                        'الجلسة ~${_hm(context, budget.wallMin)} من هدف 3–4 ساعات',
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
              '${_hm(context, budget.activeMin)} hands-on · ${_hm(context, budget.passiveMin)} passive (braise pots overlap other work)'
                  '${ok ? '' : ' · over budget: split into two sessions or trim the plan'}',
              '${_hm(context, budget.activeMin)} شغل يدوي · ${_hm(context, budget.passiveMin)} انتظار (الطواجن بتتطبخ وإنت بتجهز الباقي)'
                  '${ok ? '' : ' · فوق الميزانية: قسّمها جلستين أو قلّل الخطة'}',
            ),
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            context.tr('Order: ', 'الترتيب: ') +
                [for (final (w, m) in budget.order) '${w.label(ar)} (${fmtInt(context, m)}${context.tr(' min', ' د')})'].join('  →  '),
            style: tt.bodySmall,
          ),
        ],
      ],
    );
  }
}
