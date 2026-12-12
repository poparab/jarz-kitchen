// Equipment profile + weekly schedule editor, swaps manager and the exercise picker.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/tap_guard.dart';
import '../../core/theme/app_theme.dart';
import 'progression.dart';
import 'train_i18n.dart';
import 'train_models.dart';
import 'train_repository.dart';

Future<void> showTrainSettings(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const TrainSettingsSheet(),
    );

class TrainSettingsSheet extends ConsumerWidget {
  const TrainSettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(trainRepositoryProvider);
    final eq = ref.watch(equipmentProvider).value ?? EquipmentProfile.defaults;
    final schedule = ref.watch(scheduleProvider).value ?? TrainSchedule.defaults;
    final start = ref.watch(programStartProvider).value ?? kDefaultProgramStart;
    final t = Theme.of(context).textTheme;

    Future<void> saveEq(EquipmentProfile p) => repo.setSetting(kSettingEquipment, p.encode());
    Future<void> saveSchedule(TrainSchedule s) => repo.setSetting(kSettingSchedule, s.encode());

    Widget stepper(String label, double value, double step, double min, double max, void Function(double) on) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton.filledTonal(
            iconSize: 28,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: value > min ? () => on((value - step).clamp(min, max)) : null,
            icon: const Icon(Icons.remove),
            tooltip: context.tr('Less', 'أقل'),
          ),
          SizedBox(width: 64, child: Center(child: Text('${_fmt(value)} ${context.tr('kg', 'كجم')}', style: t.titleMedium))),
          IconButton.filledTonal(
            iconSize: 28,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: value < max ? () => on((value + step).clamp(min, max)) : null,
            icon: const Icon(Icons.add),
            tooltip: context.tr('More', 'أكتر'),
          ),
        ]),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, 0, AppSpace.m, AppSpace.l),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Training setup', 'إعداد التمرين'), style: t.titleLarge),
          const SizedBox(height: AppSpace.m),
          Text(context.tr('Schedule', 'الجدول'), style: t.titleMedium),
          Text(context.tr('Pick the mode for each day. The planner puts carb days on swim days only.', 'اختار نوع التمرين لكل يوم. المخطط بيحط أيام النشويات في أيام السباحة بس.')),
          const SizedBox(height: AppSpace.s),
          for (var d = 1; d <= 7; d++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              // The day name sits above the selector: the Arabic full names do not fit a fixed label.
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(weekdayShort(context, d), style: t.titleSmall),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(minimumSize: const Size(0, 48)),
                    segments: [
                      ButtonSegment(value: 'rest', label: Text(context.tr('Rest', 'راحة'))),
                      ButtonSegment(value: 'home', label: Text(context.tr('Home', 'البيت'))),
                      ButtonSegment(value: 'gym', label: Text(context.tr('Gym', 'الجيم'))),
                      ButtonSegment(value: 'swim', label: Text(context.tr('Swim', 'سباحة'))),
                    ],
                    selected: {schedule.modeFor(d) ?? 'rest'},
                    onSelectionChanged: (s) {
                      var next = schedule;
                      for (final m in kModes) {
                        next = next.withDay(m, d, false);
                      }
                      if (s.first != 'rest') next = next.withDay(s.first, d, true);
                      saveSchedule(next);
                    },
                  ),
                ),
              ]),
            ),
          const Divider(height: AppSpace.xl),
          Text(context.tr('Program start', 'بداية البرنامج'), style: t.titleMedium),
          Text(context.tr('Day 1 of the program. Month 1 is home workouts; swimming at the gym starts in month 2.', 'يوم 1 من البرنامج. الشهر الأول تمارين بيت؛ السباحة في الجيم بتبدأ من الشهر التاني.')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 56,
            leading: const Icon(Icons.event),
            title: Text(formatProgramStart(start)),
            trailing: TextButton(
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(2025), lastDate: DateTime(2030));
                if (d != null) await repo.setSetting(kSettingProgramStart, formatProgramStart(d));
              },
              child: Text(context.tr('Change', 'غيّر')),
            ),
          ),
          const Divider(height: AppSpace.xl),
          Text(context.tr('Home equipment', 'معدات البيت'), style: t.titleMedium),
          const SizedBox(height: AppSpace.s),
          Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: [
            for (final item in const ['band', 'dumbbell', 'bench'])
              FilterChip(
                label: Text(equipLabel(context, item)),
                selected: eq.home.contains(item),
                onSelected: (on) {
                  final home = {...eq.home};
                  on ? home.add(item) : home.remove(item);
                  saveEq(eq.copyWith(home: home));
                },
              ),
            for (final item in EquipmentProfile.alwaysHome)
              FilterChip(label: Text(equipLabel(context, item)), selected: true, onSelected: null),
          ]),
          const SizedBox(height: AppSpace.s),
          stepper(context.tr('Dumbbell step', 'خطوة الدمبل'), eq.steps.dumbbellStepKg, 0.5, 0.5, 10,
              (v) => saveEq(eq.copyWith(steps: LoadSteps(dumbbellStepKg: v, maxDumbbellKg: eq.steps.maxDumbbellKg, machineStepKg: eq.steps.machineStepKg, maxMachineKg: eq.steps.maxMachineKg)))),
          stepper(context.tr('Heaviest dumbbell', 'أتقل دمبل'), eq.steps.maxDumbbellKg, 2, 2, 60,
              (v) => saveEq(eq.copyWith(steps: LoadSteps(dumbbellStepKg: eq.steps.dumbbellStepKg, maxDumbbellKg: v, machineStepKg: eq.steps.machineStepKg, maxMachineKg: eq.steps.maxMachineKg)))),
          stepper(context.tr('Machine step', 'خطوة الماكينة'), eq.steps.machineStepKg, 1, 1, 20,
              (v) => saveEq(eq.copyWith(steps: LoadSteps(dumbbellStepKg: eq.steps.dumbbellStepKg, maxDumbbellKg: eq.steps.maxDumbbellKg, machineStepKg: v, maxMachineKg: eq.steps.maxMachineKg)))),
        ]),
      ),
    );
  }
}

