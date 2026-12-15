// "Prep fridge": the stock of prepped components (sauces, pickles, rubs...) by use-by date. Jars in the
// fridge come first, jars made to freeze are listed under "In the freezer" with their use-by, and jars
// past their date are shown once as "Expired, bin it" (never as stock).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../library/library_repository.dart';
import 'prep_constants.dart';
import 'prep_stock.dart';

class PrepFridgeScreen extends ConsumerWidget {
  const PrepFridgeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(prepBatchesProvider);
    final names = {for (final c in ref.watch(componentsProvider).value ?? const <Component>[]) c.id: c};
    final repo = ref.read(prepStockRepoProvider);
    final now = ref.watch(todayProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Prep fridge', 'تلاجة التحضير')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/kitchen')),
        actions: [
          IconButton(
            tooltip: context.tr('Prep & storage guide', 'دليل التحضير والتخزين'),
            icon: const Icon(Icons.eco_outlined),
            onPressed: () => context.push('/prep-guide'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(context.tr('Could not load the stock: $e', 'تعذر تحميل المخزون: $e'))),
        data: (rows) {
          if (rows.isEmpty) {
            return EmptyState(
              icon: Icons.kitchen_outlined,
              title: context.tr('Nothing prepped yet', 'مفيش تحضير لسه'),
              message: context.tr('Tick a sauce or pickle in a prep session and its jar shows up here.', 'علّم صوص أو مخلل في جلسة التحضير وهيظهر هنا.'),
              actionLabel: context.tr('Open prep', 'افتح التحضير'),
              onAction: () => context.push('/prep'),
            );
          }
          final expired = expiredBatches(rows, now);
          final live = [for (final b in rows) if (!expired.contains(b)) b];
          final fridge = [for (final b in live) if (b.location != 'freezer') b];
          final freezer = [for (final b in live) if (b.location == 'freezer') b];
          Widget header(String t, int n) => Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, AppSpace.m, 0, AppSpace.xs),
                child: Text('$t ($n)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              );
          Widget card(PrepBatch b) {
            final c = names[b.componentId];
            final title = context.isArabic && (c?.nameAr ?? '').isNotEmpty ? c!.nameAr! : b.name;
            final days = daysBetweenDates(now, b.useBy);
            final color = days < 0 ? AppColors.chili : (days <= useFirstDays ? AppColors.saffron : AppColors.herb);
            final date = fmtDate(context, 'EEE d MMM', b.useBy);
            return Card(
              child: ListTile(
                minVerticalPadding: 12,
                leading: Icon(b.location == 'freezer' ? Icons.ac_unit : Icons.kitchen_outlined, color: color),
                title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${context.tr('${fmtQty(context, b.qtyLeft, b.unit)} of ${fmtQty(context, b.qty, b.unit)} left', 'فاضل ${fmtQty(context, b.qtyLeft, b.unit)} من ${fmtQty(context, b.qty, b.unit)}')}\n'
                  '${days < 0 ? context.tr('Expired, bin it ($date)', 'انتهت، ارميها ($date)') : context.tr('Use by $date', 'تُستخدم قبل $date')}',
                ),
                isThreeLine: true,
                trailing: Wrap(spacing: 0, children: [
                  if (days >= 0)
                    IconButton(
                      tooltip: context.tr('Used up', 'خلصت'),
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: const Icon(Icons.check_circle_outline),
                      onPressed: () => repo.setStatus(b.id, 'used'),
                    ),
                  IconButton(
                    tooltip: context.tr('Discard', 'ارمي'),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.delete_outline, color: AppColors.chili),
                    onPressed: () => repo.setStatus(b.id, 'discarded'),
                  ),
                ]),
              ),
            );
          }

          return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
            if (expired.isNotEmpty) ...[
              header(context.tr('Expired, bin it', 'انتهت، ارميها'), expired.length),
              for (final b in expired) card(b),
            ],
            header(context.tr('In the fridge', 'في التلاجة'), fridge.length),
            if (fridge.isEmpty) Padding(padding: const EdgeInsets.all(AppSpace.s), child: Text(context.tr('Nothing in the fridge.', 'مفيش حاجة في التلاجة.'))),
            for (final b in fridge) card(b),
            if (freezer.isNotEmpty) ...[
              header(context.tr('In the freezer', 'في الفريزر'), freezer.length),
              for (final b in freezer) card(b),
            ],
          ]);
        },
      ),
    );
  }
}
