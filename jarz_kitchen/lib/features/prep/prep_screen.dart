import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import 'prep_repository.dart';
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
  late String _kind = DateTime.now().weekday == DateTime.saturday ? 'saturday' : 'friday';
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
  DateTime get _day => _kind == 'friday' ? _weekStart : _weekStart.add(const Duration(days: 1));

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
      body: async.when(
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
    );
  }

  Widget _controls(BuildContext context, PrepSession? s) {
    final start = s?.startAt ?? defaultStart(_day, _kind);
    return Wrap(
      spacing: AppSpace.m,
      runSpacing: AppSpace.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'friday', label: Text('${context.tr('Fri', 'الجمعة')} ${DateFormat('d MMM').format(_weekStart)}')),
            ButtonSegment(value: 'saturday', label: Text('${context.tr('Sat', 'السبت')} ${DateFormat('d MMM').format(_weekStart.add(const Duration(days: 1)))}')),
          ],
          selected: {_kind},
          onSelectionChanged: (v) => setState(() => _kind = v.first),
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
              _kind == 'friday'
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
    void toggle(String key) => repo.setDone(s, key, !(done[key] ?? false));

    final makespan = tasks.fold<int>(0, (m, t) => t.endMin > m ? t.endMin : m);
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
    );
    final lanes = _Gantt(
      tasks: tasks,
      done: done,
      start: start,
      nowMin: isToday ? nowMin : null,
      onTap: toggle,
      pxPerMin: wide ? 3.2 : 2.4,
    );
    final nextUp = _NextUp(tasks: tasks, done: done, start: start, onTap: toggle);
    final byDish = _ByDish(tasks: tasks, done: done, start: start, names: names, onTap: toggle);

    if (wide) {
      return [
        summary,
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

String _clock(DateTime start, int min) => DateFormat.Hm().format(start.add(Duration(minutes: min)));

Color _whoColor(String who) => who == 'her' ? AppColors.her : AppColors.him;

class _Summary extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final int makespan, window, over;
  final String kind;
  const _Summary({
    required this.tasks,
    required this.done,
    required this.start,
    required this.makespan,
    required this.window,
    required this.over,
    required this.kind,
  });

  @override
  Widget build(BuildContext context) {
    final doneCount = tasks.where((t) => done[t.key] ?? false).length;
    final warn = over > 0;
    final theme = Theme.of(context);
    final windowLabel = kind == 'friday' ? context.tr('17:00-20:30, 3.5 h', '17:00-20:30، 3.5 ساعة') : context.tr('1 h', 'ساعة');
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
              child: Text(context.tr('Over the window by ${_dur(over)}. Move a marinade to Thursday night or drop a sauce.',
                  'أكتر من الوقت المتاح بـ ${_dur(over, ar: context.isArabic)}. انقل تتبيلة لليلة الخميس أو احذف صوص.')),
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
    final end = tasks.fold<int>(60, (m, t) => t.endMin > m ? t.endMin : m) + 15;
    final width = end * pxPerMin;

    final him = <_Block>[], her = <_Block>[], app = <_Block>[];
    for (final t in tasks) {
      if (t.kind == 'hands') {
        (t.who == 'her' ? her : him).add(_Block(t, t.startMin, t.endMin));
      } else {
        if (t.kind != 'passive') {
          him.add(_Block(t, t.startMin, t.startMin + attentionOf(t), prefix: context.tr('Start: ', 'ابدأ: ')));
        }
        app.add(_Block(t, t.startMin, t.endMin));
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
  const _TaskTile({required this.task, required this.done, required this.start, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final res = task.resource == null ? '' : ' - ${task.resource}';
    final ar = context.isArabic;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(children: [
          Checkbox(value: done, onChanged: (_) => onTap(), visualDensity: VisualDensity.standard),
          Container(width: 4, height: 36, margin: const EdgeInsets.only(right: AppSpace.s), color: _whoColor(task.who)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(
                _ttl(context, task),
                style: TextStyle(fontSize: 16, decoration: done ? TextDecoration.lineThrough : null),
              ),
              Text(
                '${_clock(start, task.startMin)}-${_clock(start, task.endMin)}  (${task.endMin - task.startMin} ${ar ? 'د' : 'min'})$res',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _NextUp extends StatelessWidget {
  final List<ScheduledTask> tasks;
  final Map<String, bool> done;
  final DateTime start;
  final void Function(String key) onTap;
  const _NextUp({required this.tasks, required this.done, required this.start, required this.onTap});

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
            for (final t in mine.take(5)) _TaskTile(task: t, done: false, start: start, onTap: () => onTap(t.key)),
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
  const _ByDish({required this.tasks, required this.done, required this.start, required this.names, required this.onTap});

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
        return (names[a] ?? a).compareTo(names[b] ?? b);
      });
    return Column(children: [
      for (final id in ids)
        Card(
          child: ExpansionTile(
            title: Text(id == 'session' ? context.tr('Whole session', 'الجلسة كلها') : (names[id] ?? id)),
            subtitle: Text(context.tr('${groups[id]!.where((t) => done[t.key] ?? false).length} of ${groups[id]!.length} done', 'تم ${groups[id]!.where((t) => done[t.key] ?? false).length} من ${groups[id]!.length}')),
            children: [
              for (final t in groups[id]!)
                _TaskTile(task: t, done: done[t.key] ?? false, start: start, onTap: () => onTap(t.key)),
            ],
          ),
        ),
    ]);
  }
}
