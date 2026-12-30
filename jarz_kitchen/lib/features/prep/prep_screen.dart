import '../../core/widgets/snack_on_navigation.dart' show showUndoSnackBar;
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/db/database.dart';
import '../../core/clock.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../cook/cook_timer.dart';
import '../cook/cook_timers_provider.dart';
import '../freezer/label_widgets.dart';
import '../library/library_repository.dart' show dishesProvider, ingredientNamesArProvider;
import 'method_view.dart';
import 'midweek_day_picker.dart';
import 'prep_list.dart';
import 'prep_constants.dart';
import 'prep_repository.dart';
import 'prep_summary.dart';
import 'prep_stock.dart';
import 'scheduler.dart';

typedef _SessionKey = ({DateTime day, String kind});

final prepSessionProvider = StreamProvider.family<PrepSession?, _SessionKey>(
  (ref, k) => ref.watch(prepRepoProvider).watchSession(k.day, k.kind),
);

/// dish id -> its first cook day in the prep week (By-dish list order).
final prepDishDaysProvider = FutureProvider.autoDispose.family<Map<String, DateTime>, DateTime>((ref, week) async {
  ref.watch(prepPlanTickProvider(week));
  final planned = await ref.watch(prepRepoProvider).plannedForWeek(week);
  final out = <String, DateTime>{};
  for (final p in planned) {
    final cur = out[p.dishId];
    if (cur == null || p.day.isBefore(cur)) out[p.dishId] = p.day;
  }
  return out;
});

/// dish id -> how many meals of it the prep week plans (the method's amounts are multiplied by it).
final prepDishMealsProvider = FutureProvider.autoDispose.family<Map<String, int>, DateTime>((ref, week) async {
  ref.watch(prepPlanTickProvider(week));
  final out = <String, int>{};
  for (final p in await ref.watch(prepRepoProvider).plannedForWeek(week)) {
    out[p.dishId] = (out[p.dishId] ?? 0) + 1;
  }
  return out;
});

class PrepScreen extends ConsumerStatefulWidget {
  /// The Friday of the prep week to show. Null: the week planning and shopping open on.
  final DateTime? weekFriday;
  const PrepScreen({super.key, this.weekFriday});

  @override
  ConsumerState<PrepScreen> createState() => _PrepScreenState();
}

class _PrepScreenState extends ConsumerState<PrepScreen> {
  String? _kindPick;
  DateTime? _weekPick;

  /// The week and session shown: the week asked for (arrows, route) first, else the planning week; the
  /// session is the next one that is not past (Friday, Saturday, mid-week, then next Friday).
  ({DateTime week, String kind}) _resolve() {
    final mi = ref.read(midweekIndexProvider);
    final explicit = _weekPick ?? (widget.weekFriday == null ? null : prepWeekStart(widget.weekFriday!));
    var week = explicit ?? planningWeekStart(ref.read(todayProvider));
    // R8-U3: Friday night the Friday session is over: the screen opens on the next one.
    final today = prepToday(ref.read(clockProvider), week, mi);
    if (_kindPick != null) return (week: week, kind: _kindPick!);
    var kind = nextSessionKind(week, mi, today);
    // Every session past but dinners still ahead this week: the late catch-up session (R2-M5).
    if (kind == null && (ref.read(upcomingDinnersProvider(week)).value ?? false)) kind = effectiveNextKind(week, mi, today);
    if (kind == null) {
      if (explicit == null) week = addDays(week, 7);
      kind = 'friday';
    }
    return (week: week, kind: kind);
  }

  int _view = 0; // phone: 0 next up, 1 timeline, 2 by dish
  bool _building = false;
  final _pending = <String>{};
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = ref.read(clockProvider.notifier).now();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = ref.read(clockProvider.notifier).now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime get _weekStart => _resolve().week;
  String get _kind => _resolve().kind;
  DateTime get _day => sessionDayOf(_weekStart, _kind, ref.read(midweekIndexProvider));

  void _shiftWeek(int days) => setState(() {
        _weekPick = addDays(_weekStart, days);
        _kindPick = null;
      });

