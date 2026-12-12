import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../cook/cook_timer.dart';
import '../cook/cook_timers_provider.dart';
import '../freezer/label_widgets.dart';
import 'midweek_day_picker.dart';
import 'prep_list.dart';
import 'prep_repository.dart';
import 'prep_stock.dart';
import 'scheduler.dart';

typedef _SessionKey = ({DateTime day, String kind});

final prepSessionProvider = StreamProvider.family<PrepSession?, _SessionKey>(
  (ref, k) => ref.watch(prepRepoProvider).watchSession(k.day, k.kind),
);

class PrepScreen extends ConsumerStatefulWidget {
  const PrepScreen({super.key});

  @override
  ConsumerState<PrepScreen> createState() => _PrepScreenState();
}

class _PrepScreenState extends ConsumerState<PrepScreen> {
  String? _kindPick;
  String get _kind {
    if (_kindPick != null) return _kindPick!;
    final now = DateTime.now();
    if (now.weekday == DateTime.saturday) return 'saturday';
    if (now.weekday != DateTime.friday && dayIndexOfWeekday(now.weekday) == ref.read(midweekIndexProvider)) return 'midweek';
    return 'friday';
  }

  int _view = 0; // phone: 0 next up, 1 timeline, 2 by dish
  bool _building = false;
  DateTime _now = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime get _weekStart => prepWeekStart(today());
  DateTime get _day => sessionDayOf(_weekStart, _kind, ref.read(midweekIndexProvider));

