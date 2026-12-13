// Train home: mode switch, today's suggested day, history, charts, weekly summary, program picker.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/clock.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/tap_guard.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../track/track_widgets.dart' show personLabelOf;
import 'progression.dart';
import 'train_charts.dart';
import 'train_i18n.dart';
import 'train_models.dart';
import 'train_repository.dart';
import 'train_settings.dart';

class TrainScreen extends ConsumerStatefulWidget {
  const TrainScreen({super.key});

  @override
  ConsumerState<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends ConsumerState<TrainScreen> {
  int? _pickedDay;
  String? _chartExercise;

  Future<bool> _ensureAck() async {
    final acked = ref.read(safetyAckProvider).value ?? false;
    if (acked) return true;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.health_and_safety_outlined),
        title: Text(context.tr('Before you start', 'قبل ما تبدأ')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(doctorNotice(context)),
            const SizedBox(height: AppSpace.m),
            Text(stopRules(context), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.m),
            Text(exhaleCue(context)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => popOnce(c, false), child: Text(context.tr('Not now', 'مش دلوقتي'))),
          FilledButton(onPressed: () => popOnce(c, true), child: Text(context.tr('I understand', 'فاهم'))),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(trainRepositoryProvider).setSetting(kSettingSafetyAck, 'true');
      return true;
    }
    return false;
  }

  Future<void> _start(String mode, Program? program, int? day) async {
    if (!await _ensureAck() || !mounted) return;
    ref.read(pendingStartProvider.notifier).set(PendingStart(mode, program?.id, day));
    context.push('/train/session/new?mode=$mode');
  }