  Future<void> _build({DateTime? startAt}) async {
    setState(() => _building = true);
    try {
      // An unplanned week builds nothing: no empty session, no phantom shop walk.
      if (!await ref.read(prepRepoProvider).weekHasPlan(_weekStart)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('No prep work found. Plan this week\'s dinners first.', 'مفيش تحضير لسه. خطّط عشاء الأسبوع الأول.'))),
          );
        }
        return;
      }
      final built = await ref.read(prepRepoProvider).buildAndSave(weekStart: _weekStart, kind: _kind, startAt: startAt, now: ref.read(clockProvider), pullCarrier: true);
      if (!mounted) return;
      final real = built.result.tasks.where((t) => t.dishId != 'session' || !t.key.startsWith('session:shop')).length;
      if (real == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('No prep work found. Plan this week\'s dinners first.', 'مفيش تحضير لسه. خطّط عشاء الأسبوع الأول.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  /// Rebuild keeps the ticks of every job that is still in the new timeline; only ticks of jobs that no
  /// longer exist are cleared (said in a snackbar with Undo).
  Future<void> _rebuild(PrepSession? s) async {
    final ticks = s == null ? 0 : decodeDone(s.doneJson).values.where((v) => v).length;
    final old = s?.doneJson;
    await _build(startAt: s?.startAt);
    if (!mounted || s == null || ticks == 0 || old == null) return;
    final repo = ref.read(prepRepoProvider);
    final fresh = await repo.sessionFor(s.day, s.kind);
    final kept = fresh == null ? 0 : decodeDone(fresh.doneJson).values.where((v) => v).length;
    final cleared = ticks - kept;
    if (cleared <= 0 || !mounted) return;
    showUndoSnackBar(
        ScaffoldMessenger.of(context),
        SnackBar(
          duration: const Duration(seconds: 10),
          content: Text(context.tr('Rebuilt: $cleared tick${cleared == 1 ? '' : 's'} of jobs that are gone cleared, $kept kept', 'اتعمل من جديد: اتمسح $cleared علامة لشغل اتشال وفضل $kept')),
          action: SnackBarAction(label: context.tr('Undo', 'تراجع'), onPressed: () => repo.restoreDoneJson(s.id, old)),
        ));
  }

  Future<void> _pickStart(PrepSession? s) async {
    final cur = s?.startAt ?? defaultStart(_day, _kind);
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute));
    if (t == null) return;
    final start = DateTime(_day.year, _day.month, _day.day, t.hour, t.minute);
    if (s == null) {
      await _build(startAt: start);
    } else {
      await ref.read(prepRepoProvider).setStart(s.id, start);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(midweekIndexProvider);
    ref.watch(todayProvider);
    ref.watch(ingredientNamesArProvider); // kept alive for the batch sheet, which reads it
    // Sound + snackbar when a timer finishes (the only cue on web).
    ref.listen<List<CookTimer>>(cookTimersProvider, (prev, next) {
      final before = {for (final t in prev ?? const <CookTimer>[]) t.id: t.alerted};
      for (final t in next) {
        if (t.alerted && before[t.id] == false && t.label.startsWith(_prepTimerPrefix)) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 10),
            content: Text(context.tr('Timer done: ${t.label.substring(_prepTimerPrefix.length)}', 'التايمر خلص: ${t.label.substring(_prepTimerPrefix.length)}')),
          ));
        }
      }
    });
    ref.watch(upcomingDinnersProvider(_weekStart));
    final async = ref.watch(prepSessionProvider((day: _day, kind: _kind)));
    final names = (context.isArabic ? ref.watch(dishNamesArProvider) : ref.watch(dishNamesProvider)).value ?? const <String, String>{};
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Prep session', 'جلسة التحضير')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/')),
        actions: [
          IconButton(
            tooltip: context.tr('Prep & storage guide', 'دليل التحضير والتخزين'),
            icon: const Icon(Icons.eco_outlined),
            onPressed: () => context.push('/prep-guide'),
          ),
          IconButton(
            tooltip: context.tr('Fridge & freezer', 'الثلاجة والفريزر'),
            icon: const Icon(Icons.kitchen_outlined),
            onPressed: () => context.push('/freezer'),
          ),
        ],
      ),
      body: Column(children: [
        const PrepTimerStrip(),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(context.tr('Could not load the session: $e', 'تعذر تحميل الجلسة: $e'))),
            data: (session) => LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 840;
              return ListView(
                padding: const EdgeInsets.all(AppSpace.m),
                children: [
                  _controls(context, session),
                  const SizedBox(height: AppSpace.m),
                  if (session == null) _empty(context) else ..._content(session, names, wide, c.maxWidth),
                ],
              );
            }),
          ),
        ),
      ]),
    );
  }

  /// Timers live in the app-wide cook timer provider, so they survive switching Fri/Sat/Mid.
  /// Starts at once with the task's wait minutes ([prepTimerMinutes]); [edit] (long-press or the
  /// small edit icon) asks for another number first.
  Future<void> _startTimer(ScheduledTask t, {bool edit = false}) async {
    final label = prepTimerLabel(context.isArabic ? (t.titleAr ?? t.title) : t.title);
    var minutes = prepTimerMinutes(t);
    if (edit) {
      final picked = await showDialog<int>(
        context: context,
        builder: (_) => _TimerDialog(title: _ttl(context, t), initial: minutes),
      );
      if (picked == null || picked <= 0 || !mounted) return;
      minutes = picked;
    }
    final ok = ref.read(cookTimersProvider.notifier).start(label, minutes * 60);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok
            ? context.tr('Timer started: $minutes min', 'بدأ التايمر: $minutes د')
            : context.tr('Too many timers running.', 'في تايمرات كتير شغالة.')),
      ));
  }

  Widget _controls(BuildContext context, PrepSession? s) {
    final start = s?.startAt ?? sessionStartFor(_weekStart, _kind, ref.read(midweekIndexProvider), ref.read(todayProvider));
    final week = _weekStart;
    final mid = sessionDayOf(week, 'midweek', ref.read(midweekIndexProvider));
    final rebuildLabel = Text(s == null ? context.tr('Build timeline', 'إنشاء الجدول') : context.tr('Rebuild (keeps ticks)', 'إعادة الإنشاء (بتحتفظ بالعلامات)'));
    final rebuildIcon = _building
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.auto_awesome_motion);
    return Wrap(
      spacing: AppSpace.m,
      runSpacing: AppSpace.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: context.tr('Previous week', 'الأسبوع اللي فات'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => _shiftWeek(-7),
            icon: const Icon(Icons.chevron_left),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                context.tr('Week of ${fmtDate(context, 'EEE d MMM', week)}', 'أسبوع ${fmtDate(context, 'EEE d MMM', week)}'),
                maxLines: 1,
                softWrap: false,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          IconButton(
            tooltip: context.tr('Next week', 'الأسبوع الجاي'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => _shiftWeek(7),
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'friday', label: Text('${context.tr('Fri', 'الجمعة')} ${fmtDate(context, 'd MMM', week)}')),
              ButtonSegment(value: 'saturday', label: Text('${context.tr('Sat', 'السبت')} ${fmtDate(context, 'd MMM', addDays(week, 1))}')),
              ButtonSegment(value: 'midweek', label: Text('${context.tr('Mid', 'منتصف')} ${fmtDate(context, 'EEE d', mid)}')),
            ],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() => _kindPick = v.first),
          ),
        ),
        if (_kind == 'midweek')
          TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => showMidweekDayPicker(context, ref),
            icon: const Icon(Icons.event_repeat),
            label: Text(context.tr('Change day', 'غيّر اليوم')),
          ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => _pickStart(s),
          icon: const Icon(Icons.schedule),
          label: Text('${context.tr('Start', 'البدء')} ${fmtTime(context, start)}'),
        ),
        // First Build is the main action; Rebuild with ticks is destructive, so it is tonal.
        if (s == null)
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _building ? null : () => _rebuild(s),
            icon: rebuildIcon,
            label: rebuildLabel,
          )
        else
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _building ? null : () => _rebuild(s),
            icon: rebuildIcon,
            label: rebuildLabel,
          ),
      ],
    );
  }

  Widget _empty(BuildContext context) {
    final day = _day;
    final today = ref.read(todayProvider);
    final mi = ref.read(midweekIndexProvider);
    final past = day.isBefore(today) && !isCatchUpSession(_weekStart, _kind, mi, today);
    final next = effectiveNextKind(_weekStart, mi, today);
    final String text;
    if (past) {
      text = next == null
          ? context.tr('Past, not prepped. This week\'s sessions are over.', 'عدّى ومتحضّرش. جلسات الأسبوع خلصت.')
          : context.tr('Past, not prepped. Its work moved to ${_sessionName(context, next)}.', 'عدّى ومتحضّرش. شغله اتنقل لـ${_sessionName(context, next)}.');
    } else if (_kind == 'midweek') {
      text = context.tr('No mid-week timeline yet. Build it to get the sauces, pickles and dressings for the rest of the week.',
          'مفيش جدول لمنتصف الأسبوع لسه. اعمله عشان صوصات ومخللات باقي الأسبوع.');
    } else if (_kind == 'friday') {
      text = context.tr('No Friday timeline yet. Build it from this week\'s planned dinners and breakfasts.',
          'مفيش جدول للجمعة لسه. اعمله من عشاء وفطار الأسبوع المخطط.');
    } else {
      text = context.tr('No Saturday timeline yet. Build it to get the short prep and chef\'s night.',
          'مفيش جدول للسبت لسه. اعمله عشان التحضير القصير وليلة الشيف.');
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(children: [
          Icon(past ? Icons.history_toggle_off : Icons.checklist_rtl, size: 48),
          const SizedBox(height: AppSpace.s),
          Text(text, textAlign: TextAlign.center),
        ]),
      ),
    );
  }

  List<Widget> _content(PrepSession s, Map<String, String> names, bool wide, double maxWidth) {
    final tasks = decodeList(s.timelineJson, ScheduledTask.fromJson);
    final done = decodeDone(s.doneJson);
    final start = s.startAt ?? defaultStart(s.day, s.kind);
    final repo = ref.read(prepRepoProvider);
    final mise = ref.watch(miseSnapshotProvider(s.id)).value ?? MiseSnapshot.empty;
    final batches = mise.byTaskKey;
    final runningLabels = {for (final t in ref.watch(cookTimersProvider)) if (!t.alerted) t.label};
    bool timerRunning(ScheduledTask t) => runningLabels.contains(prepTimerLabel(context.isArabic ? (t.titleAr ?? t.title) : t.title));
    final stockById = {for (final b in ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[]) b.id: b};
    final dishDays = ref.watch(prepDishDaysProvider(_weekStart)).value ?? const <String, DateTime>{};
    final changed = ref.watch(prepPlanChangedProvider((fridayOfWeek: _weekStart, kind: s.kind))).value ?? false;

    /// Sets one task to [wanted]. A second tap on the same task while its write is pending is ignored.
    Future<void> setTask(String key, bool wanted) async {
      if (!_pending.add(key)) return;
      try {
        final label = await repo.setDone(s, key, wanted);
        if (label != null && wanted && mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              duration: const Duration(seconds: 8),
              content: Text(context.tr('Label: $label', 'الملصق: $label')),
            ));
        }
      } finally {
        _pending.remove(key);
      }
    }

    void toggle(String key) => setTask(key, !(done[key] ?? false));

    // The written method of a cook-ahead task comes from the dish (the timeline row holds only its key).
    final dishes = {for (final d in ref.watch(dishesProvider).value ?? const <Dish>[]) d.id: d};
    final meals = ref.watch(prepDishMealsProvider(_weekStart)).value ?? const <String, int>{};
    final keys = {for (final t in tasks) t.key};
    final methods = <String, List<PrepTask>>{};
    for (final t in tasks) {
      final d = dishes[t.dishId];
      if (d == null) continue;
      final m = methodTasksFor(key: t.key, title: t.title, dishTasks: decodeList(d.prepTasksJson, PrepTask.fromJson), sessionKeys: keys);
      if (m.isNotEmpty) methods[t.key] = m;
    }
    void method(ScheduledTask t) {
      final d = dishes[t.dishId]!;
      final wanted = !(done[t.key] ?? false);
      showMethodSheet(
        context,
        title: names[t.dishId] ?? d.name,
        tasks: methods[t.key]!,
        lines: decodeList(d.ingredientsJson, IngredientLine.fromJson),
        namesAr: ref.read(ingredientNamesArProvider),
        meals: meals[t.dishId] ?? 1,
        breakfast: d.mealType == 'breakfast',
        done: !wanted,
        onSet: () => setTask(t.key, wanted),
      );
    }

    void info(ScheduledTask t) {
      // The same total as the task title (fridge part + freezer part), from one function (R2-U9).
      final shown = mise.displayFor(t.key);
      // The wanted state is decided once, when the sheet opens, so a double tap cannot flip it back.
      if (shown != null) {
        _showBatch(context, shown.batch, s, done[t.key] ?? false, (wanted) => setTask(t.key, wanted),
            stock: stockById['pb-${s.id}-${shown.batch.key}'], freezerPart: shown.freezerPart);
      }
    }

    final summaryNums = summarizeSession(tasks, start: start);
    final makespan = summaryNums.makespanMin;
    final window = s.kind == 'midweek' && mise.capMin != null ? mise.capMin! : sessionWindowMin(s.kind, freshness: mise.freshness);
    final over = overrunMinOf(s.kind, summaryNums, capMin: mise.capMin, freshness: mise.freshness);
    final nowMin = _now.difference(start).inMinutes;
    final isToday = dateOnly(_now) == dateOnly(start);

    final summary = _Summary(
      tasks: tasks,
      done: done,
      start: start,
      makespan: makespan,
      window: window,
      over: over,
      kind: s.kind,
      mise: mise,
      nums: summaryNums,
      planChanged: changed,
      onRebuild: () => _rebuild(s),
    );
    // Bars on wide screens; a readable vertical agenda on a phone. Below 1,200 px the bars use a wider
    // scale and scroll sideways so a short task keeps a readable width.
    final Widget lanes = wide
        ? _Gantt(tasks: tasks, done: done, start: start, nowMin: isToday ? nowMin : null, onTap: toggle, pxPerMin: maxWidth < 1200 ? 4.5 : 3.2)
        : _Agenda(tasks: tasks, done: done, start: start, nowMin: isToday ? nowMin : null, onTap: toggle, methods: methods.keys.toSet(), onMethod: method);
    final nextUp = _NextUp(tasks: tasks, done: done, start: start, onTap: toggle, batches: batches, onInfo: info, onTimer: _startTimer, timerRunning: timerRunning, methods: methods.keys.toSet(), onMethod: method);
    final byDish = _ByDish(tasks: tasks, done: done, start: start, names: names, dishDays: dishDays, onTap: toggle, batches: batches, onInfo: info, onTimer: _startTimer, timerRunning: timerRunning, methods: methods.keys.toSet(), onMethod: method);
    final flags = _Flags(flags: mise.flags);

    if (wide) {
      return [
        summary,
        flags,
        const SizedBox(height: AppSpace.m),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: lanes),
          const SizedBox(width: AppSpace.m),
          SizedBox(width: 360, child: nextUp),
        ]),
        const SizedBox(height: AppSpace.m),
        byDish,
      ];
    }
    return [
      summary,
      flags,
      const SizedBox(height: AppSpace.m),
      SegmentedButton<int>(
        segments: [
          ButtonSegment(value: 0, label: Text(context.tr('Next up', 'التالي'))),
          ButtonSegment(value: 1, label: Text(context.tr('Timeline', 'الجدول'))),
          ButtonSegment(value: 2, label: Text(context.tr('By dish', 'حسب الطبق'))),
        ],
        selected: {_view},
        onSelectionChanged: (v) => setState(() => _view = v.first),
      ),
      const SizedBox(height: AppSpace.m),
      [nextUp, lanes, byDish][_view],
    ];
  }
}

