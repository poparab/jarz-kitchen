// "Prep fridge": the stock of prepped components (sauces, pickles, rubs...) by use-by date.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../library/library_repository.dart';
import 'prep_stock.dart';

class PrepFridgeScreen extends ConsumerWidget {
  const PrepFridgeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(prepBatchesProvider);
    final names = {for (final c in ref.watch(componentsProvider).value ?? const <Component>[]) c.id: c};
    final repo = ref.read(prepStockRepoProvider);
    final df = DateFormat('EEE d MMM', Localizations.localeOf(context).toLanguageTag());
    final now = today();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Prep fridge', 'تلاجة التحضير')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/kitchen')),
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
          return ListView.builder(
            padding: const EdgeInsets.all(AppSpace.m),
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final b = rows[i];
              final c = names[b.componentId];
              final title = context.isArabic && (c?.nameAr ?? '').isNotEmpty ? c!.nameAr! : b.name;
              final days = dateOnly(b.useBy).difference(now).inDays;
              final color = days < 0 ? AppColors.chili : (days <= 2 ? AppColors.saffron : AppColors.herb);
              return Card(
                child: ListTile(
                  minVerticalPadding: 12,
                  leading: Icon(b.location == 'freezer' ? Icons.ac_unit : Icons.kitchen_outlined, color: color),
                  title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${context.tr('${b.qtyLeft.round()} of ${b.qty.round()} ${b.unit} left', 'فاضل ${b.qtyLeft.round()} من ${b.qty.round()} ${b.unit}')}\n'
                    '${days < 0 ? context.tr('Expired ${df.format(b.useBy)}', 'انتهت ${df.format(b.useBy)}') : context.tr('Use by ${df.format(b.useBy)}', 'تُستخدم قبل ${df.format(b.useBy)}')}',
                  ),
                  isThreeLine: true,
                  trailing: Wrap(spacing: 0, children: [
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
            },
          );
        },
      ),
    );
  }
}