  Future<void> _pickProgram(String person, List<Program> programs) async {
    final repo = ref.read(trainRepositoryProvider);
    final mine = programs.where((p) => p.person == person).toList();
    final chosen = await showModalBottomSheet<Program>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, 0, AppSpace.m, AppSpace.l), children: [
          Text(context.tr('Choose a program', 'اختار برنامج'), style: Theme.of(c).textTheme.titleLarge),
          const SizedBox(height: AppSpace.s),
          if (mine.isEmpty) Text(context.tr('No programs yet for this person.', 'مفيش برامج لسه للشخص ده.')),
          for (final p in mine)
            Card(
              child: ListTile(
                minVerticalPadding: 12,
                leading: Icon(p.active ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                title: Text(p.name),
                subtitle: Text('${modeLabelTr(context, p.mode)} · ${context.tr('${daysOf(p).length} days', '${daysOf(p).length} أيام')}\n${p.description ?? ''}', maxLines: 4, overflow: TextOverflow.ellipsis),
                isThreeLine: true,
                onTap: () => popOnce(c, p),
              ),
            ),
        ]),
      ),
    );
    if (chosen == null) return;
    await repo.setActiveProgram(person, chosen.id);
    ref.read(trainModeProvider.notifier).set(chosen.mode);
    setState(() => _pickedDay = null);
  }

  @override
  Widget build(BuildContext context) {
    final person = ref.watch(devicePersonProvider).value ?? him;
    final programs = ref.watch(programsProvider).value ?? const <Program>[];
    final exercises = ref.watch(exercisesProvider).value ?? const <Exercise>[];
    final schedule = ref.watch(scheduleProvider).value ?? TrainSchedule.defaults;
    final sessions = ref.watch(sessionsProvider(person)).value ?? const <WorkoutSession>[];
    final sets = ref.watch(allSetsProvider).value ?? const <WorkoutSet>[];
    final picked = ref.watch(trainModeProvider);
    final start = ref.watch(programStartProvider).value ?? kDefaultProgramStart;
    final now = ref.watch(clockProvider);
    final clock = programClock(start, now);
    final ack = ref.watch(phaseAckProvider).value;
    final phaseForMode = ack == 'gymSwim' ? null : clock.phase;
    final mode = picked ?? defaultMode(programs, person, schedule, now, phase: phaseForMode);
    final program = programFor(programs, person, mode);
    final color = person == her ? AppColors.her : AppColors.him;
    final byId = {for (final e in exercises) e.id: e};

    final today = _TodayCard(
      person: person,
      mode: mode,
      program: program,
      sessions: sessions,
      byId: byId,
      color: color,
      pickedDay: _pickedDay,
      week: clock.week,
      onPickDay: (d) => setState(() => _pickedDay = d),
      onStart: (day) => _start(mode, program, day),
      onPickProgram: () => _pickProgram(person, programs),
    );
    final week = _WeekCard(sessions: sessions, sets: sets, color: color, schedule: schedule);
    final history = _HistoryCard(sessions: sessions, sets: sets, byId: byId, programs: programs);
    final charts = Column(children: [
      ExerciseProgressCard(
        sessions: sessions,
        sets: sets,
        exercises: byId,
        selectedId: _chartExercise,
        onSelect: (id) => setState(() => _chartExercise = id),
        color: color,
      ),
      const SizedBox(height: AppSpace.m),
      SwimProgressCard(sessions: sessions, sets: sets, color: color),
    ]);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Train · ${personLabelOf(context, person)}', 'تمرين · ${personLabelOf(context, person)}')),
        actions: [
          IconButton(tooltip: context.tr('Program', 'البرنامج'), icon: const Icon(Icons.view_list_outlined), onPressed: () => _pickProgram(person, programs)),
          IconButton(tooltip: context.tr('Swaps', 'التبديلات'), icon: const Icon(Icons.swap_horiz), onPressed: () => showSwapsManager(context)),
          IconButton(tooltip: context.tr('Schedule and equipment', 'الجدول والمعدات'), icon: const Icon(Icons.tune), onPressed: () => showTrainSettings(context)),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        final modeSwitch = SegmentedButton<String>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(minimumSize: const Size(0, 52)),
          segments: [
            for (final m in kModes)
              ButtonSegment(
                value: m,
                icon: Icon(switch (m) { 'home' => Icons.home_outlined, 'gym' => Icons.fitness_center, _ => Icons.pool }),
                label: Text(modeLabelTr(context, m)),
              ),
          ],
          selected: {mode},
          onSelectionChanged: (s) {
            ref.read(trainModeProvider.notifier).set(s.first);
            setState(() => _pickedDay = null);
          },
        );
        final safety = (ref.watch(safetyAckProvider).value ?? true) ? const SizedBox.shrink() : const _SafetyBanner();
        final swimOrGym = programs.where((p) => p.person == person && (p.mode == 'swim' || p.mode == 'gym')).toList();
        final activeMode = programs.where((p) => p.person == person && p.active).map((p) => p.mode).firstOrNull;
        final phase = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _PhaseHeader(clock: clock, activeMode: activeMode),
          if (clock.phase == TrainPhase.gymSwim && ack != 'gymSwim' && swimOrGym.isNotEmpty && activeMode != 'swim' && activeMode != 'gym')
            _PhasePrompt(
              month: clock.month,
              onSwitch: () async {
                final target = swimOrGym.firstWhere((p) => p.mode == 'swim', orElse: () => swimOrGym.first);
                await ref.read(trainRepositoryProvider).setActiveProgram(person, target.id);
                ref.read(trainModeProvider.notifier).set(target.mode);
                setState(() => _pickedDay = null);
              },
              onSchedule: () => showTrainSettings(context),
              onKeep: () => ref.read(trainRepositoryProvider).setSetting(kSettingPhaseAck, 'gymSwim'),
            ),
        ]);
        if (c.maxWidth >= 840) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
                phase,
                modeSwitch,
                const SizedBox(height: AppSpace.m),
                safety,
                today,
                const SizedBox(height: AppSpace.m),
                week,
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.all(AppSpace.m), children: [charts, const SizedBox(height: AppSpace.m), history]),
            ),
          ]);
        }
        return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
          phase,
          modeSwitch,
          const SizedBox(height: AppSpace.m),
          safety,
          today,
          const SizedBox(height: AppSpace.m),
          week,
          const SizedBox(height: AppSpace.m),
          charts,
          const SizedBox(height: AppSpace.m),
          history,
        ]);
      }),
    );
  }
}

