import 'package:flutter/material.dart';
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../planner/rules/household_rules.dart' show weeknightTargetActiveMin;

/// The whole time when it is clearly more than the hands-on time (5+ min more), else null.
int? clearTotalMin(int active, int? total) => total != null && total - active >= 5 ? total : null;

/// Best known whole time of a dinner: the dish's total, the longest fire step, or active + hands-off wait.
int? dishTotalMin(Dish? dish, ServiceCard? card) {
  final a = card?.activeMin ?? dish?.activeMin ?? 0;
  var t = dish?.totalMin ?? 0;
  for (final f in card?.fire ?? const <FireStep>[]) {
    final end = f.atMin + (f.minutes ?? 0);
    if (end > t) t = end;
  }
  final wait = a + (card?.waitMin ?? 0);
  if (wait > t) t = wait;
  return t > 0 ? t : null;
}

/// "5 min active · 15 min total" (green when active is within the weeknight target), or
/// "≤10 min · 5 min active" when the whole time is about the same.
String activeTimeLabel(BuildContext c, int active, int? total) {
  final t = clearTotalMin(active, total);
  if (t != null) return c.tr('$active min active · $t min total', '$active د شغل فعلي · $t د إجمالي');
  return active <= weeknightTargetActiveMin
      ? c.tr('≤10 min · $active min active', '≤10 د · $active د شغل فعلي')
      : c.tr('$active min active', '$active د شغل فعلي');
}

/// The timer chip used on Today, the Today service sheet and Cook's service tab.
Widget activeTimeChip(BuildContext c, int active, int? total, {bool compact = false}) {
  final good = active <= weeknightTargetActiveMin;
  return Chip(
    avatar: Icon(Icons.timer_outlined, size: 18, color: good ? AppColors.herb : null),
    label: Text(activeTimeLabel(c, active, total)),
    side: good ? const BorderSide(color: AppColors.herb) : null,
    visualDensity: compact ? VisualDensity.compact : null,
  );
}
