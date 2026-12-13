// Sprint review screen (/coach/sprint/:id) and the "start next sprint" form (/coach/sprint-new).
import '../../core/nav.dart';
import '../../core/l10n/person_names.dart' show personLabelById;
import 'dart:math' as math;

import 'package:drift/drift.dart' show OrderingTerm, BooleanExpressionOperators;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../track/track_repository.dart';
import '../track/track_widgets.dart';
import '../track/trend_math.dart';
import 'sprint.dart';
import 'sprint_repository.dart';
import 'sprint_review.dart';

String sprintStatusLabel(BuildContext c, SprintStatus s) => switch (s) {
      SprintStatus.current => c.tr('Current', 'الحالي'),
      SprintStatus.ended => c.tr('Ended', 'انتهى'),
      SprintStatus.next => c.tr('Next', 'الجاي'),
    };

/// "Sprint 01" shown in the app language ("سبرنت 01"); custom names stay as typed.
String sprintName(BuildContext c, Sprint s) {
  final m = RegExp(r'^Sprint (\d+)$').firstMatch(s.name);
  return m == null ? s.name : c.tr(s.name, 'سبرنت ${m.group(1)}');
}

String _range(BuildContext c, Sprint s) => '${fmtDate(c, 'd MMM y', s.start)} - ${fmtDate(c, 'd MMM y', s.end)}';

class SprintReviewScreen extends ConsumerWidget {
  const SprintReviewScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(sprintReviewProvider(id));
    return Scaffold(
      appBar: AppBar(leading: deepLinkBack(context, '/coach'), title: Text(context.tr('Sprint review', 'مراجعة السبرنت'))),
      body: review.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(context.tr('Could not build the review: $e', 'مقدرناش نعمل المراجعة: $e')))),
        data: (r) => _ReviewBody(r: r),
      ),
    );
  }
}

class _ReviewBody extends ConsumerWidget {
  const _ReviewBody({required this.r});
  final SprintReview r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final all = ref.watch(sprintListProvider);
    final hasNext = all.any((s) => s.start.isAfter(r.sprint.end));
    final saved = (ref.watch(sprintNotesProvider).value ?? const <CoachNote>[]).any((n) => n.id == 'coach-sprint-${r.sprint.id}');
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      Text(sprintName(context, r.sprint), style: tt.headlineSmall),
      Text('${_range(context, r.sprint)} · ${sprintStatusLabel(context, r.status)}', style: tt.bodyMedium),
      if (r.sprint.notes.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.sprint.notes)),
      const SizedBox(height: AppSpace.s),
      if (r.dataStartsLate && r.dataStart != null)
        Card(
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(context.tr(
              'The app has data from ${fmtDate(context, 'd MMM y', r.dataStart!)}; earlier weeks were tracked outside the app.',
              'التطبيق عنده بيانات من ${fmtDate(context, 'd MMM y', r.dataStart!)}؛ الأسابيع اللي قبل كده اتتابعت برة التطبيق.',
            )),
          ),
        ),
      if (r.dataStart == null)
        Card(child: ListTile(leading: const Icon(Icons.info_outline), title: Text(context.tr('No data in the app yet, so this review is mostly empty.', 'مفيش بيانات في التطبيق لسه، فالمراجعة شبه فاضية.')))),
      for (final p in ['him', 'her']) _PersonCard(person: p, s: r.people[p]!, sprint: r.sprint),
      _MealsCard(r: r),
      _RatingsCard(r: r),
      Card(
        child: ListTile(
          leading: const Icon(Icons.fitness_center),
          title: Text(context.tr('Workouts: ${personLabelById(context, 'him')} ${r.workouts['him']}, ${personLabelById(context, 'her')} ${r.workouts['her']}', 'التمارين: ${personLabelById(context, 'him')} ${r.workouts['him']}، ${personLabelById(context, 'her')} ${r.workouts['her']}')),
          subtitle: Text(context.tr('Swim sessions: ${personLabelById(context, 'him')} ${r.swims['him']}, ${personLabelById(context, 'her')} ${r.swims['her']}', 'جلسات السباحة: ${personLabelById(context, 'him')} ${r.swims['him']}، ${personLabelById(context, 'her')} ${r.swims['her']}')),
        ),
      ),
      const SizedBox(height: AppSpace.s),
      SizedBox(
        height: 56,
        child: OutlinedButton.icon(
          icon: Icon(saved ? Icons.check : Icons.save_outlined),
          label: Text(saved ? context.tr('Saved - save again', 'اتحفظت - احفظ تاني') : context.tr('Save review', 'احفظ المراجعة')),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final text = context.tr('Sprint review saved.', 'مراجعة السبرنت اتحفظت.');
            await saveSprintReviewNote(ref.read(dbProvider), r);
            messenger.showSnackBar(SnackBar(content: Text(text)));
          },
        ),
      ),
      if (r.status == SprintStatus.ended && !hasNext) ...[
        const SizedBox(height: AppSpace.s),
        SizedBox(
          height: 56,
          child: FilledButton.icon(
            icon: const Icon(Icons.flag_outlined),
            label: Text(context.tr('Start next sprint', 'ابدأ السبرنت الجاي')),
            onPressed: () => context.push('/coach/sprint-new?after=${r.sprint.id}'),
          ),
        ),
      ],
      const SizedBox(height: AppSpace.l),
    ]);
  }
}

