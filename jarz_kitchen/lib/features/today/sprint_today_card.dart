// Today card for the sprint cycle: "Sprint 01 ends <date> - see your review" from 3 days before the
// end until 7 days after it, or "Start your next sprint" when no sprint is running or planned.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/settings_repo.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart' show dbProvider;
import '../coach/sprint.dart';
import '../coach/sprint_repository.dart';
import '../coach/sprint_screen.dart' show sprintName;
import '../../core/clock.dart';
import '../track/track_widgets.dart' show fmtDate;

/// Local setting: the user closed the "see your review" card of this sprint (R3-B7). Not shared.
String sprintReviewDismissedKey(String sprintId) => 'app.sprintReviewDismissed.$sprintId';

class SprintTodayCard extends ConsumerWidget {
  const SprintTodayCard({super.key, this.now});

  /// For tests; the current time when null.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sprints = ref.watch(sprintListProvider);
    final DateTime at = now ?? ref.watch(clockProvider);
    final dismissed = <String>{
      for (final sp in sprints)
        if ((ref.watch(settingProvider(sprintReviewDismissedKey(sp.id))).value ?? '') == '1') sp.id
    };
    final card = sprintTodayCard(at, sprints, dismissed: dismissed);
    switch (card.kind) {
      case SprintCardKind.none:
        return const SizedBox.shrink();
      case SprintCardKind.ending:
        final s = card.sprint!;
        final end = fmtDate(context, 'EEE d MMM', s.end);
        final name = sprintName(context, s);
        final t = DateTime(at.year, at.month, at.day);
        final title = t.isAfter(s.end)
            ? context.tr('$name ended $end — see your review', '$name خلص $end — شوف مراجعتك')
            : t == s.end
                ? context.tr('$name ends today — see your review', '$name بيخلص النهارده — شوف مراجعتك')
                : context.tr('$name ends $end — see your review', '$name بيخلص $end — شوف مراجعتك');
        final dayNo = sprintDayNumber(s, at);
        return Card(
          child: ListTile(
            minVerticalPadding: 12,
            leading: const Icon(Icons.flag_outlined),
            title: Text(title),
            subtitle: dayNo == null ? null : Text(context.tr('Day $dayNo of ${sprintDays(s)}', 'يوم $dayNo من ${sprintDays(s)}')),
            trailing: IconButton(
              tooltip: context.tr('Dismiss', 'إخفاء'),
              icon: const Icon(Icons.close),
              onPressed: () => setSetting(ref.read(dbProvider), sprintReviewDismissedKey(s.id), '1'),
            ),
            onTap: () => context.push('/coach/sprint/${s.id}'),
          ),
        );
      case SprintCardKind.startNext:
        return Card(
          child: ListTile(
            minVerticalPadding: 12,
            leading: const Icon(Icons.flag_outlined),
            title: Text(context.tr('Start your next sprint', 'ابدأ السبرنت الجاي')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/coach/sprint-new${card.sprint == null ? '' : '?after=${card.sprint!.id}'}'),
          ),
        );
    }
  }
}