const _prepTimerPrefix = 'Prep: ';

/// The tasks "Next up" can list, and so the tasks "N of M done" counts: passive rows (rest, set, brine) are left out.
List<ScheduledTask> progressTasks(List<ScheduledTask> tasks) => countedTasks(tasks);

/// Label of a prep timer; also how a task finds its own running timer.
String prepTimerLabel(String title) => '$_prepTimerPrefix$title';

/// Minutes a prep timer runs by default: the whole task for a passive one (marinate, rest, chill),
/// and for an oven / burner task the time after the first attention window (the simmer or roast
/// you walk away from).
int prepTimerMinutes(ScheduledTask t) {
  final dur = (t.endMin - t.startMin).clamp(1, 999);
  if (t.kind == 'passive') return dur;
  final wait = dur - attentionOf(t);
  return wait < 1 ? dur : wait;
}

/// A task with a wait part (marinate, rest, roast, chill, simmer): not hands-on and longer than 0 min.
bool hasWaitPart(ScheduledTask t) => t.kind != 'hands' && t.endMin - t.startMin > 0 && !continuesAfterSession(t);

/// "rests 3 days - ready Tue" for a wait that continues after the session (pickle, brine, marinate).
String restReadyText(BuildContext context, ScheduledTask t, DateTime start) {
  final ar = context.isArabic;
  final m = t.endMin - t.startMin;
  final ready = start.add(Duration(minutes: t.endMin));
  final day = fmtDate(context, 'EEE', ready);
  final String len;
  if (m >= 1440) {
    final d = (m / 1440).round();
    len = ar ? '$d ${d <= 2 ? (d == 1 ? 'يوم' : 'يومين') : 'أيام'}' : '$d day${d == 1 ? '' : 's'}';
  } else if (m >= 60) {
    len = ar ? '${(m / 60).round()} ساعة' : '${(m / 60).round()} h';
  } else {
    len = ar ? '$m د' : '$m min';
  }
  return ar ? 'بتستوي $len في التلاجة · جاهز $day' : 'rests $len in the fridge · ready $day';
}

