// Exercise detail dialog: animated demo (hosted GIF, placeholder when missing), cues, and a YouTube search.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/tap_guard.dart';
import '../../core/media/media.dart';
import 'train_i18n.dart';

Uri exerciseSearchUri(Exercise e) => Uri.https('www.youtube.com', '/results', {'search_query': '${e.name} form'});

Future<void> showExerciseInfo(BuildContext context, Exercise e) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(exName(c, e)),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            ExerciseDemo(exerciseId: e.id),
            const SizedBox(height: 12),
            if ((e.cues ?? '').isNotEmpty) Text(e.cues!),
            if ((e.cues ?? '').isNotEmpty) const SizedBox(height: 8),
            Text(exhaleCue(c)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.play_circle_outline),
              label: Text(c.tr('Watch how', 'شاهد الطريقة')),
              onPressed: () async {
                final messenger = ScaffoldMessenger.maybeOf(c);
                final failed = c.tr('Could not open the video search', 'تعذر فتح البحث عن الفيديو');
                try {
                  final ok = await launchUrl(exerciseSearchUri(e), mode: LaunchMode.externalApplication);
                  if (!ok) messenger?.showSnackBar(SnackBar(content: Text(failed)));
                } catch (_) {
                  messenger?.showSnackBar(SnackBar(content: Text(failed)));
                }
              },
            ),
          ]),
        ),
        actions: [FilledButton(onPressed: () => popOnce(c), child: Text(c.tr('OK', 'تمام')))],
      ),
    );