/// Where today sits on the programme calendar: week and day, and the month with the mode the ACTIVE
/// program is in (not the phase: someone who keeps the home program is not "swimming at the gym").
class _PhaseHeader extends StatelessWidget {
  final ProgramClock clock;
  final String? activeMode;
  const _PhaseHeader({required this.clock, required this.activeMode});

  @override
  Widget build(BuildContext context) {
    final mode = activeMode ?? (clock.phase == TrainPhase.home ? 'home' : 'swim');
    final label = switch (mode) {
      'swim' => context.tr('Training month ${clock.month}: swimming at the gym', 'شهر التمرين ${clock.month}: سباحة في الجيم'),
      'gym' => context.tr('Training month ${clock.month}: gym workouts', 'شهر التمرين ${clock.month}: تمارين الجيم'),
      _ => context.tr('Training month ${clock.month}: home workouts', 'شهر التمرين ${clock.month}: تمارين البيت'),
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s),
      child: Wrap(spacing: AppSpace.s, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Chip(
          avatar: const Icon(Icons.event_note, size: 18),
          label: Text(context.tr('Program week ${clock.week} · day ${clock.day}', 'أسبوع البرنامج ${clock.week} · يوم ${clock.day}')),
        ),
        Chip(
          avatar: Icon(switch (mode) { 'swim' => Icons.pool, 'gym' => Icons.fitness_center, _ => Icons.home_outlined }, size: 18),
          label: Text(label),
        ),
      ]),
    );
  }
}

/// Offer, not an automatic switch: from month 2 the plan says swimming at the gym. Nothing is deleted.
class _PhasePrompt extends StatelessWidget {
  final VoidCallback onSwitch, onSchedule, onKeep;
  final int month;
  const _PhasePrompt({required this.month, required this.onSwitch, required this.onSchedule, required this.onKeep});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.herb.withValues(alpha: 0.14),
      margin: const EdgeInsetsDirectional.only(bottom: AppSpace.m),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // "Month 1 is done" only in the first swim month; later it is just the invitation.
          Text(
              month <= 2
                  ? context.tr('Month 1 is done: time to start swimming', 'الشهر الأول خلص: وقت السباحة')
                  : context.tr('Time to start swimming at the gym', 'وقت تبدأ السباحة في الجيم'),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpace.xs),
          Text(context.tr('Your program is still the home one. Switch to swimming at the gym; your home workouts and history stay.', 'برنامجك لسه برنامج البيت. حوّل للسباحة في الجيم؛ تمارين البيت وسجلّك هيفضلوا.')),
          const SizedBox(height: AppSpace.s),
          Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: onSwitch, child: Text(context.tr('Switch to swim', 'حوّل للسباحة'))),
            OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: onSchedule, child: Text(context.tr('Set swim days', 'حدد أيام السباحة'))),
            TextButton(style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: onKeep, child: Text(context.tr('Keep home for now', 'كمّل بيت دلوقتي'))),
          ]),
        ]),
      ),
    );
  }
}

class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.saffron.withValues(alpha: 0.18),
      margin: const EdgeInsetsDirectional.only(bottom: AppSpace.m),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.health_and_safety_outlined),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text('${doctorNotice(context)}\n${context.tr('You will confirm this once when you start your first workout.', 'هتأكد على ده مرة واحدة لما تبدأ أول تمرين.')}')),
        ]),
      ),
    );
  }
}