String _clock(DateTime start, int min) {
  final t = start.add(Duration(minutes: min));
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// "oven" / "burner2" in the app language ("الفرن" / "البوتجاز 2").
String _resourceName(BuildContext c, String r) {
  if (r == 'oven') return c.tr('oven', 'الفرن');
  final m = RegExp(r'^burner(\d*)$').firstMatch(r);
  if (m != null) return c.tr('stove ${m.group(1)}'.trim(), 'البوتجاز ${m.group(1)}'.trim());
  return r;
}

Color _whoColor(String who) => who == 'her' ? AppColors.her : AppColors.him;

class _Summary extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final int makespan, window, over;
  final String kind;
  final MiseSnapshot mise;
  final PrepSummary nums;
  final bool planChanged;
  final VoidCallback? onRebuild;
  const _Summary({
    required this.tasks,
    required this.done,
    required this.start,
    required this.makespan,
    required this.window,
    required this.over,
    required this.kind,
    required this.nums,
    this.mise = MiseSnapshot.empty,
    this.planChanged = false,
    this.onRebuild,
  });

  String _name(BuildContext context, FitNote h) => context.isArabic && (h.nameAr ?? '').isNotEmpty ? h.nameAr! : h.name;

  String _jobList(BuildContext context) =>
      fmtList(context, [for (final h in mise.hints) '${_name(context, h)} (${h.minutes} ${context.tr('min', 'د')})']);

  String _overrunText(BuildContext context) {
    final ar = context.isArabic;
    final by = _dur(over, ar: ar);
    final jobs = mise.hints.isEmpty ? null : _jobList(context);
    final cap = '$window';
    if (jobs != null) {
      return kind == 'midweek'
          ? context.tr('Over the $cap min hands-on cap by $by. Biggest jobs: $jobs. Make one on Friday or drop it from the house set.',
              'أكتر من حد $cap دقيقة شغل بـ $by. أكبر الشغل: $jobs. اعمل واحد الجمعة أو شيله من صوصات الأسبوع.')
          : context.tr('Over the window by $by even after moving what could move. Biggest jobs: $jobs. Make one at mid-week or drop it.',
              'أكتر من الوقت المتاح بـ $by حتى بعد نقل اللي ينفع. أكبر الشغل: $jobs. اعمل واحد منتصف الأسبوع أو شيله.');
    }
    return kind == 'midweek'
        ? context.tr('Over the $cap min hands-on cap by $by. Move a sauce to Friday or drop one from the house set.',
            'أكتر من حد $cap دقيقة شغل بـ $by. انقل صوص للجمعة أو شيل واحد من صوصات الأسبوع.')
        : context.tr('Over the window by $by. Make a sauce at mid-week or drop it.',
            'أكتر من الوقت المتاح بـ $by. اعمل صوص منتصف الأسبوع أو احذفه.');
  }

  String _movedText(BuildContext context) {
    final ar = context.isArabic;
    String name(FitNote m) => ar && (m.nameAr ?? '').isNotEmpty ? m.nameAr! : m.name;
    final out = [for (final m in mise.moved) if (m.to == kind) name(m)];
    final away = [for (final m in mise.moved) if (m.from == kind) context.tr('${name(m)} (to ${_sessionName(context, m.to)})', '${name(m)} (لـ${_sessionName(context, m.to)})')];
    return [
      if (out.isNotEmpty) context.tr('Moved here to fit the earlier session: ${fmtList(context, out)}.', 'اتنقل هنا عشان الجلسة اللي قبلها تلحق: ${fmtList(context, out)}.'),
      if (away.isNotEmpty) context.tr('Moved to a later session to fit: ${fmtList(context, away)}.', 'اتنقل لجلسة بعدها عشان نلحق: ${fmtList(context, away)}.'),
    ].join(' ');
  }

  /// R3-U4: work the session could not take inside its cap, named with minutes (it is not in the task list).
  String _tooMuchText(BuildContext context) {
    final ar = context.isArabic;
    final names = fmtList(context, [for (final m in mise.tooMuch) '${_name(context, m)} (${m.minutes} ${context.tr('min', 'د')})']);
    final day = _sessionName(context, kind);
    return ar
        ? 'أكتر من اللي يلحق في $day، مش في القائمة: $names. اعملها قبل ما تحتاجها أو عدّي عنها.'
        : 'Too much for ${_sessionName(context, kind)}, not in this list: $names. Make it before you need it or skip it.';
  }

  /// Why this session holds a second batch of something already made earlier in the week, and which
  /// marinades are mixed on the cook day instead of in a prep session.
  List<String> _reasonLines(BuildContext context) {
    final ar = context.isArabic;
    String name(PlannedBatch b) => ar && (b.nameAr ?? '').isNotEmpty ? b.nameAr! : b.name;
    return [
      for (final b in mise.batches)
        if (b.why != null) '${name(b)}: ${ar && b.whyAr != null ? b.whyAr! : b.why!}',
      for (final b in mise.atThaw)
        context.tr(
            '${b.name}: mix it on the cook day when you take the protein out (${fmtList(context, b.forDishes)}). It is not a prep-session job.',
            '${name(b)}: اعملها يوم الطبخ وقت ما تطلّع البروتين (${fmtList(context, b.forDishes)}). مش شغل جلسة تحضير.'),
    ];
  }

  String _windowLabel(BuildContext context) {
    switch (kind) {
      case 'friday':
        if (mise.freshness) {
          return context.tr('freshness week: the dinners are in the freezer, take the time you need (a guide: up to $window min)',
              'أسبوع طزاجة: العشا في الفريزر، خد وقتك (تقدير: لحد $window دقيقة)');
        }
        return context.tr('$fridayStartText-$fridayEndText, $fridayWindowHoursText h', '$fridayStartText-$fridayEndText، $fridayWindowHoursText ساعة');
      case 'midweek':
        if (mise.freshness) {
          return context.tr('freshness week: no hard cap (a guide: about $window min hands-on for both of you)',
              'أسبوع طزاجة: مفيش حد صارم (تقدير: حوالي $window دقيقة شغل للاتنين)');
        }
        return context.tr('hands-on cap $window min for both of you', 'حد الشغل $window دقيقة للاتنين');
      default:
        return context.tr('$saturdayWindowMin min', '$saturdayWindowMin دقيقة');
    }
  }

  /// Both of them have hands work in the session: the hands-on minutes are a SUM of two people (R5-U7).
  bool get _bothWork =>
      {for (final t in tasks) if (t.kind != 'passive' && !t.key.startsWith('session:shop') && (t.who == 'him' || t.who == 'her')) t.who}.length >= 2;

  /// "About 48 min hands-on, done by 20:45": ONE hands-on figure; when it is the sum of both people's work it says
  /// "for both of you", so it is never read against the clock window.
  String headline(BuildContext context) {
    final done = fmtTime(context, start.add(Duration(minutes: nums.makespanMin)));
    final hands = _dur(nums.handsMin, ar: context.isArabic);
    final both = _bothWork;
    return both
        ? context.tr('About $hands hands-on for both of you, done by $done', 'حوالي $hands شغل للاتنين مع بعض، نخلص $done')
        : context.tr('About $hands hands-on, done by $done', 'حوالي $hands شغل، نخلص $done');
  }

  @override
  Widget build(BuildContext context) {
    // The progress counts the rows "Next up" lists (R3-U6): "Rest / set" rows are in the timeline, not in the count.
    final counted = progressTasks(tasks);
    final doneCount = counted.where((t) => done[t.key] ?? false).length;
    final warn = over > 0;
    final theme = Theme.of(context);
    return Card(
      color: warn ? AppColors.saffron.withValues(alpha: 0.2) : null,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(warn ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: warn ? AppColors.saffron : AppColors.herb),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(
                '${headline(context)}  (${mise.freshness && kind != 'saturday' ? context.tr('estimate', 'تقدير') : context.tr('window', 'الوقت المتاح')} ${_windowLabel(context)})',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ]),
          if (planChanged)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: ActionChip(
                avatar: const Icon(Icons.sync_problem, size: 18),
                label: Text(context.tr('Plan changed, rebuild?', 'الخطة اتغيرت، نعيد الإنشاء؟')),
                onPressed: onRebuild,
              ),
            ),
          if (warn)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(_overrunText(context)),
            ),
          if (mise.moved.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(_movedText(context), style: theme.textTheme.bodyMedium),
            ),
          for (final n in mise.nightBefore)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text('${_name(context, n)} (${n.minutes} ${context.tr('min', 'د')})', key: const Key('prep-night-before'), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ),
          if (mise.tooMuch.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(_tooMuchText(context), key: const Key('prep-too-much'), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ),
          for (final line in _reasonLines(context))
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(line, style: theme.textTheme.bodyMedium),
            ),
          const SizedBox(height: AppSpace.s),
          LinearProgressIndicator(value: counted.isEmpty ? 0 : doneCount / counted.length, minHeight: 8),
          const SizedBox(height: AppSpace.xs),
          Text(context.tr('$doneCount of ${counted.length} tasks done', 'تم $doneCount من ${counted.length} مهمة')),
        ]),
      ),
    );
  }
}