class _PersonCard extends ConsumerWidget {
  const _PersonCard({required this.person, required this.s, required this.sprint});
  final String person;
  final SprintPersonStats s;
  final Sprint sprint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = personColor(person);
    String kg(double v) => '${fmtNum(v)} ${context.tr('kg', 'كجم')}';
    String signed(double v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${fmtNum(v.abs())}';
    Widget line(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 4, child: Text(a)), Expanded(flex: 5, child: Text(b, style: const TextStyle(fontWeight: FontWeight.w600)))]),
        );
    Future<void> logWeight() async {
      final db = ref.read(dbProvider);
      final last = (await ref.read(weighInsProvider(person).future)).lastOrNull;
      if (!context.mounted) return;
      final res = await askWeighIn(context, person, lastKg: last?.kg, lastWaist: last?.waistCm, startKg: s.startKg);
      if (res == null) return;
      await saveWeighIn(db, person, res.kg, waistCm: res.waist);
    }

    final pts = [for (final p in s.points) p];
    return SectionCard(
      title: personLabelOf(context, person),
      icon: Icons.monitor_weight_outlined,
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (s.latestKg == null) Text(context.tr('No weigh-in in this sprint yet.', 'مفيش وزن متسجل في السبرنت ده لسه.')),
        if (s.startKg != null)
          line(context.tr('Start', 'البداية'),
              '${kg(s.startKg!)}${s.startDay == null ? '' : ' · ${fmtDate(context, 'd MMM', s.startDay!)}'}${s.startFromProfile ? ' ${context.tr('(profile)', '(من الملف)')}' : ''}'),
        if (s.latestKg != null) line(context.tr('Latest', 'آخر وزن'), '${kg(s.latestKg!)} · ${fmtDate(context, 'd MMM', s.latestDay!)}'),
        if (s.changeKg != null) line(context.tr('Change', 'التغيير'), '${signed(s.changeKg!)} ${context.tr('kg', 'كجم')}${s.changePct == null ? '' : ' (${signed(s.changePct!)}%)'}'),
        if (s.kgPerWeek != null) line(context.tr('Average per week', 'المتوسط في الأسبوع'), '${signed(s.kgPerWeek!)} ${context.tr('kg/week', 'كجم/أسبوع')}'),
        if (s.goalKg != null) line(context.tr('Sprint goal', 'هدف السبرنت'), '${kg(s.goalKg!)}${s.goalProgress == null ? '' : ' · ${(s.goalProgress! * 100).round()}%'}'),
        if (s.goalProgress != null) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: LinearProgressIndicator(value: s.goalProgress, color: color, minHeight: 8, borderRadius: BorderRadius.circular(4))),
        if (pts.length >= 2) SizedBox(height: 150, child: Directionality(textDirection: TextDirection.ltr, child: _MiniChart(points: pts, goal: s.goalKg, color: color))),
        if (s.needsWeighIn && !ref.watch(clockProvider).isAfter(addDays(sprint.end, sprintEndGraceDays)))
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppColors.onColor(color)),
                icon: const Icon(Icons.scale),
                label: Text(context.tr("Log today's weight", 'سجّل وزن النهارده')),
                onPressed: logWeight,
              ),
            ),
          ),
      ]),
    );
  }
}

