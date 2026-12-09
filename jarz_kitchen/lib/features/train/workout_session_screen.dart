// Live workout: log sets with big buttons, rest timer, swaps, add exercise, finish with RPE.
// Route passes id = 'new:<mode>' for a new session, or a WorkoutSession id to resume / review.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import 'health_writer.dart';
import 'progression.dart';
import 'train_i18n.dart';
import 'train_models.dart';
import 'train_repository.dart';
import 'train_screen.dart' show itemTarget;
import 'train_settings.dart';

class _Logged {
  final String id;
  final int index;
  final int? reps;
  final double? weight;
  final int? rir;
  final int? seconds;
  final double? meters;
  final bool completed;
  const _Logged(this.id, this.index, this.reps, this.weight, this.rir, this.seconds, this.meters, this.completed);
}

class _Block {
  final String programExerciseId;
  String exerciseId;
  ProgramItem item;
  final List<_Logged> logged = [];
  Suggestion? suggestion;
  String? swimNote;
  int reps;
  double weight;
  int rir = 2;
  int seconds;
  double meters;
  _Block(this.programExerciseId, this.exerciseId, this.item)
      : reps = item.repsMax ?? item.repsMin ?? 10,
        weight = 0,
        seconds = item.seconds ?? 30,
        meters = item.meters ?? 25;
}

bool _usesLoad(Exercise e) {
  final eq = exerciseEquipment(e);
  return e.measure == 'reps' && (eq.contains('dumbbell') || eq.contains('machine') || eq.contains('cable'));
}