String _fmtKg(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String itemTarget(ProgramItem it, Exercise? e, [BuildContext? c]) {
  final ar = c != null && c.isArabic;
  if (it.meters != null) return '${it.sets} x ${_fmtKg(it.meters!)} ${ar ? 'م' : 'm'}';
  if (it.seconds != null) {
    final s = it.seconds!;
    final t = s >= 120 && s % 60 == 0 ? '${s ~/ 60} ${ar ? 'دقيقة' : 'min'}' : '$s ${ar ? 'ث' : 's'}';
    return it.sets > 1 ? '${it.sets} x $t' : t;
  }
  final lo = it.repsMin, hi = it.repsMax;
  final r = lo == null ? '' : (hi == null || hi == lo ? '$lo' : '$lo-$hi');
  return '${it.sets} x $r';
}

class _TodayCard extends StatelessWidget {
  final String person, mode;
  final Program? program;
  final List<WorkoutSession> sessions;
  final Map<String, Exercise> byId;
  final Color color;
  final int? pickedDay;

  /// Programme week (from the start date), used for the deload week.
  final int week;
  final ValueChanged<int> onPickDay;
  final ValueChanged<int?> onStart;
  final VoidCallback onPickProgram;
  const _TodayCard({
    required this.person,
    required this.mode,
    required this.program,
    required this.sessions,
    required this.byId,
    required this.color,
    required this.pickedDay,
    required this.week,
    required this.onPickDay,
    required this.onStart,
    required this.onPickProgram,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = program;
    if (p == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(children: [
            const Icon(Icons.fitness_center, size: 40),
            const SizedBox(height: AppSpace.s),
            Text(context.tr('No ${modeLabel(mode).toLowerCase()} program yet', 'مفيش برنامج ${modeLabelTr(context, mode)} لسه'), style: t.titleMedium),
            const SizedBox(height: AppSpace.s),
            Text(context.tr('You can still log a free workout and add exercises as you go.', 'تقدر تسجل تمرين حر وتضيف التمارين وانت ماشي.'), textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.m),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(220, 56)), onPressed: () => onStart(null), child: Text(context.tr('Start a free workout', 'ابدأ تمرين حر'))),
            TextButton(onPressed: onPickProgram, child: Text(context.tr('Choose a program', 'اختار برنامج'))),
          ]),
        ),
      );
    }
    final days = daysOf(p);
    final done = sessions.where((s) => s.programId == p.id).toList();
    final suggested = nextDayIndex(days.length, done);
    final day = days.isEmpty ? null : days[(pickedDay ?? suggested).clamp(0, days.length - 1)];
    final dayIdx = (pickedDay ?? suggested).clamp(0, days.isEmpty ? 0 : days.length - 1);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: double.infinity, height: 6, color: color),
        Padding(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(p.name, style: t.titleMedium)),
              TextButton(onPressed: onPickProgram, child: Text(context.tr('Change', 'غيّر'))),
            ]),
            if (showDeloadChip(week, sessions.length)) // R8-U6: no "deload" before anything was logged
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s),
                child: Chip(avatar: const Icon(Icons.self_improvement, size: 18), label: Text(context.tr('Week $week is a deload: 40% lighter, same reps', 'أسبوع $week تخفيف: أخف بـ 40% بنفس العدّات'))),
              ),
            if (days.length > 1)
              Wrap(spacing: AppSpace.s, children: [
                for (var i = 0; i < days.length; i++)
                  ChoiceChip(
                    label: Text(i == suggested ? '${days[i].name.split(':').first} · ${context.tr('next', 'الجاي')}' : days[i].name.split(':').first),
                    selected: i == dayIdx,
                    onSelected: (_) => onPickDay(i),
                  ),
              ]),
            const SizedBox(height: AppSpace.s),
            if (day != null) ...[
              Text(day.name, style: t.titleSmall),
              const SizedBox(height: AppSpace.xs),
              for (final it in day.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text(exName(context, byId[it.exerciseId], it.exerciseId))),
                    Text(itemTarget(it, byId[it.exerciseId], context), style: t.labelLarge),
                  ]),
                ),
            ] else
              Text(context.tr('This program has no days yet.', 'البرنامج ده ملوش أيام لسه.')),
            const SizedBox(height: AppSpace.m),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64), backgroundColor: color, foregroundColor: AppColors.onColor(color)),
                onPressed: () => onStart(day == null ? null : dayIdx),
                icon: const Icon(Icons.play_arrow),
                label: Text(context.tr('Start workout', 'ابدأ التمرين')),
              ),
            ),
            const SizedBox(height: AppSpace.s),
            Text(exhaleCue(context)),
          ]),
        ),
      ]),
    );
  }
}