class _MiniChart extends StatelessWidget {
  const _MiniChart({required this.points, required this.goal, required this.color});
  final List<WeightPoint> points;
  final double? goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final trend = ewmaTrend(points);
    final origin = trend.first.day;
    double x(DateTime d) => daysBetween(origin, d).toDouble();
    var minY = trend.map((t) => math.min(t.kg, t.trend)).reduce(math.min);
    var maxY = trend.map((t) => math.max(t.kg, t.trend)).reduce(math.max);
    final showGoal = goal != null && goal! < minY && minY - goal! <= 10;
    if (showGoal) minY = goal!;
    final yStep = niceYInterval(maxY - minY + 2);
    minY = ((minY - 1) / yStep).floorToDouble() * yStep;
    maxY = ((maxY + 1) / yStep).ceilToDouble() * yStep;
    final maxX = math.max(1.0, x(trend.last.day));
    final xStep = dayAxisInterval(maxX, maxLabels: 3);
    final cs = Theme.of(context).colorScheme;
    return LineChart(LineChartData(
      minX: 0,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      gridData: FlGridData(drawVerticalLine: false, horizontalInterval: yStep, getDrawingHorizontalLine: (v) => FlLine(color: cs.outlineVariant, strokeWidth: 0.5)),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 36, interval: yStep, getTitlesWidget: (v, m) => (v % yStep).abs() > 0.001 && (yStep - (v % yStep)).abs() > 0.001 ? const SizedBox.shrink() : SideTitleWidget(meta: m, child: Text(v.toStringAsFixed(0), style: const TextStyle(fontSize: 10))))),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: xStep,
            getTitlesWidget: (v, m) {
              final day = dayAxisLabelDate(origin, v, x(trend.last.day).round());
              if (day == null || !showDayLabel(v, maxX, xStep)) return const SizedBox.shrink();
              return SideTitleWidget(meta: m, child: Text(fmtDate(context, 'd MMM', day), style: const TextStyle(fontSize: 10)));
            },
          ),
        ),
      ),
      extraLinesData: ExtraLinesData(horizontalLines: [if (showGoal) HorizontalLine(y: goal!, color: AppColors.herb, strokeWidth: 1.5, dashArray: [6, 4])]),
      lineBarsData: [
        LineChartBarData(spots: [for (final t in trend) FlSpot(x(t.day), t.kg)], barWidth: 0, color: Colors.transparent, dotData: FlDotData(show: true, getDotPainter: (s, p, b, i) => FlDotCirclePainter(radius: 3, color: color.withValues(alpha: 0.4), strokeWidth: 0))),
        LineChartBarData(spots: [for (final t in trend) FlSpot(x(t.day), t.trend)], isCurved: trend.length > 2, curveSmoothness: 0.15, color: color, barWidth: 3, dotData: const FlDotData(show: false)),
      ],
    ));
  }
}

class _MealsCard extends StatelessWidget {
  const _MealsCard({required this.r});
  final SprintReview r;

