// Bottom sheet that moves the mid-week sauce session to another weekday (shared setting).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/data/settings_repo.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/widgets/tap_guard.dart';
import 'prep_list.dart';
import 'prep_repository.dart';

/// Lets the user pick the mid-week session day, stores it, and re-plans the reminders.
Future<void> showMidweekDayPicker(BuildContext context, WidgetRef ref) async {
  final current = weekdayOfDayIndex(ref.read(midweekIndexProvider));
  final locale = Localizations.localeOf(context).toLanguageTag();
  final picked = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(ctx.tr('Mid-week sauce day', 'يوم تحضير منتصف الأسبوع'), style: Theme.of(ctx).textTheme.titleMedium),
          subtitle: Text(ctx.tr('Fresh sauces, pickles and dressings for the rest of the week.',
              'صوصات ومخللات ودريسينج طازة لباقي الأسبوع.')),
        ),
        for (final w in midweekPickableWeekdays)
          ListTile(
            minVerticalPadding: 14,
            leading: Icon(w == current ? Icons.radio_button_checked : Icons.radio_button_unchecked),
            title: Text(DateFormat('EEEE', locale).format(DateTime(2024, 1, w))),
            onTap: () => popOnce(ctx, w),
          ),
      ]),
    ),
  );
  if (picked == null || picked == current) return;
  final db = ref.read(dbProvider);
  await setSetting(db, midweekDaySettingKey, '$picked');
  try {
    await PrepRepository(db).refreshMidweekReminders(prepWeekStart(today()));
  } catch (_) {}
}
