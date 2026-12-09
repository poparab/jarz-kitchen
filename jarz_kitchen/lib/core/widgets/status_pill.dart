import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Dish status: keep | tweak | drop | want_to_try | active.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final String status;

  static (String, Color) styleFor(String status) => switch (status) {
        'keep' => ('Keep', AppColors.herb),
        'tweak' => ('Tweak', const Color(0xFF8A5F00)),
        'drop' => ('Drop', AppColors.chili),
        'want_to_try' => ('Want to try', AppColors.him),
        'active' => ('Active', AppColors.charcoal),
        _ => (status, AppColors.charcoal),
      };

  static String localizedLabel(BuildContext context, String status) => switch (status) {
        'keep' => context.tr('Keep', 'أبقيه'),
        'tweak' => context.tr('Tweak', 'عدّله'),
        'drop' => context.tr('Drop', 'احذفه'),
        'want_to_try' => context.tr('Want to try', 'عايز أجرّبه'),
        'active' => context.tr('Active', 'شغّال'),
        _ => status,
      };

  @override
  Widget build(BuildContext context) {
    final (_, color) = styleFor(status);
    final label = localizedLabel(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
    );
  }
}