String _sessionName(BuildContext c, String k) => switch (k) {
      'friday' => c.tr('Friday', 'الجمعة'),
      'saturday' => c.tr('Saturday', 'السبت'),
      _ => c.tr('mid-week', 'منتصف الأسبوع'),
    };

String _ttl(BuildContext c, ScheduledTask t) => c.isArabic && (t.titleAr ?? '').isNotEmpty ? t.titleAr! : t.title;

String _dur(int m, {bool ar = false}) => ar
    ? (m >= 60 ? '\u200e${m ~/ 60} س ${m % 60} د\u200e' : '\u200e$m د\u200e')
    : (m >= 60 ? '${m ~/ 60} h ${m % 60} min' : '$m min');

/// Three lanes (Him / Her / Appliances) on a time axis.
class _Gantt extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final int? nowMin;
  final void Function(String key) onTap;
  final double pxPerMin;
  const _Gantt({
    required this.tasks,
    required this.done,
    required this.start,
    required this.nowMin,
    required this.onTap,
    required this.pxPerMin,
  });

  static const _rowH = 44.0;
  static const _labelW = 104.0;

  @override
  Widget build(BuildContext context) {
    final sessionEnd = tasks.where((t) => !continuesAfterSession(t)).fold<int>(60, (m, t) => t.endMin > m ? t.endMin : m);
    final end = sessionEnd + 15;
    final width = end * pxPerMin;

    final him = <_Block>[], her = <_Block>[], app = <_Block>[];
    for (final t in tasks) {
      if (t.kind == 'hands') {
        (t.who == 'her' ? her : him).add(_Block(t, t.startMin, t.endMin));
      } else {
        if (t.kind != 'passive') {
          him.add(_Block(t, t.startMin, t.startMin + attentionOf(t), prefix: context.tr('Start: ', 'ابدأ: ')));
        }
        app.add(_Block(t, t.startMin, continuesAfterSession(t) ? math.min(t.endMin, sessionEnd) : t.endMin));
      }
    }

    Widget lane(String label, Color color, List<_Block> blocks, {bool appliances = false}) {
      final rows = _pack(blocks);
      final rowCount = rows.fold<int>(1, (m, b) => b.row + 1 > m ? b.row + 1 : m);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: _labelW,
          height: rowCount * _rowH,
          child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700))),
        ),
        SizedBox(
          width: width,
          height: rowCount * _rowH,
          child: Stack(children: [
            for (final b in rows)
              PositionedDirectional(
                start: b.block.start * pxPerMin,
                top: b.row * _rowH + 2,
                width: ((b.block.end - b.block.start) * pxPerMin).clamp(28.0, 100000.0),
                height: _rowH - 4,
                child: _BlockTile(
                  block: b.block,
                  done: done[b.block.task.key] ?? false,
                  color: b.block.task.kind == 'passive'
                      ? Colors.grey
                      : (appliances ? _applianceColor(b.block.task) : color),
                  onTap: () => onTap(b.block.task.key),
                ),
              ),
          ]),
        ),
      ]);
    }

    final ticks = <Widget>[];
    for (var m = 0; m <= end; m += 30) {
      ticks.add(PositionedDirectional(
        start: m * pxPerMin,
        top: 0,
        child: Text(_clock(start, m), style: Theme.of(context).textTheme.labelSmall),
      ));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: _labelW + width + 8,
            child: Stack(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const SizedBox(width: _labelW),
                  SizedBox(width: width, height: 20, child: Stack(children: ticks)),
                ]),
                lane(personLabelById(context, 'him'), AppColors.him, him),
                const Divider(height: 8),
                lane(personLabelById(context, 'her'), AppColors.her, her),
                const Divider(height: 8),
                lane(context.tr('Waiting', 'استنى'), Colors.brown, app, appliances: true),
              ]),
              if (nowMin != null && nowMin! >= 0 && nowMin! <= end)
                PositionedDirectional(
                  start: _labelW + nowMin! * pxPerMin,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: AppColors.chili),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Color _applianceColor(ScheduledTask t) => t.kind == 'oven' ? AppColors.ember : AppColors.saffron;
}