  Future<void> _build({DateTime? startAt}) async {
    setState(() => _building = true);
    try {
      final built = await ref.read(prepRepoProvider).buildAndSave(weekStart: _weekStart, kind: _kind, startAt: startAt);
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
    final async = ref.watch(prepSessionProvider((day: _day, kind: _kind)));
    final names = ref.watch(dishNamesProvider).value ?? const <String, String>{};
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Prep session', 'جلسة التحضير')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/')),
        actions: [
          IconButton(
            tooltip: context.tr('Fridge & freezer', 'الثلاجة والفريزر'),
            icon: const Icon(Icons.kitchen_outlined),
            onPressed: () => context.push('/freezer'),
          ),
        ],
      ),
      body: Column(children: [
        const _TimerStrip(),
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
                  if (session == null) _empty(context) else ..._content(session, names, wide),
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
    final start = s?.startAt ?? defaultStart(_day, _kind);
    return Wrap(
      spacing: AppSpace.m,
      runSpacing: AppSpace.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'friday', label: Text('${context.tr('Fri', 'الجمعة')} ${DateFormat('d MMM').format(_weekStart)}')),
            ButtonSegment(value: 'saturday', label: Text('${context.tr('Sat', 'السبت')} ${DateFormat('d MMM').format(_weekStart.add(const Duration(days: 1)))}')),
            ButtonSegment(
                value: 'midweek',
                label: Text('${context.tr('Mid', 'منتصف')} ${DateFormat('EEE d', Localizations.localeOf(context).toLanguageTag()).format(sessionDayOf(_weekStart, 'midweek', ref.read(midweekIndexProvider)))}')),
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
          label: Text('${context.tr('Start', 'البدء')} ${DateFormat.Hm().format(start)}'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _building ? null : () => _build(startAt: s?.startAt),
          icon: _building
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome_motion),
          label: Text(s == null ? context.tr('Build timeline', 'إنشاء الجدول') : context.tr('Rebuild (resets ticks)', 'إعادة الإنشاء (تمسح العلامات)')),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(children: [
            const Icon(Icons.checklist_rtl, size: 48),
            const SizedBox(height: AppSpace.s),
            Text(
              _kind == 'midweek'
                  ? context.tr('No mid-week timeline yet. Build it to get the sauces, pickles and dressings for the rest of the week.',
                      'مفيش جدول لمنتصف الأسبوع لسه. اعمله عشان صوصات ومخللات باقي الأسبوع.')
                  : _kind == 'friday'
                  ? context.tr('No Friday timeline yet. Build it from this week\'s planned dinners and breakfasts.',
                      'مفيش جدول للجمعة لسه. اعمله من عشاء وفطار الأسبوع المخطط.')
                  : context.tr('No Saturday timeline yet. Build it to get the short prep and chef\'s night.',
                      'مفيش جدول للسبت لسه. اعمله عشان التحضير القصير وليلة الشيف.'),
              textAlign: TextAlign.center,
            ),
          ]),
        ),
      );

  List<Widget> _content(PrepSession s, Map<String, String> names, bool wide) {
    final tasks = decodeList(s.timelineJson, ScheduledTask.fromJson);
    final done = decodeDone(s.doneJson);
    final start = s.startAt ?? defaultStart(s.day, s.kind);
    final repo = ref.read(prepRepoProvider);
    final mise = ref.watch(miseSnapshotProvider(s.id)).value ?? MiseSnapshot.empty;
    final batches = mise.byTaskKey;
    final runningLabels = {for (final t in ref.watch(cookTimersProvider)) if (!t.alerted) t.label};
    bool timerRunning(ScheduledTask t) => runningLabels.contains(prepTimerLabel(context.isArabic ? (t.titleAr ?? t.title) : t.title));
    final stockById = {for (final b in ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[]) b.id: b};
    Future<void> toggleAsync(String key) async {
      final r = await repo.toggleDone(s, key);
      final label = r.label;
      if (label != null && r.done && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 8),
            content: Text(context.tr('Label: $label', 'الملصق: $label')),
          ));
      }
    }

    void toggle(String key) => toggleAsync(key);
    void info(ScheduledTask t) {
      final b = batches[t.key];
      if (b != null) _showBatch(context, b, s, done[t.key] ?? false, () => toggle(t.key), stock: stockById['pb-${s.id}-${b.key}']);
    }

    final makespan = sessionLengthMin(tasks);
    final window = windowMinutes(s.kind);
    final over = makespan - window;
    final nowMin = _now.difference(start).inMinutes;
    final isToday = dateOnly(_now) == dateOnly(s.day);

    final summary = _Summary(
      tasks: tasks,
      done: done,
      start: start,
      makespan: makespan,
      window: window,
      over: over,
      kind: s.kind,
      mise: mise,
    );
    // Bars on wide screens; a readable vertical agenda on a phone.
    final Widget lanes = wide
        ? _Gantt(tasks: tasks, done: done, start: start, nowMin: isToday ? nowMin : null, onTap: toggle, pxPerMin: 3.2)
        : _Agenda(tasks: tasks, done: done, start: start, nowMin: isToday ? nowMin : null, onTap: toggle);
    final nextUp = _NextUp(tasks: tasks, done: done, start: start, onTap: toggle, batches: batches, onInfo: info, onTimer: _startTimer, timerRunning: timerRunning);
    final byDish = _ByDish(tasks: tasks, done: done, start: start, names: names, onTap: toggle, batches: batches, onInfo: info, onTimer: _startTimer, timerRunning: timerRunning);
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
  final loc = Localizations.localeOf(context).toLanguageTag();
  final day = DateFormat('EEE', loc).format(ready);
  final String len;
  if (m >= 1440) {
    final d = (m / 1440).round();
    len = ar ? '$d ${d <= 2 ? (d == 1 ? 'يوم' : 'يومين') : 'أيام'}' : '$d day${d == 1 ? '' : 's'}';
  } else if (m >= 60) {
    len = ar ? '${(m / 60).round()} ساعة' : '${(m / 60).round()} h';
  } else {
    len = ar ? '$m د' : '$m min';
  }
  return ar ? 'بتستوي $len في التلاجة - جاهز $day' : 'rests $len in the fridge - ready $day';
}

String _clock(DateTime start, int min) => DateFormat.Hm().format(start.add(Duration(minutes: min)));

Color _whoColor(String who) => who == 'her' ? AppColors.her : AppColors.him;

