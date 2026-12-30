// The one-tap "Fill and confirm" button of Today (plan-next-week card and the empty dinner card).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/fmt.dart' show fmtDate, fmtInt;
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/sync/sync_providers.dart';
import '../../core/widgets/tap_guard.dart';
import '../planner/quick_fill.dart';
import '../planner/starter_menu.dart';
import '../shop/shop_repository.dart' show shopUiProvider, shopWeekProvider;

class QuickFillButton extends ConsumerStatefulWidget {
  const QuickFillButton({super.key, required this.week, required this.label});

  /// The Friday of the week to fill.
  final DateTime week;
  final String label;

  @override
  ConsumerState<QuickFillButton> createState() => _QuickFillButtonState();
}

class _QuickFillButtonState extends ConsumerState<QuickFillButton> {
  final _guard = OnceGuard();
  bool _busy = false;

  Future<void> _run() => _guard.run(() async {
        setState(() => _busy = true);
        // The card this button sits in goes away once the week is filled: take what the message needs now.
        final host = Navigator.of(context, rootNavigator: true).context;
        final messenger = ScaffoldMessenger.of(context);
        final router = GoRouter.maybeOf(context);
        final shopWeek = ref.read(shopWeekProvider.notifier);
        final shownShopWeek = ref.read(shopWeekProvider);
        final db = ref.read(dbProvider);
        final buffer = ref.read(shopUiProvider).buffer;
        final menu = ref.read(starterMenuProvider.future);
        final sync = ref.read(syncControllerProvider.notifier);
        try {
          // The other phone may have filled this week already: fetch that first, but do not make him wait when offline.
          await sync.syncNow().timeout(const Duration(seconds: 8), onTimeout: () {});
          final r = await fillAndConfirmWeek(db, widget.week, menu: await menu, includeBuffer: buffer);
          if (!host.mounted) return;
          messenger.showSnackBar(SnackBar(
            key: const Key('quick-fill-result'),
            duration: const Duration(seconds: 10),
            persist: false,
            content: Text(quickFillMessage(host, r)),
            action: !r.confirmed
                ? null
                : SnackBarAction(
                    label: host.tr('Shopping list', 'قائمة التسوق'),
                    onPressed: () {
                      shopWeek.shift(daysBetweenDates(shownShopWeek, r.week) ~/ 7);
                      router?.push('/plan/shopping');
                    },
                  ),
          ));
        } catch (e) {
          debugPrint('quick fill failed: $e');
          if (host.mounted) {
            messenger.showSnackBar(SnackBar(content: Text(host.tr('Could not fill the week. Try again.', 'معرفناش نملا الأسبوع. جرّب تاني.'))));
          }
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      });

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 56), // grows with large text
        child: FilledButton.icon(
          key: const Key('quick-fill'),
          onPressed: _busy ? null : _run,
          icon: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Icon(Icons.auto_awesome),
          label: Text(widget.label, textAlign: TextAlign.center),
        ),
      );
}

/// What the snackbar says: what was filled, and by name every day that stayed empty.
String quickFillMessage(BuildContext c, QuickFillResult r) {
  if (!r.confirmed) return c.tr('No dishes to fill the week with. Add dishes to the library first.', 'مفيش أطباق نملا بيها الأسبوع. ضيف أطباق للمكتبة الأول.');
  final done = r.dinners + r.breakfasts == 0
      ? c.tr('Week confirmed: shopping list and prep are ready.', 'الأسبوع اتأكد: قائمة التسوق والتحضير جاهزين.')
      : c.tr('Week confirmed: ${r.dinners} dinners and ${r.breakfasts} breakfasts added.',
          'الأسبوع اتأكد: ضفنا ${fmtInt(c, r.dinners)} عشا و${fmtInt(c, r.breakfasts)} فطار.');
  if (r.empty.isEmpty) return done;
  final missing = [
    for (final e in r.empty)
      '${fmtDate(c, 'EEE d', e.day)} ${e.slot == 'dinner' ? c.tr('dinner', 'العشا') : c.tr('breakfast', 'الفطار')}'
  ].join(c.tr(', ', '، '));
  return '$done ${c.tr('Still empty: $missing.', 'لسه فاضي: $missing.')}';
}