class _Block {
  final ScheduledTask task;
  final int start, end;
  final String prefix;
  const _Block(this.task, this.start, this.end, {this.prefix = ''});
}

class _Placed {
  final _Block block;
  final int row;
  const _Placed(this.block, this.row);
}

List<_Placed> _pack(List<_Block> blocks) {
  final sorted = [...blocks]..sort((a, b) => a.start != b.start ? a.start.compareTo(b.start) : a.task.key.compareTo(b.task.key));
  final rowEnd = <int>[];
  final out = <_Placed>[];
  for (final b in sorted) {
    var r = rowEnd.indexWhere((e) => e <= b.start);
    if (r < 0) {
      rowEnd.add(0);
      r = rowEnd.length - 1;
    }
    rowEnd[r] = b.end;
    out.add(_Placed(b, r));
  }
  return out;
}

class _BlockTile extends StatelessWidget {
  final _Block block;
  final bool done;
  final Color color;
  final VoidCallback onTap;
  const _BlockTile({required this.block, required this.done, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${block.prefix}${_ttl(context, block.task)}',
      child: Material(
        color: done ? color.withValues(alpha: 0.25) : color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(children: [
              if (done) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.check, size: 14, color: Colors.white)),
              Expanded(
                child: Text(
                  '${block.prefix}${_ttl(context, block.task)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  final ScheduledTask task;
  final bool done;
  final DateTime start;
  final VoidCallback onTap;
  final VoidCallback? onInfo;
  final void Function(ScheduledTask t, {bool edit})? onTimer;
  final bool timerRunning;
  final VoidCallback? onMethod;
  const _TaskTile({required this.task, required this.done, required this.start, required this.onTap, this.onInfo, this.onTimer, this.timerRunning = false, this.onMethod});

  @override
  Widget build(BuildContext context) {
    final res = task.resource == null ? '' : ' · ${_resourceName(context, task.resource!)}';
    final ar = context.isArabic;
    final showTimer = onTimer != null && !done && hasWaitPart(task);
    final mins = prepTimerMinutes(task);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(children: [
          Checkbox(value: done, onChanged: (_) => onTap(), visualDensity: VisualDensity.standard),
          Container(width: 4, height: 36, margin: const EdgeInsetsDirectional.only(end: AppSpace.s), color: _whoColor(task.who)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(
                  _ttl(context, task),
                  style: TextStyle(fontSize: 16, decoration: done ? TextDecoration.lineThrough : null),
                ),
                Text(
                  continuesAfterSession(task)
                      ? '${_clock(start, task.startMin)}  ${restReadyText(context, task, start)}'
                      : '${_clock(start, task.startMin)}-${_clock(start, task.endMin)}  (${task.endMin - task.startMin} ${ar ? 'د' : 'min'})$res',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (onMethod != null) MethodButton(onPressed: onMethod!),
                // The timer sits under the title so the title keeps the full width.
                if (showTimer)
                  Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, children: [
                    GestureDetector(
                      onLongPress: timerRunning ? null : () => onTimer!(task, edit: true),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 12)),
                        onPressed: timerRunning ? null : () => onTimer!(task),
                        icon: Icon(timerRunning ? Icons.timer : Icons.timer_outlined),
                        label: Text(timerRunning
                            ? context.tr('Running', 'شغال')
                            : context.tr('Start timer $mins min', 'ابدأ التايمر $mins د')),
                      ),
                    ),
                    if (!timerRunning)
                      IconButton(
                        tooltip: context.tr('Change the timer minutes', 'غيّر دقائق التايمر'),
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        iconSize: 20,
                        onPressed: () => onTimer!(task, edit: true),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                  ]),
              ]),
            ),
          ),
          if (onInfo != null)
            IconButton(
              tooltip: context.tr('Recipe, container and use-by', 'الوصفة والوعاء وتاريخ الاستخدام'),
              iconSize: 28,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onInfo,
              icon: const Icon(Icons.info_outline),
            ),
        ]),
      ),
    );
  }
}

/// The session as a vertical agenda for narrow screens: time, task, who and minutes per row,
/// in start order, tap to tick. Bars (the Gantt view) are kept for wide screens.
class _Agenda extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final int? nowMin;
  final void Function(String key) onTap;
  final Set<String> methods;
  final void Function(ScheduledTask t) onMethod;
  const _Agenda({required this.tasks, required this.done, required this.start, required this.nowMin, required this.onTap, required this.methods, required this.onMethod});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final rows = [...tasks]..sort((a, b) => a.startMin != b.startMin ? a.startMin.compareTo(b.startMin) : a.key.compareTo(b.key));
    String whoName(ScheduledTask t) => switch (t.who) {
          'her' => personLabelById(context, 'her'),
          _ => personLabelById(context, 'him'),
        };
    String kindName(ScheduledTask t) => switch (t.kind) {
          'oven' => context.tr('oven', 'الفرن'),
          'burner' => context.tr('stove', 'البوتجاز'),
          'passive' => context.tr('wait', 'انتظار'),
          _ => '',
        };
    var nowShown = false;
    final children = <Widget>[];
    for (final t in rows) {
      final isDone = done[t.key] ?? false;
      if (!nowShown && nowMin != null && nowMin! >= 0 && t.startMin > nowMin!) {
        nowShown = true;
        children.add(Container(height: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: AppColors.chili));
      }
      final dur = t.endMin - t.startMin;
      final kn = kindName(t);
      children.add(InkWell(
        onTap: () => onTap(t.key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(
              width: 52,
              child: Text(_clock(start, t.startMin), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
            ),
            Container(width: 4, height: 40, margin: const EdgeInsetsDirectional.only(end: AppSpace.s), color: t.kind == 'passive' ? Colors.grey : _whoColor(t.who)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_ttl(context, t), style: TextStyle(fontSize: 16, decoration: isDone ? TextDecoration.lineThrough : null)),
                  Text(
                    continuesAfterSession(t)
                        ? '${whoName(t)} · ${restReadyText(context, t, start)}'
                        : '${whoName(t)} · $dur ${ar ? 'د' : 'min'}${kn.isEmpty ? '' : ' · $kn'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (methods.contains(t.key)) MethodButton(onPressed: () => onMethod(t)),
                ]),
              ),
            ),
            Checkbox(value: isDone, onChanged: (_) => onTap(t.key)),
          ]),
        ),
      ));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s),
        child: Column(children: children),
      ),
    );
  }
}