String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Bottom sheet that lets the user choose one exercise from [options]. Returns the choice.
Future<Exercise?> pickExercise(BuildContext context, List<Exercise> options, {String? title}) {
  return showModalBottomSheet<Exercise>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ExercisePicker(options: options, title: title),
  );
}

class _ExercisePicker extends StatefulWidget {
  final List<Exercise> options;
  final String? title;
  const _ExercisePicker({required this.options, required this.title});

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.options.where((e) => q.isEmpty || e.name.toLowerCase().contains(q) || (e.nameAr ?? '').contains(q) || e.muscle.contains(q)).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.m),
            child: Column(children: [
              Align(alignment: AlignmentDirectional.centerStart, child: Text(widget.title ?? context.tr('Choose an exercise', 'اختار تمرين'), style: Theme.of(context).textTheme.titleLarge)),
              const SizedBox(height: AppSpace.s),
              TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search name or muscle', 'ابحث بالاسم أو العضلة')),
                onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
              ),
            ]),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(child: Padding(padding: const EdgeInsets.all(AppSpace.l), child: Text(context.tr('Nothing matches. Check the home equipment in Training setup.', 'مفيش حاجة مطابقة. راجع معدات البيت في إعداد التمرين.'))))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final e = shown[i];
                      return ListTile(
                        minVerticalPadding: 12,
                        title: Text(exName(context, e)),
                        subtitle: Text([e.muscle, if (!context.isArabic && e.nameAr != null) e.nameAr!].join('  ·  ')),
                        onTap: () => popOnce(context, e),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Manage the "always" swaps stored in Settings `train.swaps`.
Future<void> showSwapsManager(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const SwapsManagerSheet(),
    );

class SwapsManagerSheet extends ConsumerWidget {
  const SwapsManagerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(trainRepositoryProvider);
    final swaps = ref.watch(swapsProvider).value ?? {};
    final exercises = ref.watch(exercisesProvider).value ?? [];
    final eq = ref.watch(equipmentProvider).value ?? EquipmentProfile.defaults;
    final byId = {for (final e in exercises) e.id: e};
    final t = Theme.of(context).textTheme;

    Future<void> addSwap() async {
      final from = await pickExercise(context, exercises.where((e) => e.lowImpact && e.muscle != 'swim' && !swaps.containsKey(e.id)).toList(), title: context.tr('Swap which exercise?', 'نبدّل أنهي تمرين؟'));
      if (from == null || !context.mounted) return;
      final options = swapCandidates(from, exercises, 'gym', eq.home).toSet().union(swapCandidates(from, exercises, 'home', eq.home).toSet()).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      final to = await pickExercise(context, options, title: context.tr('Always do instead of ${from.name}', 'اعمل دايما بدل ${exName(context, from)}'));
      if (to == null) return;
      await repo.updateSwaps((m) => {...m, from.id: to.id});
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, 0, AppSpace.m, AppSpace.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Always-swaps', 'التبديلات الدايمة'), style: t.titleLarge),
          const SizedBox(height: AppSpace.s),
          if (swaps.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.m), child: Text(context.tr('No swaps yet. Swap an exercise during a workout and choose "Always", or add one here.', 'مفيش تبديلات لسه. بدّل تمرين أثناء التمرين واختار "دايما"، أو ضيف واحد هنا.')))
          else
            for (final e in swaps.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${exName(context, byId[e.key], e.key)}  ${context.isArabic ? '←' : '→'}  ${exName(context, byId[e.value], e.value)}'),
                trailing: IconButton(
                  tooltip: context.tr('Remove swap', 'شيل التبديل'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => repo.updateSwaps((m) => {...m}..remove(e.key)),
                ),
              ),
          const SizedBox(height: AppSpace.s),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: exercises.isEmpty ? null : addSwap,
            icon: const Icon(Icons.swap_horiz),
            label: Text(context.tr('Add a swap', 'ضيف تبديل')),
          ),
        ]),
      ),
    );
  }
}