  @override
  Widget build(BuildContext context) {
    final p = r.protein;
    return SectionCard(
      title: context.tr('Dinners', 'العشا'),
      icon: Icons.dinner_dining_outlined,
      child: r.dinnersPlanned == 0
          ? Text(context.tr('No dinners were planned in the app during this sprint.', 'مفيش عشا اتخطط في التطبيق خلال السبرنت ده.'))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr(
                'Cooked ${r.dinnersCooked} of ${r.dinnersPlanned} dinners in these dates · skipped ${r.dinnersSkipped} · eaten out ${r.dinnersEatenOut} · still planned ${r.dinnersStillPlanned}',
                'اتطبخ ${r.dinnersCooked} من ${r.dinnersPlanned} عشا في التواريخ دي · اتخطى ${r.dinnersSkipped} · أكل برة ${r.dinnersEatenOut} · لسه متخطط ${r.dinnersStillPlanned}',
              )),
              const SizedBox(height: 4),
              Text(context.tr(
                'Protein (dinners dated ${fmtDate(context, 'd MMM', r.sprint.start)} to ${fmtDate(context, 'd MMM', r.sprint.end)} only): ${p['chicken']} chicken, ${p['red_meat']} red meat, ${p['seafood']} seafood. ${r.weeksOnRhythm} of ${r.rhythmWeeks} full week(s) hit the 3 / 2 / 2 rhythm.',
                'البروتين (العشا في التواريخ دي بس: ${fmtDate(context, 'd MMM', r.sprint.start)} لحد ${fmtDate(context, 'd MMM', r.sprint.end)}): ${p['chicken']} فراخ، ${p['red_meat']} لحمة، ${p['seafood']} بحري. ${r.weeksOnRhythm} من ${r.rhythmWeeks} أسبوع كامل حققوا إيقاع 3 / 2 / 2.',
              )),
            ]),
    );
  }
}

class _RatingsCard extends StatelessWidget {
  const _RatingsCard({required this.r});
  final SprintReview r;

  String _verdict(BuildContext c, String v) => switch (v) {
        'keep' => c.tr('keep', 'نحتفظ'),
        'tweak' => c.tr('tweak', 'نعدّل'),
        'drop' => c.tr('drop', 'نستبعد'),
        _ => v,
      };

  @override
  Widget build(BuildContext context) {
    Widget list(String title, List<DishScore> l) => l.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final d in l) Text('${d.name} · ${d.score.toStringAsFixed(1)}/5${d.count > 1 ? ' (${d.count}x)' : ''}'),
            ]),
          );
    final empty = r.top.isEmpty && r.breakfasts.isEmpty;
    return SectionCard(
      title: context.tr('Dishes', 'الأطباق'),
      icon: Icons.star_outline,
      child: empty
          ? Text(context.tr('No dish ratings in this sprint yet.', 'مفيش تقييمات للأطباق في السبرنت ده لسه.'))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              list(context.tr('Top dinners', 'أحسن عشا'), r.top),
              list(context.tr('Lowest dinners', 'أضعف عشا'), r.bottom),
              if (r.dropped.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${context.tr('Dropped', 'اتستبعد')}: ${r.dropped.join(', ')}')),
              if (r.breakfasts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${context.tr('Breakfasts tried', 'فطار جربناه')}: ${r.breakfasts.entries.map((e) => '${e.key} (${_verdict(context, e.value)})').join(', ')}'),
                ),
            ]),
    );
  }
}

// ------------------------------------------------------------------ start next sprint

class SprintFormScreen extends ConsumerStatefulWidget {
  const SprintFormScreen({super.key, this.afterId});
  final String? afterId;
  @override
  ConsumerState<SprintFormScreen> createState() => _SprintFormScreenState();
}

class _SprintFormScreenState extends ConsumerState<SprintFormScreen> {
  final _name = TextEditingController();
  final _him = TextEditingController();
  final _her = TextEditingController();
  final _notes = TextEditingController();
  late DateTime _start;
  late DateTime _end;
  bool _ready = false;
  String _basisHim = '';
  String _basisHer = '';