class _WeekCard extends ConsumerWidget {
  final List<WorkoutSession> sessions;
  final List<WorkoutSet> sets;
  final Color color;
  final TrainSchedule schedule;
  const _WeekCard({required this.sessions, required this.sets, required this.color, required this.schedule});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final s = summarizeWeek(mondayOf(today), sessions, sets);
    Widget stat(String v, String l) => Expanded(
          child: Column(children: [Text(v, style: t.headlineSmall?.copyWith(color: color)), Text(l, style: t.bodySmall, textAlign: TextAlign.center)]),
        );
    final todayMode = schedule.modeFor(today.weekday);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('This week', 'الأسبوع ده'), style: t.titleMedium),
          const SizedBox(height: AppSpace.s),
          Row(children: [
            stat('${s.sessions}', context.tr('sessions', 'تمارين')),
            stat('${s.minutes}', context.tr('minutes', 'دقيقة')),
            stat(s.volumeKg >= 1000 ? context.tr('${(s.volumeKg / 1000).toStringAsFixed(1)} t', '${(s.volumeKg / 1000).toStringAsFixed(1)} طن') : '${s.volumeKg.round()} ${context.tr('kg', 'كجم')}', context.tr('lifted', 'اترفع')),
            stat('${s.swims}', s.swimMeters > 0 ? context.tr('swims · ${s.swimMeters.round()} m', 'سباحة · ${s.swimMeters.round()} م') : context.tr('swims', 'سباحة')),
          ]),
          const SizedBox(height: AppSpace.s),
          Text(todayMode == null ? context.tr('Today is a rest day on your schedule.', 'النهارده يوم راحة في جدولك.') : context.tr('Today on your schedule: ${modeLabel(todayMode)}.', 'النهارده في جدولك: ${modeLabelTr(context, todayMode)}.'), style: t.bodySmall),
        ]),
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  final List<WorkoutSession> sessions;
  final List<WorkoutSet> sets;
  final Map<String, Exercise> byId;
  final List<Program> programs;
  const _HistoryCard({required this.sessions, required this.sets, required this.byId, required this.programs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final finished = sessions.where((s) => s.endedAt != null).take(15).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('History', 'السجل'), style: t.titleMedium),
          const SizedBox(height: AppSpace.s),
          if (finished.isEmpty)
            Text(context.tr('No workouts yet. Your first one will show up here.', 'مفيش تمارين لسه. أول تمرين هيظهر هنا.'))
          else
            for (final s in finished)
              Builder(builder: (_) {
                final mine = sets.where((x) => x.sessionId == s.id && x.completed).toList();
                final mins = s.endedAt!.difference(s.startedAt).inMinutes;
                final meters = mine.fold<double>(0, (a, x) => a + (x.meters ?? 0));
                final names = <String>{for (final x in mine) exName(context, byId[x.exerciseId])}..remove('');
                final prog = programs.where((p) => p.id == s.programId).firstOrNull;
                final days = prog == null ? <ProgramDay>[] : daysOf(prog);
                final dayName = (s.dayIndex != null && s.dayIndex! < days.length) ? days[s.dayIndex!].name : modeLabelTr(context, s.mode);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  minVerticalPadding: 10,
                  title: Text('${DateFormat('EEE d MMM', Localizations.localeOf(context).toLanguageTag()).format(s.startedAt)} · $dayName'),
                  subtitle: Text([
                    context.tr('$mins min', '$mins دقيقة'),
                    context.tr('${mine.length} sets', '${mine.length} مجموعات'),
                    if (meters > 0) context.tr('${meters.round()} m', '${meters.round()} م'),
                    if (s.rpe != null) context.tr('effort ${s.rpe}/10', 'المجهود ${s.rpe}/10'),
                    if (names.isNotEmpty) names.take(3).join(', '),
                  ].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/train/session/${s.id}'),
                );
              }),
        ]),
      ),
    );
  }
}
