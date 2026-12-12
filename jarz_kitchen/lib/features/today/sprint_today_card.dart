// Today card for the sprint cycle: "Sprint 01 ends <date> - see your review" from 3 days before the
// end until 7 days after it, or "Start your next sprint" when no sprint is running or planned.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../coach/sprint.dart';
import '../coach/sprint_repository.dart';
import '../track/track_widgets.dart' show fmtDate;

class SprintTodayCard extends ConsumerWidget {
  const SprintTodayCard({super.key, this.now});

  /// For tests; the current time when null.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sprints = ref.watch(sprintListProvider);
    final card = sprintTodayCard(now ?? DateTime.now(), sprints);
    switch (card.kind) {
      case SprintCardKind.none:
        return const SizedBox.shrink();
      case SprintCardKind.ending:
        final s = card.sprint!;
        final end = fmtDate(context, 'EEE d MMM', s.end);
        final ended = (now ?? DateTime.now()).isAfter(s.end);
        return Card(
          child: ListTile(
            minVerticalPadding: 12,
            leading: const Icon(Icons.flag_outlined),
            title: Text(ended
                ? context.tr('${s.name} ended $end — see your review', '${s.name} خلص $end — شوف مراجعتك')
                : context.tr('${s.name} ends $end — see your review', '${s.name} بيخلص $end — شوف مراجعتك')),
            trailing: const Icon(Icons.chevron_right),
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