class _NextUp extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final void Function(String key) onTap;
  final Map<String, PlannedBatch> batches;
  final void Function(ScheduledTask t) onInfo;
  final void Function(ScheduledTask t, {bool edit}) onTimer;
  final bool Function(ScheduledTask t) timerRunning;
  final Set<String> methods;
  final void Function(ScheduledTask t) onMethod;
  const _NextUp({required this.tasks, required this.done, required this.start, required this.onTap, required this.batches, required this.onInfo, required this.onTimer, required this.timerRunning, required this.methods, required this.onMethod});

  @override
  Widget build(BuildContext context) {
    Widget section(String label, String who) {
      final mine = nextUpTasks(tasks, done, who);
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.s, AppSpace.xs, 0, AppSpace.xs),
              child: Text(context.tr('$label next up', 'التالي: $label'), style: TextStyle(fontWeight: FontWeight.w700, color: _whoColor(who), fontSize: 16)),
            ),
            if (mine.isEmpty) Padding(padding: const EdgeInsets.all(AppSpace.s), child: Text(context.tr('Nothing left. Nice.', 'خلصنا. برافو.'))),
            for (final t in mine.take(5)) _TaskTile(task: t, done: false, start: start, onTap: () => onTap(t.key), onInfo: batches.containsKey(t.key) ? () => onInfo(t) : null, onTimer: onTimer, timerRunning: timerRunning(t), onMethod: methods.contains(t.key) ? () => onMethod(t) : null),
          ]),
        ),
      );
    }

    return Column(children: [section(personLabelById(context, 'him'), 'him'), const SizedBox(height: AppSpace.s), section(personLabelById(context, 'her'), 'her')]);
  }
}

class _ByDish extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final Map<String, String> names;

  /// dish id -> first cook day; the dishes are listed by it (the dish cooked first comes first).
  final Map<String, DateTime> dishDays;
  final void Function(String key) onTap;
  final Map<String, PlannedBatch> batches;
  final void Function(ScheduledTask t) onInfo;
  final void Function(ScheduledTask t, {bool edit}) onTimer;
  final bool Function(ScheduledTask t) timerRunning;
  final Set<String> methods;
  final void Function(ScheduledTask t) onMethod;
  const _ByDish({required this.tasks, required this.done, required this.start, required this.names, this.dishDays = const {}, required this.onTap, required this.batches, required this.onInfo, required this.onTimer, required this.timerRunning, required this.methods, required this.onMethod});

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<ScheduledTask>>{};
    for (final t in tasks) {
      groups.putIfAbsent(t.dishId, () => []).add(t);
    }
    final ids = groups.keys.toList()
      ..sort((a, b) {
        if (a == 'session') return -1;
        if (b == 'session') return 1;
        if (a == 'component') return -1;
        if (b == 'component') return 1;
        final da = dishDays[a], db = dishDays[b];
        if (da != null && db != null && da != db) return da.compareTo(db);
        if (da != null && db == null) return -1;
        if (da == null && db != null) return 1;
        return (names[a] ?? a).compareTo(names[b] ?? b);
      });
    return Column(children: [
      for (final id in ids)
        Card(
          child: ExpansionTile(
            title: Text(id == 'session' ? context.tr('Whole session', 'الجلسة كلها') : id == 'component' ? context.tr('Weekly mise (sauces, pickles, rubs)', 'تجهيزات الأسبوع (صوصات ومخللات وتتبيلات)') : (names[id] ?? id)),
            subtitle: Text(context.tr('${countedTasks(groups[id]!).where((t) => done[t.key] ?? false).length} of ${countedTasks(groups[id]!).length} done', 'تم ${countedTasks(groups[id]!).where((t) => done[t.key] ?? false).length} من ${countedTasks(groups[id]!).length}')), // R4-U1: the same count as the header
            children: [
              for (final t in groups[id]!)
                _TaskTile(task: t, done: done[t.key] ?? false, start: start, onTap: () => onTap(t.key), onInfo: batches.containsKey(t.key) ? () => onInfo(t) : null, onTimer: onTimer, timerRunning: timerRunning(t), onMethod: methods.contains(t.key) ? () => onMethod(t) : null),
            ],
          ),
        ),
    ]);
  }
}


/// Needs the plan cannot cover: a component that no session reaches in time and cannot be frozen.
class _Flags extends StatelessWidget {
  final List<PrepFlag> flags;
  const _Flags({required this.flags});

  @override
  Widget build(BuildContext context) {
    if (flags.isEmpty) return const SizedBox.shrink();
    return Card(
      color: AppColors.chili.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.chili),
            const SizedBox(width: AppSpace.s),
            Expanded(child: Text(context.tr('Not covered by any prep session', 'مش متغطي في أي جلسة تحضير'), style: Theme.of(context).textTheme.titleMedium)),
          ]),
          for (final f in flags)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(context.tr(
                  '${f.name} for ${f.dishName} on ${fmtDate(context, 'EEE d', f.day)}: move this dinner earlier or make it at service.',
                  '${f.nameAr ?? f.name} لـ ${f.dishName} يوم ${fmtDate(context, 'EEE d', f.day)}: قدّم العشا ده أو اعمله وقت التقديم.')),
            ),
        ]),
      ),
    );
  }
}

/// "250 g" in English, "‎250 ج" in Arabic (unit word, number and unit kept in order).
String _qtyLine(BuildContext context, IngredientLine l) {
  final q = l.qty;
  if (q == null) return '';
  return fmtQty(context, q, l.unit ?? '');
}