String _kg(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class WorkoutSessionScreen extends ConsumerStatefulWidget {
  final String id;
  const WorkoutSessionScreen({super.key, required this.id});

  @override
  ConsumerState<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen> {
  late final TrainRepository repo = ref.read(trainRepositoryProvider);
  bool loading = true;
  String? error;
  String person = him;
  String mode = 'home';
  String? sessionId;
  Program? program;
  String dayName = 'Workout';
  bool readOnly = false;
  WorkoutSession? session;
  DateTime startedAt = DateTime.now();
  int week = 1;
  EquipmentProfile eq = EquipmentProfile.defaults;
  Map<String, String> swaps = {};
  List<Exercise> exercises = [];
  Map<String, Exercise> byId = {};
  final List<_Block> blocks = [];
  int active = 0;
  Timer? _tick;
  int restLeft = 0;
  int restTotal = 0;
  String restLabel = 'Rest';
  int elapsed = 0;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _boot();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _keepAwake(false);
    super.dispose();
  }

  Future<void> _keepAwake(bool on) async {
    try {
      on ? await WakelockPlus.enable() : await WakelockPlus.disable();
    } catch (_) {}
  }

  void _onTick() {
    if (!mounted || loading) return;
    setState(() {
      if (!readOnly) elapsed = DateTime.now().difference(startedAt).inSeconds;
      if (restLeft > 0) {
        restLeft--;
        if (restLeft == 0) _ding();
      }
    });
  }

  Future<void> _ding() async {
    for (var i = 0; i < 3; i++) {
      try {
        await HapticFeedback.vibrate();
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }

  // ---- boot -------------------------------------------------------------------------------------
  Future<void> _boot() async {
    try {
      final db = repo.db;
      person = (await repo.getSetting(kSettingDevicePerson)) == her ? her : him;
      eq = EquipmentProfile.fromJsonString(await repo.getSetting(kSettingEquipment));
      swaps = decodeSwaps(await repo.getSetting(kSettingSwaps));
      exercises = await (db.select(db.exercises)..where((t) => t.deleted.equals(false))).get();
      byId = {for (final e in exercises) e.id: e};
      final programs = await (db.select(db.programs)..where((t) => t.deleted.equals(false))).get();
      final first = await repo.firstSessionDate(person);
      week = trainingWeek(first, DateTime.now());

      List<WorkoutSet> existing = [];
      int? dayIndex;
      if (widget.id.startsWith('new:')) {
        mode = widget.id.substring(4);
        if (!kModes.contains(mode)) mode = 'home';
        final pending = ref.read(pendingStartProvider);
        if (pending != null && pending.mode == mode) {
          program = programs.where((p) => p.id == pending.programId).firstOrNull;
          dayIndex = pending.dayIndex;
        }
        ref.read(pendingStartProvider.notifier).set(null);
        program ??= programFor(programs, person, mode);
        if (program != null && dayIndex == null && pending?.programId == null) {
          final mine = await repo.watchSessions(person).first;
          dayIndex = nextDayIndex(daysOf(program!).length, mine.where((s) => s.programId == program!.id).toList());
        }
      } else {
        final s = await repo.getSession(widget.id);
        if (s == null) {
          setState(() {
            loading = false;
            error = context.tr('This workout was not found.', 'التمرين ده مش موجود.');
          });
          return;
        }
        session = s;
        sessionId = s.id;
        mode = s.mode;
        person = s.person;
        startedAt = s.startedAt;
        readOnly = s.endedAt != null;
        program = programs.where((p) => p.id == s.programId).firstOrNull;
        dayIndex = s.dayIndex;
        existing = await repo.setsOfSession(s.id);
      }

      final days = program == null ? <ProgramDay>[] : daysOf(program!);
      if (days.isNotEmpty) {
        final di = (dayIndex ?? 0).clamp(0, days.length - 1);
        dayIndex = di;
        dayName = days[di].name;
        for (final it in days[di].items) {
          final id = readOnly ? it.exerciseId : resolveSwap(it.exerciseId, swaps, byId, mode, eq.home);
          blocks.add(_Block(it.exerciseId, id, it));
        }
      } else {
        dayName = context.tr('${modeLabel(mode)} workout', 'تمرين ${modeLabelTr(context, mode)}');
      }

      if (sessionId == null) {
        sessionId = await repo.createSession(person: person, mode: mode, programId: program?.id, dayIndex: dayIndex);
        startedAt = DateTime.now();
      }

      // Attach already-logged sets (resume / review); unknown exercises get their own block.
      for (final st in existing) {
        var b = blocks.where((x) => x.exerciseId == st.exerciseId || x.programExerciseId == st.exerciseId).firstOrNull;
        if (b == null) {
          b = _Block(st.exerciseId, st.exerciseId, _defaultItem(byId[st.exerciseId]));
          blocks.add(b);
        } else {
          b.exerciseId = st.exerciseId;
        }
        b.logged.add(_Logged(st.id, st.setIndex, st.reps, st.weightKg, st.rir, st.seconds, st.meters, st.completed));
      }

      if (!readOnly) {
        for (final b in blocks) {
          await _computeSuggestion(b);
        }
        active = blocks.indexWhere((b) => b.logged.length < b.item.sets);
        if (active < 0) active = 0;
      }
      if (!mounted) return;
      setState(() => loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = context.tr('Could not open the workout: $e', 'مقدرناش نفتح التمرين: $e');
      });
    }
  }

  ProgramItem _defaultItem(Exercise? e) {
    switch (e?.measure) {
      case 'distance':
        return const ProgramItem(exerciseId: '', sets: 4, meters: 25, restSec: 45);
      case 'time':
        return const ProgramItem(exerciseId: '', sets: 1, seconds: 300, restSec: 30);
      default:
        return const ProgramItem(exerciseId: '', sets: 3, repsMin: 8, repsMax: 12, restSec: 90);
    }
  }

  Future<void> _computeSuggestion(_Block b) async {
    final e = byId[b.exerciseId];
    if (e == null) return;
    final it = b.item;
    if (e.measure == 'distance') {
      final hist = await repo.swimHistory(person, b.exerciseId);
      final base = (it.meters ?? 25) * it.sets;
      final total = suggestSwimMeters(history: hist, baseMeters: base);
      final per = ((total / it.sets) / poolLapMeters).round() * poolLapMeters;
      b.meters = per < poolLapMeters ? poolLapMeters : per.toDouble();
      b.swimNote = hist.isEmpty
          ? context.tr('First time: ${it.sets} x ${_kg(b.meters)} m.', 'أول مرة: ${it.sets} x ${_kg(b.meters)} م.')
          : context.tr('Target today: ${it.sets} x ${_kg(b.meters)} m (${_kg(total)} m total).', 'هدف النهارده: ${it.sets} x ${_kg(b.meters)} م (${_kg(total)} م إجمالي).');
    } else if (e.measure == 'time' && e.muscle == 'swim') {
      final hist = await repo.swimHistory(person, b.exerciseId, seconds: true);
      final base = ((it.seconds ?? 300) * it.sets).toDouble();
      final total = suggestSwimMeters(history: hist, baseMeters: base, unit: 30);
      final per = ((total / it.sets) / 30).round() * 30;
      b.seconds = per < 30 ? 30 : per;
      b.swimNote = hist.isEmpty ? null : context.tr('Target today: ${it.sets} x ${b.seconds ~/ 60} min ${b.seconds % 60 == 0 ? '' : '${b.seconds % 60} s'}'.trim(), 'هدف النهارده: ${it.sets} x ${b.seconds ~/ 60} دقيقة ${b.seconds % 60 == 0 ? '' : '${b.seconds % 60} ث'}'.trim());
    } else if (e.measure == 'reps') {
      final hist = await repo.historyFor(person, b.exerciseId, excludeSessionId: sessionId);
      final ls = loadStepFor(e, eq.steps);
      final s = suggestNext(
        history: hist,
        repsMin: it.repsMin ?? 8,
        repsMax: it.repsMax ?? 12,
        plannedSets: it.sets,
        step: ls.step,
        maxKg: ls.max,
        week: week,
      );
      b.suggestion = s;
      b.reps = s.targetReps;
      b.weight = _usesLoad(e) ? s.weightKg : 0;
    } else {
      b.seconds = it.seconds ?? 30;
    }
  }

  // ---- actions ----------------------------------------------------------------------------------
  Future<void> _logSet(_Block b, {bool completed = true}) async {
    final e = byId[b.exerciseId];
    final measure = e?.measure ?? 'reps';
    final nextIndex = b.logged.isEmpty ? 0 : b.logged.map((l) => l.index).reduce((a, c) => a > c ? a : c) + 1;
    final reps = measure == 'reps' ? b.reps : null;
    final weight = (e != null && _usesLoad(e)) ? b.weight : null;
    final rir = measure == 'reps' && completed ? b.rir : null;
    final seconds = measure == 'time' ? b.seconds : null;
    final meters = measure == 'distance' ? b.meters : null;
    final id = await repo.addSet(
      sessionId: sessionId!,
      exerciseId: b.exerciseId,
      setIndex: nextIndex,
      reps: reps,
      weightKg: weight,
      rir: rir,
      seconds: seconds,
      meters: meters,
      completed: completed,
    );
    if (!mounted) return;
    setState(() {
      b.logged.add(_Logged(id, nextIndex, reps, weight, rir, seconds, meters, completed));
      final remaining = b.item.sets - b.logged.length;
      if (remaining <= 0) {
        final nxt = blocks.indexWhere((x) => x.logged.length < x.item.sets);
        if (nxt >= 0) active = nxt;
      }
      final lastOfAll = blocks.every((x) => x.logged.length >= x.item.sets);
      if (completed && b.item.restSec > 0 && !lastOfAll) {
        restTotal = b.item.restSec;
        restLeft = restTotal;
        restLabel = 'Rest';
      }
    });
  }

  Future<void> _undoSet(_Block b, _Logged l) async {
    await repo.deleteSet(l.id);
    if (!mounted) return;
    setState(() => b.logged.removeWhere((x) => x.id == l.id));
  }

  void _startCountdown(int seconds, String label) {
    setState(() {
      restTotal = seconds;
      restLeft = seconds;
      restLabel = label;
    });
  }

  Future<void> _swap(_Block b) async {
    final cur = byId[b.exerciseId];
    if (cur == null) return;
    final options = swapCandidates(cur, exercises, mode, eq.home);
    final res = await showModalBottomSheet<({Exercise ex, bool always})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
          child: ListView(padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, 0, AppSpace.m, AppSpace.l), shrinkWrap: true, children: [
            Text(context.tr('Swap ${cur.name}', 'بدّل ${exName(context, cur)}'), style: Theme.of(c).textTheme.titleLarge),
            Text(context.tr('Same muscle, low impact, and only equipment you have. Easier options come first.', 'نفس العضلة، تأثير خفيف، وبمعداتك بس. الخيارات الأسهل الأول.')),
            const SizedBox(height: AppSpace.s),
            if (options.isEmpty) Padding(padding: const EdgeInsets.all(AppSpace.m), child: Text(context.tr('No safe alternative with your equipment.', 'مفيش بديل آمن بمعداتك.'))),
            for (final o in options)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.s),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.all(AppSpace.s), child: Text(exName(context, o), style: Theme.of(c).textTheme.titleSmall)),
                    Row(children: [
                      Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: () => Navigator.pop(c, (ex: o, always: false)), child: Text(context.tr('This session', 'الجلسة دي')))),
                      const SizedBox(width: AppSpace.s),
                      Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: () => Navigator.pop(c, (ex: o, always: true)), child: Text(context.tr('Always', 'دايما')))),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
    if (res == null || !mounted) return;
    if (res.always) {
      swaps = {...swaps, b.programExerciseId: res.ex.id};
      await repo.setSetting(kSettingSwaps, encodeSwaps(swaps));
    }
    b.exerciseId = res.ex.id;
    if (res.ex.measure != cur.measure) b.item = _defaultItem(res.ex);
    await _computeSuggestion(b);
    if (mounted) setState(() {});
  }

  Future<void> _addExercise() async {
    final used = blocks.map((b) => b.exerciseId).toSet();
    final options = exercises.where((e) => e.lowImpact && exerciseAvailable(e, mode, eq.home) && !used.contains(e.id)).toList();
    final e = await pickExercise(context, options, title: context.tr('Add an exercise', 'ضيف تمرين'));
    if (e == null || !mounted) return;
    final b = _Block(e.id, e.id, _defaultItem(e));
    await _computeSuggestion(b);
    if (!mounted) return;
    setState(() {
      blocks.add(b);
      active = blocks.length - 1;
    });
  }

  int get _totalLogged => blocks.fold(0, (a, b) => a + b.logged.length);

  Future<void> _finish() async {
    if (_finishing) return;
    if (_totalLogged == 0) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(context.tr('Nothing logged', 'مفيش حاجة اتسجلت')),
          content: Text(context.tr('Discard this workout?', 'نلغي التمرين ده؟')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.tr('Keep going', 'كمّل'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(context.tr('Discard', 'إلغاء التمرين'))),
          ],
        ),
      );
      if (discard == true) {
        await repo.deleteSession(sessionId!);
        if (mounted) _leave();
      }
      return;
    }
    var rpe = 6;
    final noteCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(context.tr('How hard was it?', 'كان صعب قد إيه؟')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (var i = 1; i <= 10; i++)
                  ChoiceChip(label: Text('$i'), selected: rpe == i, onSelected: (_) => setD(() => rpe = i)),
              ]),
              const SizedBox(height: AppSpace.s),
              Text(rpe <= 4 ? context.tr('Easy. Next time you can push a little.', 'سهل. المرة الجاية تقدر تزود شوية.') : (rpe <= 7 ? context.tr('Right in the target zone (6-7).', 'في المنطقة المستهدفة بالظبط (6-7).') : context.tr('Very hard. Keep 2-3 reps in reserve next time.', 'صعب جدا. سيب 2-3 عدّات احتياطي المرة الجاية.'))),
              const SizedBox(height: AppSpace.m),
              TextField(controller: noteCtl, maxLines: 2, decoration: InputDecoration(labelText: context.tr('Note (optional)', 'ملاحظة (اختياري)'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.tr('Back', 'رجوع'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(context.tr('Save workout', 'احفظ التمرين'))),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    _finishing = true;
    // Unlogged swim sets are stored as skipped (with their target) so the next swim eases, never punishes.
    if (mode == 'swim') {
      for (final b in blocks) {
        final e = byId[b.exerciseId];
        if (e == null) continue;
        while (b.logged.length < b.item.sets && b.logged.isNotEmpty) {
          await _logSkipped(b, e);
        }
      }
    }
    await repo.finishSession(sessionId!, rpe: rpe, note: noteCtl.text);
    final end = DateTime.now();
    var meters = 0.0;
    for (final b in blocks) {
      for (final l in b.logged.where((l) => l.completed)) {
        meters += l.meters ?? 0;
      }
    }
    // Health Connect: never blocks or fails the save.
    unawaited(writeSessionToHealth(mode: mode, start: startedAt, end: end, meters: mode == 'swim' ? meters : null, title: dayName));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Workout saved · ${end.difference(startedAt).inMinutes} min', 'اتحفظ التمرين · ${end.difference(startedAt).inMinutes} دقيقة'))));
    _leave();
  }

  Future<void> _logSkipped(_Block b, Exercise e) async {
    final idx = b.logged.map((l) => l.index).fold<int>(-1, (a, c) => a > c ? a : c) + 1;
    final id = await repo.addSet(
      sessionId: sessionId!,
      exerciseId: b.exerciseId,
      setIndex: idx,
      seconds: e.measure == 'time' ? b.seconds : null,
      meters: e.measure == 'distance' ? b.meters : null,
      completed: false,
    );
    b.logged.add(_Logged(id, idx, null, null, null, e.measure == 'time' ? b.seconds : null, e.measure == 'distance' ? b.meters : null, false));
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/train');
    }
  }

  Future<void> _confirmLeave() async {
    if (readOnly || _totalLogged == 0) {
      if (!readOnly && sessionId != null) await repo.deleteSession(sessionId!);
      if (mounted) _leave();
      return;
    }
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('Leave this workout?', 'تخرج من التمرين؟')),
        content: Text(context.tr('Your logged sets are saved. You can finish and rate it now.', 'المجموعات اللي سجلتها اتحفظت. تقدر تنهي وتقيّم دلوقتي.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'stay'), child: Text(context.tr('Keep going', 'كمّل'))),
          TextButton(onPressed: () => Navigator.pop(c, 'discard'), child: Text(context.tr('Discard', 'إلغاء التمرين'))),
          FilledButton(onPressed: () => Navigator.pop(c, 'finish'), child: Text(context.tr('Finish', 'إنهاء'))),
        ],
      ),
    );
    if (!mounted) return;
    if (r == 'finish') {
      await _finish();
    } else if (r == 'discard') {
      await repo.deleteSession(sessionId!);
      if (mounted) _leave();
    }
  }

  void _showSafety() => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.health_and_safety_outlined),
          title: Text(context.tr('Safety', 'الأمان')),
          content: Text('${stopRules(context)}\n\n${exhaleCue(context)}\n${context.tr('Stop each set with 2-3 reps still in the tank.', 'وقّف كل مجموعة وانت لسه ليك 2-3 عدّات.')}'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(context.tr('OK', 'تمام')))],
        ),
      );

  // ---- UI ---------------------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final color = person == her ? AppColors.her : AppColors.him;
    if (loading) return Scaffold(appBar: AppBar(title: Text(context.tr('Workout', 'التمرين'))), body: const Center(child: CircularProgressIndicator()));
    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('Workout', 'التمرين'))),
        body: Center(child: Padding(padding: const EdgeInsets.all(AppSpace.l), child: Text(error!))),
      );
    }
    final mm = (elapsed ~/ 60).toString().padLeft(2, '0');
    final ss = (elapsed % 60).toString().padLeft(2, '0');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), tooltip: context.tr('Leave', 'اخرج'), onPressed: _confirmLeave),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dayName, style: const TextStyle(fontSize: 18)),
            if (!readOnly) Text('$mm:$ss', style: Theme.of(context).textTheme.labelMedium),
          ]),
          actions: [
            IconButton(tooltip: context.tr('Safety', 'الأمان'), icon: const Icon(Icons.health_and_safety_outlined), onPressed: _showSafety),
            if (!readOnly) TextButton(onPressed: _finish, child: Text(context.tr('Finish', 'إنهاء'))),
          ],
        ),
        body: Column(children: [
          if (!readOnly)
            Container(
              width: double.infinity,
              color: color.withValues(alpha: 0.12),
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
              child: Row(children: [const Icon(Icons.air, size: 18), const SizedBox(width: AppSpace.s), Expanded(child: Text(exhaleCue(context)))]),
            ),
          if (readOnly && session != null) _ReviewHeader(session: session!),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
              for (var i = 0; i < blocks.length; i++) _blockCard(i, blocks[i], color),
              if (!readOnly) ...[
                const SizedBox(height: AppSpace.s),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: _addExercise,
                  icon: const Icon(Icons.add),
                  label: Text(context.tr('Add exercise', 'ضيف تمرين')),
                ),
                const SizedBox(height: AppSpace.m),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64), backgroundColor: color),
                  onPressed: _finish,
                  icon: const Icon(Icons.flag),
                  label: Text(context.tr('Finish workout', 'إنهاء التمرين')),
                ),
              ],
              const SizedBox(height: AppSpace.xl),
            ]),
          ),
          if (restLeft > 0) _restBar(color),
        ]),
      ),
    );
  }

  Widget _restBar(Color color) {
    final t = Theme.of(context).textTheme;
    final m = restLeft ~/ 60, s = restLeft % 60;
    return Material(
      color: color,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(restLabel == 'Rest' ? context.tr('Rest', 'راحة') : (restLabel == 'Go' ? context.tr('Go', 'يلا') : restLabel), style: t.labelLarge?.copyWith(color: Colors.white70)),
                Text('$m:${s.toString().padLeft(2, '0')}', style: t.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                LinearProgressIndicator(value: restTotal == 0 ? 0 : restLeft / restTotal, color: Colors.white, backgroundColor: Colors.white24),
              ]),
            ),
            const SizedBox(width: AppSpace.s),
            TextButton(style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(64, 56)), onPressed: () => setState(() {
                  restLeft += 15;
                  restTotal += 15;
                }), child: Text(context.tr('+15 s', '+15 ث'))),
            TextButton(style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(64, 56)), onPressed: () => setState(() => restLeft = 0), child: Text(context.tr('Skip', 'تخطي'))),
          ]),
        ),
      ),
    );
  }

  String _loggedText(_Block b, _Logged l) {
    final e = byId[b.exerciseId];
    final measure = e?.measure ?? 'reps';
    if (!l.completed) return context.tr('Skipped', 'اتخطت');
    if (measure == 'distance') return '${_kg(l.meters ?? 0)} ${context.tr('m', 'م')}';
    if (measure == 'time') return '${l.seconds ?? 0} ${context.tr('s', 'ث')}';
    final w = (l.weight ?? 0) > 0 ? '${_kg(l.weight!)} ${context.tr('kg', 'كجم')} x ' : '';
    return '$w${l.reps ?? 0}${l.rir != null ? ' (${context.tr('RIR', 'احتياطي')} ${l.rir})' : ''}';
  }

  Widget _blockCard(int i, _Block b, Color color) {
    final e = byId[b.exerciseId];
    final t = Theme.of(context).textTheme;
    final done = b.logged.where((l) => l.completed).length >= b.item.sets;
    final isActive = i == active && !readOnly;
    final swapped = b.exerciseId != b.programExerciseId;
    return Card(
      margin: const EdgeInsetsDirectional.only(bottom: AppSpace.m),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        side: BorderSide(color: isActive ? color : Colors.transparent, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: readOnly ? null : () => setState(() => active = i),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: done ? AppColors.herb : color.withValues(alpha: 0.15),
                foregroundColor: done ? Colors.white : color,
                child: done ? const Icon(Icons.check) : Text('${i + 1}'),
              ),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(exName(context, e, b.exerciseId), style: t.titleMedium),
                  if (!context.isArabic && e?.nameAr != null) Text(e!.nameAr!, style: t.bodySmall),
                  Text('${itemTarget(b.item, e, context)}${swapped ? context.tr(' · swapped', ' · متبدّل') : ''}', style: t.labelLarge),
                ]),
              ),
              if (e != null)
                IconButton(
                  tooltip: context.tr('How to', 'إزاي'),
                  icon: const Icon(Icons.info_outline),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(exName(context, e)),
                      content: Text('${e.cues ?? ''}\n\n${exhaleCue(context)}'),
                      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(context.tr('OK', 'تمام')))],
                    ),
                  ),
                ),
              if (!readOnly && b.logged.isEmpty)
                IconButton(tooltip: context.tr('Swap exercise', 'بدّل التمرين'), icon: const Icon(Icons.swap_horiz), onPressed: () => _swap(b)),
            ]),
          ),
          if (b.logged.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s),
            Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
              for (final l in b.logged)
                InputChip(
                  label: Text('${l.index + 1}: ${_loggedText(b, l)}'),
                  onDeleted: readOnly ? null : () => _undoSet(b, l),
                  deleteButtonTooltipMessage: context.tr('Remove this set', 'شيل المجموعة دي'),
                ),
            ]),
          ],
          if (isActive) ..._inputPanel(b, e, color),
        ]),
      ),
    );
  }

  List<Widget> _inputPanel(_Block b, Exercise? e, Color color) {
    final t = Theme.of(context).textTheme;
    final measure = e?.measure ?? 'reps';
    final ls = e == null ? const (step: 2.0, max: 200.0) : loadStepFor(e, eq.steps);
    final remaining = b.item.sets - b.logged.length;
    final hint = (context.isArabic ? b.suggestion?.reasonAr : null) ?? b.suggestion?.reason ?? b.swimNote;
    final out = <Widget>[
      const SizedBox(height: AppSpace.s),
      if (e?.cues != null && b.logged.isEmpty) Text(e!.cues!, style: t.bodySmall),
      if (hint != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSpace.s),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.trending_up, size: 18),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(hint, style: t.bodyMedium)),
          ]),
        ),
      const SizedBox(height: AppSpace.m),
    ];
    if (measure == 'reps') {
      if (e != null && _usesLoad(e)) {
        out.add(_Stepper(
          label: context.tr('Weight', 'الوزن'),
          value: '${_kg(b.weight)} ${context.tr('kg', 'كجم')}',
          onMinus: b.weight > 0 ? () => setState(() => b.weight = (b.weight - ls.step).clamp(0, ls.max)) : null,
          onPlus: () => setState(() => b.weight = (b.weight + ls.step).clamp(0, ls.max)),
        ));
      }
      out.add(_Stepper(
        label: context.tr('Reps', 'العدّات'),
        value: '${b.reps}',
        onMinus: b.reps > 0 ? () => setState(() => b.reps--) : null,
        onPlus: () => setState(() => b.reps++),
      ));
      out.add(Padding(
        padding: const EdgeInsets.only(top: AppSpace.s),
        child: Row(children: [
          Text(context.tr('Reps in reserve', 'عدّات احتياطي'), style: t.labelLarge),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(minimumSize: const Size(0, 48)),
              segments: const [
                ButtonSegment(value: 0, label: Text('0')),
                ButtonSegment(value: 1, label: Text('1')),
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
                ButtonSegment(value: 4, label: Text('4+')),
              ],
              selected: {b.rir},
              onSelectionChanged: (s) => setState(() => b.rir = s.first),
            ),
          ),
        ]),
      ));
      if (b.rir < 2) {
        out.add(Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(context.tr('That was close to failure. Aim to stop with 2-3 reps left.', 'كنت قريب من الفشل. حاول توقف وفاضل 2-3 عدّات.'), style: t.bodySmall?.copyWith(color: AppColors.saffron))));
      }
    } else if (measure == 'time') {
      final step = b.seconds >= 120 ? 30 : 5;
      out.add(_Stepper(
        label: context.tr('Seconds', 'الثواني'),
        value: b.seconds >= 120 ? '${b.seconds ~/ 60}:${(b.seconds % 60).toString().padLeft(2, '0')}' : '${b.seconds} ${context.tr('s', 'ث')}',
        onMinus: b.seconds > step ? () => setState(() => b.seconds -= step) : null,
        onPlus: () => setState(() => b.seconds += step),
      ));
      out.add(Padding(
        padding: const EdgeInsets.only(top: AppSpace.s),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () => _startCountdown(b.seconds, 'Go'),
          icon: const Icon(Icons.timer_outlined),
          label: Text(context.tr('Start ${_durLabel(b.seconds)} timer', 'ابدأ مؤقت ${_durLabel(b.seconds, ar: true)}')),
        ),
      ));
    } else {
      out.add(_Stepper(
        label: context.tr('Distance', 'المسافة'),
        value: context.tr('${_kg(b.meters)} m · ${(b.meters / poolLapMeters).round()} laps', '${_kg(b.meters)} م · ${(b.meters / poolLapMeters).round()} لفة'),
        onMinus: b.meters > poolLapMeters ? () => setState(() => b.meters -= poolLapMeters) : null,
        onPlus: () => setState(() => b.meters += poolLapMeters),
      ));
    }
    out.add(const SizedBox(height: AppSpace.m));
    out.add(FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72), backgroundColor: color, textStyle: t.titleMedium),
      onPressed: () => _logSet(b),
      child: Text(remaining > 0 ? context.tr('Log set ${b.logged.length + 1} of ${b.item.sets}', 'سجّل المجموعة ${b.logged.length + 1} من ${b.item.sets}') : context.tr('Log extra set', 'سجّل مجموعة زيادة')),
    ));
    if (remaining > 0) {
      out.add(TextButton(
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () => _logSet(b, completed: false),
        child: Text(context.tr('Skip this set', 'تخطّى المجموعة دي')),
      ));
    }
    return out;
  }
}

