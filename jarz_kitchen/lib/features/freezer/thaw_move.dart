import 'package:flutter/material.dart';

import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart' show fmtDate;
import '../../core/l10n/l10n.dart';
import 'freezer_logic.dart';
import 'freezer_repository.dart';

/// The warning sentence of a too-early thaw move (R7-B2), e.g. "Too early: it would keep only until Mon, dinner is
/// Wed. Move it Tue night instead."
String thawWarningText(BuildContext context, ThawWarning w) {
  String d(DateTime x) => fmtDate(context, 'EEE', x);
  final by = d(w.useBy), dinner = d(w.cookDay);
  if (w.moveOn == null) {
    return context.tr('Too early: it would keep only until $by, dinner is $dinner.', 'بدري: هيتحفظ لحد $by بس، والعشاء $dinner.');
  }
  final night = d(w.moveOn!);
  return context.tr('Too early: it would keep only until $by, dinner is $dinner. Move it $night night instead.',
      'بدري: هيتحفظ لحد $by بس، والعشاء $dinner. انقله ليلة $night بدلها.');
}

/// The one thaw move every screen uses: moves the bag, or shows the R7-B2 warning with "Keep frozen" as the default
/// and "Move anyway" as the explicit choice. Returns true when the bag was moved.
Future<bool> moveBagToFridge(BuildContext context, FreezerRepository repo, FreezerBag bag, DateTime today) async {
  final warn = thawWarning(bag, today, cookedDishIds: await repo.cookedDishIds());
  if (warn == null) {
    await repo.moveToFridge(bag.id, now: today);
    return true;
  }
  final anyway = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('thaw-too-early'),
      title: Text(context.tr('Move it to the fridge now?', 'تنقله للتلاجة دلوقتي؟')),
      content: Text(thawWarningText(context, warn)),
      actions: [
        TextButton(key: const Key('thaw-move-anyway'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(context.tr('Move anyway', 'انقله برضه'))),
        FilledButton(key: const Key('thaw-keep-frozen'), autofocus: true, onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.tr('Keep frozen', 'سيبه مجمّد'))),
      ],
    ),
  );
  if (anyway != true) return false;
  await repo.moveToFridge(bag.id, now: today, anyway: true);
  return true;
}