class _Summary extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final int makespan, window, over;
  final String kind;
  final MiseSnapshot mise;
  const _Summary({
    required this.tasks,
    required this.done,
    required this.start,
    required this.makespan,
    required this.window,
    required this.over,
    required this.kind,
    this.mise = MiseSnapshot.empty,
  });

  String _jobList(BuildContext context) => mise.hints
      .map((h) => '${context.isArabic && (h.nameAr ?? '').isNotEmpty ? h.nameAr : h.name} (${h.minutes} ${context.tr('min', 'د')})')
      .join(', ');

  String _overrunText(BuildContext context) {
    final ar = context.isArabic;
    final by = _dur(over, ar: ar);
    final jobs = mise.hints.isEmpty ? null : _jobList(context);
    if (jobs != null) {
      return kind == 'midweek'
          ? context.tr('Over the 2 h cap by $by. Biggest jobs: $jobs. Make one on Friday or drop it from the house set.',
              'أكتر من حد الساعتين بـ $by. أكبر الشغل: $jobs. اعمل واحد الجمعة أو شيله من صوصات الأسبوع.')
          : context.tr('Over the window by $by even after moving what could move. Biggest jobs: $jobs. Make one at mid-week, drop it, or move a marinade to Thursday night.',
              'أكتر من الوقت المتاح بـ $by حتى بعد نقل اللي ينفع. أكبر الشغل: $jobs. اعمل واحد منتصف الأسبوع أو شيله أو انقل تتبيلة لليلة الخميس.');
    }
    return kind == 'midweek'
        ? context.tr('Over the 2 h cap by $by. Move a sauce to Friday or drop one from the house set.',
            'أكتر من حد الساعتين بـ $by. انقل صوص للجمعة أو شيل واحد من صوصات الأسبوع.')
        : context.tr('Over the window by $by. Move a marinade to Thursday night or drop a sauce.',
            'أكتر من الوقت المتاح بـ $by. انقل تتبيلة لليلة الخميس أو احذف صوص.');
  }

  String _movedText(BuildContext context) {
    final ar = context.isArabic;
    String name(FitNote m) => ar && (m.nameAr ?? '').isNotEmpty ? m.nameAr! : m.name;
    final out = [for (final m in mise.moved) if (m.to == kind) name(m)];
    final away = [for (final m in mise.moved) if (m.from == kind) '${name(m)} -> ${_sessionName(context, m.to)}'];
    return [
      if (out.isNotEmpty) context.tr('Moved here to fit the earlier session: ${out.join(', ')}.', 'اتنقل هنا عشان الجلسة اللي قبلها تلحق: ${out.join('، ')}.'),
      if (away.isNotEmpty) context.tr('Moved to a later session to fit: ${away.join(', ')}.', 'اتنقل لجلسة بعدها عشان نلحق: ${away.join('، ')}.'),
    ].join(' ');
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
            '${b.name}: mix it on the cook day when you take the protein out (${b.forDishes.join(', ')}). It is not a prep-session job.',
            '${name(b)}: اعملها يوم الطبخ وقت ما تطلّع البروتين (${b.forDishes.join('، ')}). مش شغل جلسة تحضير.'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final doneCount = tasks.where((t) => done[t.key] ?? false).length;
    final warn = over > 0;
    final theme = Theme.of(context);
    final windowLabel = kind == 'friday'
        ? context.tr('17:00-20:30, 3.5 h', '17:00-20:30، 3.5 ساعة')
        : (kind == 'midweek' ? context.tr('2 h cap', 'حد أقصى ساعتين') : context.tr('1 h', 'ساعة'));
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
                context.tr('Total ${_dur(makespan)} - done at ${_clock(start, makespan)}  (window $windowLabel)',
                    'الإجمالي ${_dur(makespan, ar: context.isArabic)} - ننتهي ${_clock(start, makespan)}  (الوقت المتاح $windowLabel)'),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ]),
          if (warn)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(_overrunText(context)),
            ),
          if (mise.moved.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(_movedText(context), style: theme.textTheme.bodyMedium),
            ),          for (final line in _reasonLines(context))
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(line, style: theme.textTheme.bodyMedium),
            ),
          const SizedBox(height: AppSpace.s),
          LinearProgressIndicator(value: tasks.isEmpty ? 0 : doneCount / tasks.length, minHeight: 8),
          const SizedBox(height: AppSpace.xs),
          Text(context.tr('$doneCount of ${tasks.length} tasks done', 'تم $doneCount من ${tasks.length} مهمة')),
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
    ? (m >= 60 ? '${m ~/ 60} س ${m % 60} د' : '$m د')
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
  static const _labelW = 64.0;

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
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700))),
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
                lane(context.tr('Abdelrahman', 'عبد الرحمن'), AppColors.him, him),
                const Divider(height: 8),
                lane(context.tr('Reem', 'ريم'), AppColors.her, her),
                const Divider(height: 8),
                lane(context.tr('Heat', 'النار'), Colors.brown, app, appliances: true),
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
  const _TaskTile({required this.task, required this.done, required this.start, required this.onTap, this.onInfo, this.onTimer, this.timerRunning = false});

  @override
  Widget build(BuildContext context) {
    final res = task.resource == null ? '' : ' - ${task.resource}';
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
  const _Agenda({required this.tasks, required this.done, required this.start, required this.nowMin, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final rows = [...tasks]..sort((a, b) => a.startMin != b.startMin ? a.startMin.compareTo(b.startMin) : a.key.compareTo(b.key));
    String whoName(ScheduledTask t) => switch (t.who) {
          'her' => context.tr('Reem', 'ريم'),
          _ => context.tr('Abdelrahman', 'عبد الرحمن'),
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
                        ? '${whoName(t)} - ${restReadyText(context, t, start)}'
                        : '${whoName(t)} - $dur ${ar ? 'د' : 'min'}${kn.isEmpty ? '' : ' - $kn'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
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
  const _NextUp({required this.tasks, required this.done, required this.start, required this.onTap, required this.batches, required this.onInfo, required this.onTimer, required this.timerRunning});

  @override
  Widget build(BuildContext context) {
    Widget section(String label, String who) {
      final mine = tasks.where((t) => t.who == who && t.kind != 'passive' && !(done[t.key] ?? false)).toList()
        ..sort((a, b) => a.startMin.compareTo(b.startMin));
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.s, AppSpace.xs, 0, AppSpace.xs),
              child: Text(context.tr('$label next up', 'التالي: $label'), style: TextStyle(fontWeight: FontWeight.w700, color: _whoColor(who), fontSize: 16)),
            ),
            if (mine.isEmpty) Padding(padding: const EdgeInsets.all(AppSpace.s), child: Text(context.tr('Nothing left. Nice.', 'خلصنا. برافو.'))),
            for (final t in mine.take(5)) _TaskTile(task: t, done: false, start: start, onTap: () => onTap(t.key), onInfo: batches.containsKey(t.key) ? () => onInfo(t) : null, onTimer: onTimer, timerRunning: timerRunning(t)),
          ]),
        ),
      );
    }

    return Column(children: [section(context.tr('Abdelrahman', 'عبد الرحمن'), 'him'), const SizedBox(height: AppSpace.s), section(context.tr('Reem', 'ريم'), 'her')]);
  }
}