class _Stepper extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  const _Stepper({required this.label, required this.value, required this.onMinus, required this.onPlus});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 78, child: Text(label, style: t.labelLarge)),
        IconButton.filledTonal(
          iconSize: 32,
          constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
          onPressed: onMinus,
          icon: const Icon(Icons.remove),
          tooltip: context.tr('Less', 'أقل'),
        ),
        Expanded(child: Center(child: Text(value, style: t.headlineSmall, textAlign: TextAlign.center))),
        IconButton.filledTonal(
          iconSize: 32,
          constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
          onPressed: onPlus,
          icon: const Icon(Icons.add),
          tooltip: context.tr('More', 'أكتر'),
        ),
      ]),
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  final WorkoutSession session;
  const _ReviewHeader({required this.session});

  @override
  Widget build(BuildContext context) {
    final mins = session.endedAt == null ? 0 : session.endedAt!.difference(session.startedAt).inMinutes;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.m, AppSpace.m, 0),
      child: Text([
        '${session.startedAt.day}/${session.startedAt.month}/${session.startedAt.year}',
        context.tr('$mins min', '$mins دقيقة'),
        if (session.rpe != null) context.tr('effort ${session.rpe}/10', 'المجهود ${session.rpe}/10'),
        if (session.note != null) session.note!,
      ].join(' · ')),
    );
  }
}

/// 360 -> "6 min" / "6 د"; 90 -> "1 min 30 s" / "1 د 30 ث"; 45 -> "45 s" / "45 ث".
String _durLabel(int seconds, {bool ar = false}) {
  final m = seconds ~/ 60, s = seconds % 60;
  if (m == 0) return ar ? '$s ث' : '$s s';
  if (s == 0) return ar ? '$m د' : '$m min';
  return ar ? '$m د $s ث' : '$m min $s s';
}
