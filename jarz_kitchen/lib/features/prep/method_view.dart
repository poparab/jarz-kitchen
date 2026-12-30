import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../library/library_widgets.dart' show lineQty;

/// The full method of a cook-ahead job (braise, sauce, soup base), shared by the prep session, the
/// commissary and the dish page.

/// The tasks that carry a written method.
List<PrepTask> tasksWithSteps(Iterable<PrepTask> tasks) => [for (final t in tasks) if (t.steps.isNotEmpty) t];

/// The method tasks behind one row of the session timeline. [key] is "<dishId>:<taskId>". A dish's last
/// step is merged with packing ("... + pack & label", key "<dishId>:pack-<date>"): its method is that of
/// the task whose title starts the row, else of the Friday tasks that have no row of their own.
List<PrepTask> methodTasksFor({required String key, required String title, required List<PrepTask> dishTasks, required Set<String> sessionKeys}) {
  final i = key.indexOf(':');
  if (i < 0) return const [];
  final dishId = key.substring(0, i), taskId = key.substring(i + 1);
  final own = tasksWithSteps(dishTasks.where((t) => t.id == taskId));
  if (own.isNotEmpty || !taskId.startsWith('pack-') || !title.contains(' + pack & label')) return own;
  final merged = [
    for (final t in tasksWithSteps(dishTasks))
      if (t.when != 'cook_day' && t.when != 'at_thaw' && !sessionKeys.contains('$dishId:${t.id}')) t,
  ];
  final named = [for (final t in merged) if (title.startsWith(t.title)) t];
  return named.isNotEmpty ? named : [for (final t in merged) if (t.when == 'friday') t];
}

String _stepMeta(BuildContext c, CookStep s) =>
    [if (s.minutes != null) c.tr('${s.minutes} min', '${s.minutes} دقيقة'), if (s.tempC != null) '\u200E${s.tempC} °C\u200E'].join(' · ');

/// Numbered steps with minutes and temperature, in the app language.
class MethodSteps extends StatelessWidget {
  final List<CookStep> steps;
  const MethodSteps(this.steps, {super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(radius: 16, child: Text('${i + 1}', textScaler: TextScaler.noScaling)),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  context.isArabic && (steps[i].textAr ?? '').isNotEmpty ? steps[i].textAr! : steps[i].text,
                  style: tt.bodyLarge?.copyWith(fontSize: 18, height: 1.35),
                ),
                if (_stepMeta(context, steps[i]).isNotEmpty)
                  Text(_stepMeta(context, steps[i]), style: tt.titleSmall?.copyWith(color: AppColors.ember)),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

/// "How to make it" button (48 dp) that opens [showMethodSheet].
class MethodButton extends StatelessWidget {
  final VoidCallback onPressed;
  const MethodButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 12)),
        onPressed: onPressed,
        icon: const Icon(Icons.menu_book_outlined),
        label: Text(context.tr('How to make it', 'طريقة العمل')),
      );
}

/// The whole method in a sheet: ingredients for the batch ([meals] dinners of the full table), then the
/// steps of each task. With [onSet] the sheet ends with a Done / Not done button for the task.
Future<void> showMethodSheet(
  BuildContext context, {
  required String title,
  required List<PrepTask> tasks,
  required List<IngredientLine> lines,
  required Map<String, String> namesAr,
  int meals = 1,
  bool breakfast = false,
  bool done = false,
  VoidCallback? onSet,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        builder: (context, sc) {
          final ar = context.isArabic;
          final tt = Theme.of(context).textTheme;
          final big = tt.bodyLarge?.copyWith(fontSize: 18);
          return ListView(controller: sc, padding: const EdgeInsets.all(AppSpace.m), children: [
            Text(title, style: tt.headlineSmall),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: AppSpace.m),
              Text(context.tr('Ingredients', 'المكونات'), style: tt.titleLarge),
              Text(
                meals > 1
                    ? breakfast
                        ? context.tr('For $meals breakfasts, both of you', 'لـ$meals فطارات، ليكم انتوا الاتنين')
                        : context.tr('For $meals meals, full table', 'لـ$meals وجبات، للسفرة كلها')
                    : breakfast
                        ? context.tr('One breakfast for both of you (2 portions)', 'فطار واحد ليكم انتوا الاتنين (حصتين)')
                        : context.tr('Full table (3 portions)', 'السفرة كلها (3 حصص)'),
                style: tt.bodyMedium,
              ),
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        [l.nameIn(ar, namesAr), if (((ar ? l.noteAr : l.note) ?? '').isNotEmpty) '(${ar ? l.noteAr : l.note})'].join(' '),
                        style: big,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s),
                    Expanded(
                      flex: 2,
                      child: Text(
                        lineQty(context, l.qty == null ? null : l.qty! * meals, l.unit),
                        textAlign: TextAlign.end,
                        style: big?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ]),
                ),
            ],
            for (final t in tasks) ...[
              const SizedBox(height: AppSpace.m),
              Text(ar && (t.titleAr ?? '').isNotEmpty ? t.titleAr! : t.title, style: tt.titleLarge),
              if (meals > 1 && identical(t, tasks.first))
                Container(
                  key: const Key('one-dinner-note'),
                  margin: const EdgeInsets.only(top: AppSpace.s),
                  padding: const EdgeInsets.all(AppSpace.s),
                  decoration: BoxDecoration(color: AppColors.ember.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    breakfast
                        ? context.tr('The amounts written in the steps are for ONE batch: check how many boxes it makes before you multiply.',
                            'الكميات المكتوبة في الخطوات لطبخة واحدة: شوف بتعمل كام علبة قبل ما تضاعف.')
                        : context.tr(
                        'The amounts written in the steps are for ONE dinner: multiply them by $meals. Brown the meat in more batches, do not crowd the pan.',
                        'الكميات المكتوبة في الخطوات لعشا واحد بس: اضربها في $meals. حمّر اللحمة على دفعات أكتر ومتزحمش الحلة.'),
                    style: big?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              MethodSteps(t.steps),
            ],
            if (onSet != null) ...[
              const SizedBox(height: AppSpace.m),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: () {
                  Navigator.of(context).pop();
                  onSet();
                },
                icon: Icon(done ? Icons.undo : Icons.check),
                label: Text(done ? context.tr('Not done', 'لسه') : context.tr('Done', 'خلصت')),
              ),
            ],
            const SizedBox(height: AppSpace.l),
          ]);
        },
      ),
    );