class _ByDish extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final Map<String, String> names;
  final void Function(String key) onTap;
  final Map<String, PlannedBatch> batches;
  final void Function(ScheduledTask t) onInfo;
  final void Function(ScheduledTask t, {bool edit}) onTimer;
  final bool Function(ScheduledTask t) timerRunning;
  const _ByDish({required this.tasks, required this.done, required this.start, required this.names, required this.onTap, required this.batches, required this.onInfo, required this.onTimer, required this.timerRunning});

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
        return (names[a] ?? a).compareTo(names[b] ?? b);
      });
    return Column(children: [
      for (final id in ids)
        Card(
          child: ExpansionTile(
            title: Text(id == 'session' ? context.tr('Whole session', 'الجلسة كلها') : id == 'component' ? context.tr('Weekly mise (sauces, pickles, rubs)', 'تجهيزات الأسبوع (صوصات ومخللات وتتبيلات)') : (names[id] ?? id)),
            subtitle: Text(context.tr('${groups[id]!.where((t) => done[t.key] ?? false).length} of ${groups[id]!.length} done', 'تم ${groups[id]!.where((t) => done[t.key] ?? false).length} من ${groups[id]!.length}')),
            children: [
              for (final t in groups[id]!)
                _TaskTile(task: t, done: done[t.key] ?? false, start: start, onTap: () => onTap(t.key), onInfo: batches.containsKey(t.key) ? () => onInfo(t) : null, onTimer: onTimer, timerRunning: timerRunning(t)),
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
    final loc = Localizations.localeOf(context).toLanguageTag();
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
                  '${f.name} for ${f.dishName} on ${DateFormat('EEE d', loc).format(f.day)}: move this dinner earlier or make it at service.',
                  '${f.nameAr ?? f.name} لـ ${f.dishName} يوم ${DateFormat('EEE d', loc).format(f.day)}: قدّم العشا ده أو اعمله وقت التقديم.')),
            ),
        ]),
      ),
    );
  }
}

