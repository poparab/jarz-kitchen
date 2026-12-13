// The "Fix" button of a protein warning: what it says, and the feedback after a tap.
import '../../core/widgets/snack_on_navigation.dart' show showUndoSnackBar;
import 'package:flutter/material.dart';

import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/tap_guard.dart';
import '../library/library_widgets.dart';
import 'rules/protein_fix.dart';

/// Button text: says what changes, and warns when a swap changes the week's protein counts.
String fixButtonLabel(BuildContext c, ProteinFix fix) {
  if (fix.isSnack) {
    return c.tr('Fix: add ${fix.snack!.name}', 'صلّح: ضيف ${fix.snack!.nameAr ?? fix.snack!.name}');
  }
  final base = c.tr('Fix: swap to ${fix.swapTo!.name}', 'صلّح: بدّل بـ ${fix.swapTo!.nameAr ?? fix.swapTo!.name}');
  if (!fix.changesType) return base;
  final to = tlabel(c, fix.swapTo!.proteinType ?? '');
  final from = tlabel(c, fix.swapFrom!.proteinType ?? '');
  return '$base\n${c.tr('$to for $from changes the week counts', '$to بدل $from بيغيّر عدد الأسبوع')}';
}

/// Runs a Fix with feedback: a swap asks first (it removes a dish the user placed), then
/// [apply] runs and a snackbar says what changed with an Undo that calls [undo].
Future<void> runFix(
  BuildContext context,
  ProteinFix fix, {
  required Future<void> Function() apply,
  required Future<void> Function() undo,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final day = fmtDate(context, 'EEE', fix.day);
  final undoLabel = context.tr('Undo', 'تراجع');
  final left = fix.remainingShortG.round();
  final String done;
  if (fix.isSnack) {
    final n = context.isArabic ? (fix.snack!.nameAr ?? fix.snack!.name) : fix.snack!.name;
    done = context.tr('Added $n as $day snack', 'اتضاف $n كسناك $day');
  } else {
    final n = context.isArabic ? (fix.swapTo!.nameAr ?? fix.swapTo!.name) : fix.swapTo!.name;
    done = context.tr('Swapped $day dinner to $n', 'اتبدّل عشا $day لـ $n');
    final from = context.isArabic ? (fix.swapFrom!.nameAr ?? fix.swapFrom!.name) : fix.swapFrom!.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.tr('Swap the $day dinner?', 'نبدّل عشا $day؟')),
        content: Text(c.tr('$from goes out and $n comes in.', '$from هيتشال و$n هيدخل.')),
        actions: [
          TextButton(onPressed: () => popOnce(c, false), child: Text(c.tr('Cancel', 'إلغاء'))),
          FilledButton.tonal(onPressed: () => popOnce(c, true), child: Text(c.tr('Swap', 'بدّل'))),
        ],
      ),
    );
    if (ok != true) return;
  }
  await apply();
  final tail = left > 0 ? context.tr('. Still $left g short', '. لسه ناقص $left جم') : '';
  showUndoSnackBar(
      messenger,
      SnackBar(
        content: Text('$done$tail'),
        action: SnackBarAction(label: undoLabel, onPressed: () => undo()),
        duration: const Duration(seconds: 6),
      ));
}

/// Shown instead of a Fix button when nothing is left to try.
String noFixLeftText(BuildContext c) => c.tr('No fix left: add a snack', 'مفيش تصليح تاني: ضيف سناك');