  @override
  void dispose() {
    _name.dispose();
    _him.dispose();
    _her.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final db = ref.read(dbProvider);
    final all = await loadSprints(db);
    final prev = all.where((s) => s.id == widget.afterId).firstOrNull ?? all.last;
    Future<double?> latest(String p) async => (await (db.select(db.weighIns)
              ..where((t) => t.person.equals(p) & t.deleted.equals(false))
              ..orderBy([(t) => OrderingTerm.desc(t.day)])
              ..limit(1))
            .get())
        .firstOrNull
        ?.kg;
    final ppl = await (db.select(db.people)..where((t) => t.deleted.equals(false))).get();
    double? startOf(String id) => ppl.where((p) => p.id == id).firstOrNull?.startKg;
    final d = nextSprintDefaults(prev, all,
        latestHimKg: await latest(him), latestHerKg: await latest(her), startHimKg: startOf(him), startHerKg: startOf(her));
    final lh = await latest(him), lr = await latest(her);
    String basis(double? lat, double? start, double step) {
      final b = lat ?? start;
      if (b == null) return '';
      return context.tr('${fmtNum(b)} kg ${lat != null ? 'latest weigh-in' : 'start weight'} - ${fmtNum(step)} kg', '${fmtNum(b)} كجم ${lat != null ? 'آخر وزن' : 'وزن البداية'} - ${fmtNum(step)} كجم');
    }
    if (!mounted) return;
    _basisHim = basis(lh, startOf(him), 13);
    _basisHer = basis(lr, startOf(her), 3);
    setState(() {
      _name.text = d.name;
      _start = d.start;
      _end = d.end;
      _him.text = d.goalHimKg == null ? '' : fmtNum(d.goalHimKg!);
      _her.text = d.goalHerKg == null ? '' : fmtNum(d.goalHerKg!);
      _ready = true;
    });
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _pick(bool isStart) async {
    final cur = isStart ? _start : _end;
    final d = await showDatePicker(context: context, initialDate: cur, firstDate: DateTime(2026), lastDate: DateTime(2030));
    if (d == null) return;
    setState(() {
      if (isStart) {
        _start = dateOnly(d);
        if (!_end.isAfter(_start)) _end = addDays(_start, 90);
      } else {
        _end = dateOnly(d);
      }
    });
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  final _once = OnceGuard();

  Future<void> _save() => _once.run(_saveOnce);

  Future<void> _saveOnce() async {
    final db = ref.read(dbProvider);
    final all = await loadSprints(db);
    final name = _name.text.trim().isEmpty ? 'Sprint ${all.length + 1}' : _name.text.trim();
    var id = 's${(all.length + 1).toString().padLeft(2, '0')}';
    while (all.any((s) => s.id == id)) {
      id = '${id}x';
    }
    if (!_end.isAfter(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('The end must be after the start.', 'النهاية لازم تبقى بعد البداية.'))));
      return;
    }
    await addSprint(db, Sprint(id: id, name: name, start: _start, end: _end, goalHimKg: _num(_him), goalHerKg: _num(_her), notes: _notes.text.trim()));
    if (mounted && ModalRoute.of(context)?.isCurrent == true) popOrGo(context, '/coach');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: deepLinkBack(context, '/coach'), title: Text(context.tr('Start next sprint', 'ابدأ السبرنت الجاي'))),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
              TextField(controller: _name, decoration: InputDecoration(labelText: context.tr('Name', 'الاسم'), border: const OutlineInputBorder())),
              const SizedBox(height: AppSpace.s),
              ListTile(
                minVerticalPadding: 12,
                leading: const Icon(Icons.event),
                title: Text(context.tr('Start', 'البداية')),
                subtitle: Text(fmtDate(context, 'EEE d MMM y', _start)),
                onTap: () => _pick(true),
              ),
              ListTile(
                minVerticalPadding: 12,
                leading: const Icon(Icons.event_available),
                title: Text(context.tr('End', 'النهاية')),
                subtitle: Text(fmtDate(context, 'EEE d MMM y', _end)),
                onTap: () => _pick(false),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(
                controller: _him,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.tr('${personLabelById(context, 'him')} goal for ${_name.text} (kg)', 'هدف ${personLabelById(context, 'him')} في ${_name.text} (كجم)'), helperText: _basisHim.isEmpty ? null : _basisHim, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(
                controller: _her,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.tr('${personLabelById(context, 'her')} goal for ${_name.text} (kg)', 'هدف ${personLabelById(context, 'her')} في ${_name.text} (كجم)'), helperText: _basisHer.isEmpty ? null : _basisHer, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(controller: _notes, maxLines: 3, decoration: InputDecoration(labelText: context.tr('Notes', 'ملاحظات'), border: const OutlineInputBorder())),
              const SizedBox(height: AppSpace.m),
              SizedBox(height: 56, child: FilledButton.icon(icon: const Icon(Icons.check), label: Text(context.tr('Start sprint', 'ابدأ السبرنت')), onPressed: _once.running ? null : () async { await _save(); if (mounted) setState(() {}); })),
            ]),
    );
  }
}