String _qtyLine(IngredientLine l, bool ar) {
  final q = l.qty;
  if (q == null) return '';
  final v = q >= 100 ? q.round().toString() : (q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(1));
  return '$v ${l.unit ?? ''}'.trim();
}

/// Scaled recipe, steps, container and use-by of one component batch + a printable label.
void _showBatch(BuildContext context, PlannedBatch b, PrepSession s, bool done, VoidCallback onToggle, {PrepBatch? stock}) {
  final ar = context.isArabic;
  final loc = Localizations.localeOf(context).toLanguageTag();
  final df = DateFormat('EEE d MMM', loc);
  final name = ar && (b.nameAr ?? '').isNotEmpty ? b.nameAr! : b.name;
  final container = ar && (b.containerAr ?? '').isNotEmpty ? b.containerAr : b.container;
  // One use-by formula everywhere: made on + keepsDays (freezer -> freezerDays). Already made: the
  // stock row's own made-on date; not yet: today, or the session day when it is still ahead.
  final today = dateOnly(DateTime.now());
  final madeOn = stock != null ? dateOnly(stock.madeOn) : (today.isAfter(dateOnly(s.day)) ? today : dateOnly(s.day));
  final useBy = stock != null ? dateOnly(stock.useBy) : b.useByWhenMadeOn(madeOn, s.day);
  final qtyText = _qtyLine(IngredientLine(name: '', qty: b.qty, unit: b.unit), ar);
  final needText = _qtyLine(IngredientLine(name: '', qty: b.needQty, unit: b.unit), ar);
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
              label: Text(b.frozen ? ctx.tr('Freeze it', 'يتجمد') : ctx.tr('Fridge', 'التلاجة'))),
          Chip(label: Text(ctx.tr('Use by ${df.format(useBy)}', 'يُستخدم قبل ${df.format(useBy)}'))),
          Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text(ctx.tr('${b.activeMin} min active${b.passiveMin > 0 ? ' + ${b.passiveMin} rest' : ''}', '${b.activeMin} د شغل${b.passiveMin > 0 ? ' + ${b.passiveMin} راحة' : ''}'))),
          if ((container ?? '').isNotEmpty) Chip(avatar: const Icon(Icons.inventory_2_outlined, size: 18), label: Text(container!)),
        ]),
        if (b.forDishes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: Text(ctx.tr('For: ${b.forDishes.join(', ')}', 'لـ: ${b.forDishes.join('، ')}')),
          ),
        if (b.why != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(ar && b.whyAr != null ? b.whyAr! : b.why!, style: Theme.of(ctx).textTheme.bodySmall),
          ),
        const SizedBox(height: AppSpace.m),
        Text(ctx.tr('Ingredients (scaled)', 'المكونات (بعد التكبير)'), style: Theme.of(ctx).textTheme.titleMedium),
        for (final l in b.lines)
          ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(l.name), trailing: Text(l.unit == 'to_taste' ? ctx.tr('to taste', 'على الذوق') : _qtyLine(l, ar), style: const TextStyle(fontSize: 16))),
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
              onPressed: () {
                Navigator.pop(ctx);
                onToggle();
              },
              icon: Icon(done ? Icons.undo : Icons.check),
              label: Text(done
                  ? ctx.tr('Not done', 'لسه')
                  : (b.frozen ? ctx.tr('Done, put it in the freezer', 'خلصت، حطه في الفريزر') : ctx.tr('Done, put it in the fridge', 'خلصت، حطه في التلاجة'))),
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
        onSubmitted: (_) => Navigator.pop(context, int.tryParse(_c.text)),
      ),
      actions: [
        TextButton(style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel', 'إلغاء'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop(context, int.tryParse(_c.text)),
          child: Text(context.tr('Start', 'ابدأ')),
        ),
      ],
    );
  }
}

/// Running timers pinned above the prep content: label, time left, cancel.
class _TimerStrip extends ConsumerStatefulWidget {
  const _TimerStrip();

  @override
  ConsumerState<_TimerStrip> createState() => _TimerStripState();
}

class _TimerStripState extends ConsumerState<_TimerStrip> {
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
    final now = DateTime.now();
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