/// Scaled recipe, steps, container and use-by of one component batch + a printable label.
void _showBatch(BuildContext context, PlannedBatch b, PrepSession s, bool done, void Function(bool wanted) onSet, {PrepBatch? stock, PlannedBatch? freezerPart}) {
  final ar = context.isArabic;
  String df(DateTime d) => fmtDate(context, 'EEE d MMM', d);
  final name = ar && (b.nameAr ?? '').isNotEmpty ? b.nameAr! : b.name;
  final container = ar && (b.containerAr ?? '').isNotEmpty ? b.containerAr : b.container;
  // One use-by formula everywhere: made on + keepsDays (freezer -> freezerDays). Already made: the
  // stock row's own made-on date; not yet: today, or the session day when it is still ahead.
  final scope = ProviderScope.containerOf(context, listen: false);
  final namesAr = scope.read(ingredientNamesArProvider);
  final today = dateOnly(scope.read(clockProvider));
  final madeOn = stock != null ? dateOnly(stock.madeOn) : (today.isAfter(dateOnly(s.day)) ? today : dateOnly(s.day));
  final useBy = stock != null ? dateOnly(stock.useBy) : b.useByWhenMadeOn(madeOn, s.day);
  // Same wording and rounding as the task title in the list (prepQtyText), so the two never differ.
  String q(double v) => ar ? prepQtyTextAr(v, b.unit) : prepQtyText(v, b.unit);
  final qtyText = q(b.qty);
  final needText = q(b.needQty);
  // A batch cooked once and split fridge / freezer: the sheet total is the whole cook, with the split named.
  final freezerText = freezerPart == null ? null : q(freezerPart.qty);
  final fridgeText = freezerPart == null ? null : q(b.qty - freezerPart.qty);
  // Decided once, when the sheet opens: a double tap on the button cannot tick and then untick.
  final wanted = !done;
  final guard = OnceGuard();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.all(AppSpace.m), children: [
        Text(name, style: Theme.of(ctx).textTheme.headlineSmall),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Chip(
              label: Text(ctx.tr('Makes $qtyText · $needText needed + spare (x${b.scale.toStringAsFixed(2)})',
                  'الكمية $qtyText · المطلوب $needText + زيادة (×${b.scale.toStringAsFixed(2)})'))),
          Chip(
              avatar: Icon(b.frozen ? Icons.ac_unit : Icons.kitchen_outlined, size: 18),
              label: Text(freezerPart != null
                  ? ctx.tr('Fridge $fridgeText, freezer $freezerText', 'التلاجة $fridgeText، الفريزر $freezerText')
                  : b.frozen
                      ? ctx.tr('Freeze it', 'يتجمد')
                      : ctx.tr('Fridge', 'التلاجة'))),
          Chip(label: Text(ctx.tr('Use by ${df(useBy)}', 'يُستخدم قبل ${df(useBy)}'))),
          Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text(ctx.tr('${b.activeMin} min active${b.passiveMin > 0 ? ' + ${b.passiveMin} rest' : ''}', '${b.activeMin} د شغل${b.passiveMin > 0 ? ' + ${b.passiveMin} راحة' : ''}'))),
          if ((container ?? '').isNotEmpty) Chip(avatar: const Icon(Icons.inventory_2_outlined, size: 18), label: Text(container!)),
        ]),
        if (b.forDishes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: Text(ctx.tr('For: ${fmtList(ctx, b.forDishes)}', 'لـ: ${fmtList(ctx, b.forDishes)}')),
          ),
        if (b.why != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(ar && b.whyAr != null ? b.whyAr! : b.why!, style: Theme.of(ctx).textTheme.bodySmall),
          ),
        const SizedBox(height: AppSpace.m),
        Text(ctx.tr('Ingredients (scaled)', 'المكونات (بعد التكبير)'), style: Theme.of(ctx).textTheme.titleMedium),
        for (final l in b.lines)
          ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(l.nameIn(ar, namesAr)), trailing: Text(l.unit == 'to_taste' ? ctx.tr('to taste', 'على الذوق') : _qtyLine(ctx, l), style: const TextStyle(fontSize: 16))),
        if (b.atThawLines.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s),
          Text(ctx.tr('Add at thaw, not now (never frozen)', 'ضيفها وقت الفك، مش دلوقتي (متتجمدش)'), style: Theme.of(ctx).textTheme.titleMedium),
          for (final l in b.atThawLines)
            ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(l.nameIn(ar, namesAr)), trailing: Text(_qtyLine(ctx, l), style: const TextStyle(fontSize: 16))),
        ],
        if (b.steps.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s),
          Text(ctx.tr('Steps', 'الخطوات'), style: Theme.of(ctx).textTheme.titleMedium),
          for (var i = 0; i < b.steps.length; i++)
            ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: CircleAvatar(radius: 12, child: Text('${i + 1}')), title: Text(b.steps[i].of(ar))),
        ],
        const SizedBox(height: AppSpace.m),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => guard.run(() async {
                popOnce(ctx);
                onSet(wanted);
              }),
              icon: Icon(done ? Icons.undo : Icons.check),
              label: Text(done ? ctx.tr('Not done', 'لسه') : ctx.tr('Done', 'خلصت')),
            ),
          ),
          const SizedBox(width: AppSpace.s),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
            onPressed: () {
              final bag = labelBagFor(
                id: 'pb-${s.id}-${b.key}',
                name: name,
                qtyText: qtyText,
                madeOn: madeOn,
                useBy: useBy,
                location: b.location,
                container: container,
                atThaw: b.frozen ? ctx.tr('thaw in the fridge the night before', 'فك في التلاجة الليلة اللي قبلها') : null,
              );
              Navigator.push(ctx, MaterialPageRoute<void>(builder: (_) => LabelSheetPage(bags: [bag])));
            },
            icon: const Icon(Icons.label_outline),
            label: Text(ctx.tr('Label', 'ملصق')),
          ),
        ]),
        const SizedBox(height: AppSpace.l),
      ]),
    ),
  );
}


/// Minutes (editable) before a prep timer starts.
class _TimerDialog extends StatefulWidget {
  final String title;
  final int initial;
  const _TimerDialog({required this.title, required this.initial});

  @override
  State<_TimerDialog> createState() => _TimerDialogState();
}

class _TimerDialogState extends State<_TimerDialog> {
  late final TextEditingController _c = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: context.tr('Minutes', 'دقائق'), suffixText: context.tr('min', 'د')),
        onSubmitted: (_) => popOnce(context, int.tryParse(_c.text)),
      ),
      actions: [
        TextButton(style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => popOnce(context), child: Text(context.tr('Cancel', 'إلغاء'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => popOnce(context, int.tryParse(_c.text)),
          child: Text(context.tr('Start', 'ابدأ')),
        ),
      ],
    );
  }
}

/// Running timers pinned above the prep content: label, time left, cancel.
class PrepTimerStrip extends ConsumerStatefulWidget {
  const PrepTimerStrip({super.key});

  @override
  ConsumerState<PrepTimerStrip> createState() => _TimerStripState();
}

class _TimerStripState extends ConsumerState<PrepTimerStrip> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(cookTimersProvider).isNotEmpty) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timers = ref.watch(cookTimersProvider);
    if (timers.isEmpty) return const SizedBox.shrink();
    final now = ref.read(clockProvider.notifier).now();
    final notifier = ref.read(cookTimersProvider.notifier);
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.xs, AppSpace.xs, AppSpace.xs),
        child: Column(children: [
          for (final t in timers)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                Icon(t.isDone(now) ? Icons.notifications_active : Icons.timer_outlined, size: 22),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: Text(
                    t.label.startsWith(_prepTimerPrefix) ? t.label.substring(_prepTimerPrefix.length) : t.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  t.isDone(now) ? context.tr('Done', 'خلص') : formatCountdown(t.remainingSec(now)),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                ),
                IconButton(
                  tooltip: t.isDone(now) ? context.tr('Dismiss', 'إخفاء') : context.tr('Cancel timer', 'إلغاء التايمر'),
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => notifier.cancel(t.id),
                  icon: const Icon(Icons.close),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
