// Track: weight trend, steps tiers, body metrics, dish ratings, dinner adherence.
// Logging is one tap: big keypad sheets, no forms.
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/clock.dart' show todayProvider;
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import 'health_sync.dart';
import 'track_repository.dart';
import 'track_widgets.dart';
import 'trend_math.dart';

class _SelectedPerson extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String p) => state = p;
}

/// Person chosen with the switch on Track; null = this phone's owner (or him).
final selectedPersonProvider = NotifierProvider<_SelectedPerson, String?>(_SelectedPerson.new);

class TrackScreen extends ConsumerWidget {
  const TrackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final device = ref.watch(devicePersonProvider);
    final person = ref.watch(selectedPersonProvider) ?? device.value ?? him;
    ref.watch(healthAutoSyncProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Track', 'المتابعة'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.m),
          children: [
            if (device.hasValue && device.value == null) ...[const DevicePersonCard(), const SizedBox(height: AppSpace.m)],
            Center(
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: him, label: FittedBox(fit: BoxFit.scaleDown, child: Text(personLabelOf(context, him), maxLines: 1, softWrap: false)), icon: const Icon(Icons.person)),
                  ButtonSegment(value: her, label: Text(personLabelOf(context, her)), icon: const Icon(Icons.person_outline)),
                ],
                selected: {person},
                style: ButtonStyle(minimumSize: WidgetStatePropertyAll(const Size(120, 48))),
                onSelectionChanged: (s) => ref.read(selectedPersonProvider.notifier).select(s.first),
              ),
            ),
            const SizedBox(height: AppSpace.m),
            TwoColumn(children: [
              _WeightCard(person: person),
              _StepsCard(person: person, isDevicePerson: device.value == person),
              _BodyMetricsCard(person: person),
              const _AdherenceCard(),
              _RatingsCard(person: person),
            ]),
            const SizedBox(height: AppSpace.xl),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ weight

class _WeightCard extends ConsumerStatefulWidget {
  const _WeightCard({required this.person});
  final String person;

  @override
  ConsumerState<_WeightCard> createState() => _WeightCardState();
}

class _WeightCardState extends ConsumerState<_WeightCard> {
  int _rangeDays = 90; // 0 = all

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final color = personColor(person);
    final weighIns = ref.watch(weighInsProvider(person)).value ?? const <WeighIn>[];
    final p = personById(ref.watch(peopleProvider).value ?? const [], person);
    final pts = [for (final w in weighIns) WeightPoint(w.day, w.kg)];
    final trend = ewmaTrend(pts);
    final now = trend.isEmpty ? null : trend.last.trend;
    final start = p?.startKg ?? (pts.isEmpty ? null : pts.first.kg);
    final goal = p?.goalKg;
    final rate = ratePerWeek(trend);
    final bmiNow = bmi(now, p?.heightCm);
    final progress = goalProgress(start, now, goal);
    final theme = Theme.of(context);

    Future<void> log() async {
      final db = ref.read(dbProvider);
      final last = weighIns.isEmpty ? null : weighIns.last;
      final r = await askWeighIn(context, person, lastKg: last?.kg, lastWaist: last?.waistCm, startKg: p?.startKg);
      if (r == null) return;
      await saveWeighIn(db, person, r.kg, waistCm: r.waist);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Saved ${fmtNum(r.kg)} kg', 'تم حفظ ${fmtNum(r.kg)} كجم'))));
      }
    }

    return SectionCard(
      title: context.tr('Weight', 'الوزن'),
      icon: Icons.monitor_weight_outlined,
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (now == null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.m),
            child: Text(context.tr('No weigh-ins yet. Step on the scale and log the first one: it takes two taps.', 'لسه مفيش وزن متسجل. اطلع على الميزان وسجّل أول وزن: بضغطتين بس.')),
          )
        else ...[
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtNum(now), style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: color)),
            const SizedBox(width: 6),
            Flexible(child: Padding(padding: const EdgeInsetsDirectional.only(bottom: 8), child: Text(context.tr('kg trend', 'كجم (المتوسط)'), overflow: TextOverflow.ellipsis))),
            if (rate != null)
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Directionality(textDirection: TextDirection.ltr, child: Text('${rate > 0 ? '+' : ''}${rate.toStringAsFixed(2)} ${context.tr('kg/week', 'كجم/أسبوع')}', style: theme.textTheme.titleMedium)),
                    Text(context.tr('last 2 weeks', 'آخر أسبوعين'), style: theme.textTheme.bodySmall),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: AppSpace.s),
          Row(children: [
            _Stat(context.tr('Start', 'البداية'), start == null ? '-' : fmtNum(start)),
            _Stat(context.tr('Now', 'دلوقتي'), fmtNum(now)),
            _Stat(context.tr('Goal', 'الهدف'), goal == null ? '-' : fmtNum(goal)),
            _Stat(context.tr('BMI', 'مؤشر الكتلة'), bmiNow == null ? '-' : bmiNow.toStringAsFixed(1)),
          ]),
          if (start != null) ...[
            const SizedBox(height: AppSpace.s),
            Text(
              start - now >= 0
                  ? context.tr('${fmtNum(start - now)} kg down from the start', 'نزل ${fmtNum(start - now)} كجم من البداية')
                  : context.tr('${fmtNum(now - start)} kg up from the start', 'زاد ${fmtNum(now - start)} كجم عن البداية'),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: AppSpace.s),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: progress, minHeight: 10, color: color),
            ),
            const SizedBox(height: 2),
            Text(context.tr('${(progress * 100).round()}% of the way to ${fmtNum(goal!)} kg', '${(progress * 100).round()}% من الطريق لـ ${fmtNum(goal)} كجم'), style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSpace.m),
          Wrap(spacing: 8, children: [
            for (final r in [(30, context.tr('4 weeks', '4 أسابيع')), (90, context.tr('3 months', '3 شهور')), (0, context.tr('All', 'الكل'))])
              ChoiceChip(label: Text(r.$2), selected: _rangeDays == r.$1, onSelected: (_) => setState(() => _rangeDays = r.$1)),
          ]),
          const SizedBox(height: AppSpace.s),
          SizedBox(height: 210, child: Directionality(textDirection: TextDirection.ltr, child: _WeightChart(trend: trend, goal: goal, color: color, rangeDays: _rangeDays))),
          const SizedBox(height: 4),
          Text(context.tr('Dots are scale readings, the line is the smoothed trend.', 'النقط هي قراءات الميزان والخط هو المتوسط المتحرك.'), style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: AppSpace.m),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppColors.onColor(color)),
            onPressed: log,
            icon: const Icon(Icons.add),
            label: Text(context.tr('Log weigh-in', 'سجّل الوزن'), style: const TextStyle(fontSize: 17)),
          ),
        ),
        if (weighIns.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s),
          for (final w in weighIns.reversed.take(4))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(w.source == 'health_connect' ? Icons.watch_outlined : Icons.edit_outlined, size: 20),
              title: Text(context.tr('${fmtNum(w.kg)} kg${w.waistCm == null ? '' : ' · waist ${fmtNum(w.waistCm!)} cm'}', '${fmtNum(w.kg)} كجم${w.waistCm == null ? '' : ' · الوسط ${fmtNum(w.waistCm!)} سم'}')),
              subtitle: Text(fmtDate(context, 'EEE d MMM', w.day)),
              trailing: IconButton(
                tooltip: context.tr('Delete', 'حذف'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => deleteWeighIn(ref.read(dbProvider), w.id),
              ),
            ),
        ],
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.trend, required this.goal, required this.color, required this.rangeDays});
  final List<TrendPoint> trend;
  final double? goal;
  final Color color;
  final int rangeDays;

  @override
  Widget build(BuildContext context) {
    if (trend.isEmpty) return const SizedBox.shrink();
    final last = trend.last.day;
    final shown = rangeDays == 0 ? trend : trend.where((t) => daysBetween(t.day, last) <= rangeDays).toList();
    final data = shown.isEmpty ? trend : shown;
    final origin = data.first.day;
    double x(DateTime d) => daysBetween(origin, d).toDouble();
    final raw = [for (final t in data) FlSpot(x(t.day), t.kg)];
    final line = [for (final t in data) FlSpot(x(t.day), t.trend)];
    var minY = data.map((t) => math.min(t.kg, t.trend)).reduce(math.min);
    var maxY = data.map((t) => math.max(t.kg, t.trend)).reduce(math.max);
    final showGoal = goal != null && minY - goal! <= 10 && goal! < minY;
    if (showGoal) minY = goal!;
    final pad = math.max(0.5, (maxY - minY) * 0.1);
    final yStep = niceYInterval(maxY - minY + 2 * pad);
    minY = ((minY - pad) / yStep).floorToDouble() * yStep;
    maxY = ((maxY + pad) / yStep).ceilToDouble() * yStep;
    final xStep = dayAxisInterval(math.max(1.0, x(data.last.day)));
    final maxX = math.max(1.0, x(data.last.day));
    final cs = Theme.of(context).colorScheme;
    return LineChart(LineChartData(
      minX: 0,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      gridData: FlGridData(show: true, horizontalInterval: yStep, drawVerticalLine: false, getDrawingHorizontalLine: (v) => FlLine(color: cs.outlineVariant, strokeWidth: 0.5)),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            interval: yStep,
            getTitlesWidget: (v, meta) => (v % yStep).abs() > 0.001 && (yStep - (v % yStep)).abs() > 0.001
                ? const SizedBox.shrink()
                : SideTitleWidget(meta: meta, child: Text(v.toStringAsFixed(0), style: const TextStyle(fontSize: 11))),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            interval: xStep,
            getTitlesWidget: (v, meta) {
              final day = dayAxisLabelDate(origin, v, x(data.last.day).round());
              if (day == null || !showDayLabel(v, maxX, xStep)) return const SizedBox.shrink();
              return SideTitleWidget(meta: meta, child: Text(fmtDate(context, 'd MMM', day), style: const TextStyle(fontSize: 10)));
            },
          ),
        ),
      ),
      extraLinesData: ExtraLinesData(horizontalLines: [
        if (showGoal)
          HorizontalLine(
            y: goal!,
            color: AppColors.herb,
            strokeWidth: 1.5,
            dashArray: [6, 4],
            label: HorizontalLineLabel(show: true, alignment: Alignment.topRight, labelResolver: (_) => '${context.tr('Goal', 'الهدف')} ${fmtNum(goal!)}', style: const TextStyle(fontSize: 11, color: AppColors.herb)),
          ),
      ]),
      lineTouchData: const LineTouchData(enabled: true),
      lineBarsData: [
        LineChartBarData(
          spots: raw,
          barWidth: 0,
          color: Colors.transparent,
          dotData: FlDotData(
            show: true,
            getDotPainter: (s, p, b, i) => FlDotCirclePainter(radius: 3, color: color.withValues(alpha: 0.4), strokeWidth: 0),
          ),
        ),
        LineChartBarData(
          spots: line,
          isCurved: line.length > 2,
          curveSmoothness: 0.15,
          color: color,
          barWidth: 3.5,
          dotData: const FlDotData(show: false),
        ),
      ],
    ));
  }
}

// ------------------------------------------------------------------ steps

class _StepsCard extends ConsumerWidget {
  const _StepsCard({required this.person, required this.isDevicePerson});
  final String person;
  final bool isDevicePerson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(metricsProvider(person)).value ?? const <DailyMetric>[];
    final byDay = <DateTime, int>{for (final m in metrics) if (m.steps != null) dateOnly(m.day): m.steps!};
    final now = ref.watch(todayProvider);
    final todaySteps = byDay[now];
    final avg = averageSteps(byDay, now);
    final tier = stepTier(avg);
    final color = personColor(person);
    final theme = Theme.of(context);
    final nf = NumberFormat.decimalPattern();

    Future<void> add() async {
      final r = await showKeypadSheet(context, title: context.tr('Steps today', 'خطوات النهارده'), color: color, fields: [
        KeypadField(label: context.tr('Steps', 'الخطوات'), unit: '', initial: todaySteps?.toDouble(), decimal: false, max: 100000),
      ]);
      if (r == null || r[0] == null) return;
      await saveMetric(ref.read(dbProvider), person, now, steps: r[0]!.round());
    }

    Future<void> sync() async {
      final messenger = ScaffoldMessenger.of(context);
      final res = await syncHealth(ref.read(dbProvider), requestIfMissing: true);
      messenger.showSnackBar(SnackBar(
        content: Text(res.granted
            ? context.tr('Synced ${res.days} days of steps and ${res.weighIns} weigh-ins', 'تمت مزامنة ${res.days} يوم خطوات و${res.weighIns} وزن')
            : (res.message == null ? context.tr('Nothing synced', 'مفيش حاجة اتزامنت') : _healthMessage(context, res.message!))),
      ));
    }

    final days = [for (var i = 13; i >= 0; i--) addDays(now, -i)];
    return SectionCard(
      title: context.tr('Steps', 'الخطوات'),
      icon: Icons.directions_walk,
      accent: color,
      trailing: tier.topReached ? Chip(label: Text(context.tr('Top tier', 'أعلى مستوى')), visualDensity: VisualDensity.compact) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(todaySteps == null ? '-' : nf.format(todaySteps), style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: color)),
          const SizedBox(width: 6),
          Flexible(child: Padding(padding: const EdgeInsetsDirectional.only(bottom: 8), child: Text(context.tr('today · target ${nf.format(tier.target)}', 'النهارده · الهدف ${nf.format(tier.target)}'), overflow: TextOverflow.ellipsis))),
        ]),
        const SizedBox(height: 4),
        Text(avg == null
            ? context.tr('No steps logged yet. Add today\'s count or sync Health Connect.', 'لسه مفيش خطوات متسجلة. أضف عدد النهارده أو زامن Health Connect.')
            : context.tr(
                '7-day average ${nf.format(avg.round())}. ${tier.topReached ? 'You are past the top tier: keep it.' : 'Beat ${nf.format(tier.target)} on average to move up to ${nf.format(stepTiers[math.min(tier.index + 1, stepTiers.length - 1)])}.'}',
                'متوسط 7 أيام ${nf.format(avg.round())}. ${tier.topReached ? 'عديت أعلى مستوى: كمّل كده.' : 'تعدّى متوسط ${nf.format(tier.target)} عشان تطلع لـ ${nf.format(stepTiers[math.min(tier.index + 1, stepTiers.length - 1)])}.'}')),
        const SizedBox(height: AppSpace.m),
        SizedBox(
          height: 150,
          child: Directionality(textDirection: TextDirection.ltr, child: BarChart(BarChartData(
            maxY: math.max(tier.target * 1.3, (byDay.values.isEmpty ? 0 : byDay.values.reduce(math.max)) * 1.1).toDouble(),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(enabled: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (v, meta) {
                    final d = days[v.toInt().clamp(0, days.length - 1)];
                    return SideTitleWidget(meta: meta, child: Text(fmtDate(context, 'E', d).substring(0, 1), style: const TextStyle(fontSize: 10)));
                  },
                ),
              ),
            ),
            extraLinesData: ExtraLinesData(horizontalLines: [
              HorizontalLine(y: tier.target.toDouble(), color: AppColors.herb, strokeWidth: 1.5, dashArray: [6, 4]),
            ]),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: (byDay[days[i]] ?? 0).toDouble(),
                    width: 12,
                    borderRadius: BorderRadius.circular(4),
                    color: (byDay[days[i]] ?? 0) >= tier.target ? AppColors.herb : color.withValues(alpha: 0.55),
                  ),
                ]),
            ],
          ))),
        ),
        const SizedBox(height: AppSpace.s),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: add, icon: const Icon(Icons.edit_outlined), label: Text(context.tr('Add steps', 'أضف خطوات')), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48))),
          if (healthSupported && isDevicePerson)
            OutlinedButton.icon(onPressed: sync, icon: const Icon(Icons.sync), label: Text(context.tr('Sync Health Connect', 'زامن Health Connect')), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48))),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ sleep / BP / glucose

class _BodyMetricsCard extends ConsumerWidget {
  const _BodyMetricsCard({required this.person});
  final String person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(metricsProvider(person)).value ?? const <DailyMetric>[];
    final color = personColor(person);
    final db = ref.read(dbProvider);
    DailyMetric? latest(bool Function(DailyMetric) has) {
      for (final m in metrics.reversed) {
        if (has(m)) return m;
      }
      return null;
    }

    final sleep = latest((m) => m.sleepHours != null);
    final bp = latest((m) => m.systolic != null && m.diastolic != null);
    final glu = latest((m) => m.fastingGlucose != null);
    String when(DailyMetric? m) => m == null ? context.tr('not logged', 'غير مسجل') : fmtDate(context, 'd MMM', m.day);

    Future<void> addSleep() async {
      final r = await showKeypadSheet(context, title: context.tr('Sleep last night', 'نوم إمبارح'), color: color, fields: [
        KeypadField(label: context.tr('Hours', 'الساعات'), unit: context.tr('h', 'س'), initial: sleep?.sleepHours, min: 1, max: 16),
      ]);
      if (r?[0] != null) await saveMetric(db, person, today(), sleepHours: r![0]);
    }

    Future<void> addBp() async {
      final r = await showKeypadSheet(context, title: context.tr('Blood pressure', 'ضغط الدم'), color: color, fields: [
        KeypadField(label: context.tr('Systolic (top)', 'الانقباضي (العالي)'), unit: 'mmHg', initial: bp?.systolic?.toDouble(), decimal: false, min: 60, max: 260),
        KeypadField(label: context.tr('Diastolic (bottom)', 'الانبساطي (الواطي)'), unit: 'mmHg', initial: bp?.diastolic?.toDouble(), decimal: false, min: 30, max: 160),
      ]);
      if (r != null && r[0] != null && r[1] != null) {
        await saveMetric(db, person, today(), systolic: r[0]!.round(), diastolic: r[1]!.round());
      }
    }

    Future<void> addGlucose() async {
      final r = await showKeypadSheet(context, title: context.tr('Fasting glucose', 'سكر صائم'), color: color, fields: [
        KeypadField(label: context.tr('Glucose', 'السكر'), unit: 'mg/dL', initial: glu?.fastingGlucose, decimal: false, min: 40, max: 500),
      ]);
      if (r?[0] != null) await saveMetric(db, person, today(), fastingGlucose: r![0]);
    }

    Widget tile(IconData icon, String label, String value, String sub, VoidCallback onTap) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 96), padding: const EdgeInsets.all(8)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 20),
                Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                Text(sub, style: Theme.of(context).textTheme.labelSmall),
              ]),
            ),
          ),
        );

    return SectionCard(
      title: context.tr('Sleep, blood pressure, glucose', 'النوم والضغط والسكر'),
      icon: Icons.favorite_outline,
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          tile(Icons.bedtime_outlined, context.tr('Sleep', 'النوم'), sleep == null ? '-' : context.tr('${fmtNum(sleep.sleepHours!)} h', '${fmtNum(sleep.sleepHours!)} س'), when(sleep), addSleep),
          tile(Icons.monitor_heart_outlined, context.tr('Blood pressure', 'ضغط الدم'), bp == null ? '-' : '${bp.systolic}/${bp.diastolic}', when(bp), addBp),
          tile(Icons.bloodtype_outlined, context.tr('Fasting glucose', 'سكر صائم'), glu == null ? '-' : fmtNum(glu.fastingGlucose!, decimal: false), when(glu), addGlucose),
        ]),
        const SizedBox(height: 4),
        Text(context.tr('Optional. Tap a tile to log today\'s reading. Snoring and waking tired are worth a sleep check.', 'اختياري. اضغط على مربع لتسجيل قراءة النهارده. الشخير والصحيان تعبان يستاهلوا فحص نوم.'), style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

// ------------------------------------------------------------------ adherence

class _AdherenceCard extends ConsumerWidget {
  const _AdherenceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayDay = ref.watch(todayProvider); // follows the clock: the 3-week window moves on Friday (R2-C12)
    final thisWeek = prepWeekStart(todayDay);
    final entries = ref.watch(dinnersProvider((from: addDays(thisWeek, -21), to: todayDay))).value ?? const <PlanEntry>[];
    final weeks = [for (var i = 0; i < 4; i++) addDays(thisWeek, -(7 * i))];
    final theme = Theme.of(context);
    final rows = <Widget>[];
    var any = false;
    for (final w in weeks) {
      final end = addDays(w, 6);
      final statuses = [
        for (final e in entries)
          if (e.dishId != null && !dateOnly(e.day).isBefore(w) && !dateOnly(e.day).isAfter(end)) e.status
      ];
      final a = adherence(statuses);
      if (a.planned > 0) any = true;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(w == thisWeek ? context.tr('This week', 'الأسبوع ده') : context.tr('Week of ${fmtDate(context, 'd MMM', w)}', 'أسبوع ${fmtDate(context, 'd MMM', w)}'))),
            Text(a.planned == 0 ? context.tr('no plan', 'مفيش خطة') : context.tr('${a.cooked} of ${a.planned} cooked', 'اتطبخ ${a.cooked} من ${a.planned}'), style: theme.textTheme.labelLarge),
          ]),
          const SizedBox(height: 4),
          ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: a.ratio, minHeight: 8, color: AppColors.herb)),
        ]),
      ));
    }
    return SectionCard(
      title: context.tr('Dinners: planned vs cooked', 'العشاء: المخطط والمطبوخ'),
      icon: Icons.checklist,
      child: any
          ? Column(children: rows)
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('No planned dinners yet. Plan the week and this fills itself in.', 'مفيش عشاء متخطط لسه. خطّط الأسبوع وده هيتملي لوحده.')),
              const SizedBox(height: AppSpace.s),
              FilledButton.tonal(onPressed: () => context.go('/plan'), child: Text(context.tr('Open the plan', 'افتح الخطة'))),
            ]),
    );
  }
}

// ------------------------------------------------------------------ ratings

class _RatingsCard extends ConsumerStatefulWidget {
  const _RatingsCard({required this.person});
  final String person;

  @override
  ConsumerState<_RatingsCard> createState() => _RatingsCardState();
}

class _RatingsCardState extends ConsumerState<_RatingsCard> {
  String? _verdict; // null = all
  bool _both = false;
  int _shown = 8;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(ratingsProvider).value ?? const <Rating>[];
    final dishes = ref.watch(dishesByIdProvider).value ?? const <String, Dish>{};
    final list = [
      for (final r in all)
        if ((_both || r.person == widget.person) && (_verdict == null || r.verdict == _verdict)) r
    ];
    final counts = {for (final v in const ['keep', 'tweak', 'drop']) v: all.where((r) => (_both || r.person == widget.person) && r.verdict == v).length};
    return SectionCard(
      title: context.tr('Dish ratings', 'تقييم الأكلات'),
      icon: Icons.thumbs_up_down_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          ChoiceChip(label: Text(context.tr('All', 'الكل')), selected: _verdict == null, onSelected: (_) => setState(() => _verdict = null)),
          for (final v in const ['keep', 'tweak', 'drop'])
            ChoiceChip(
              label: Text('${verdictLabelOf(context, v)} ${counts[v]}'),
              selected: _verdict == v,
              onSelected: (_) => setState(() => _verdict = _verdict == v ? null : v),
            ),
          FilterChip(label: Text(context.tr('Both of us', 'إحنا الاتنين')), selected: _both, onSelected: (s) => setState(() => _both = s)),
        ]),
        const SizedBox(height: AppSpace.s),
        if (list.isEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('No ratings yet. After dinner, tap keep, tweak or drop on the Today screen: it takes one tap and picks next month\'s menu.', 'لسه مفيش تقييمات. بعد العشاء اضغط أبقيه أو عدّله أو احذفه في شاشة النهارده: ضغطة واحدة وبتختار منيو الشهر الجاي.')),
            const SizedBox(height: AppSpace.s),
            FilledButton.tonal(onPressed: () => context.go('/'), child: Text(context.tr('Go to Today', 'روح لشاشة النهارده'))),
          ])
        else ...[
          for (final r in list.take(_shown))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(radius: 14, backgroundColor: personColor(r.person), child: Text(personLabelOf(context, r.person).substring(0, 1), style: const TextStyle(color: Colors.white, fontSize: 12))),
              title: Text(dishes[r.dishId] != null ? dishTitle(context, dishes[r.dishId]!) : r.dishId),
              subtitle: Text(fmtDate(context, 'EEE d MMM', r.day) + ((r.note ?? '').isEmpty ? '' : ' · ${r.note}')),
              trailing: Chip(
                label: Text(verdictLabelOf(context, r.verdict)),
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: verdictColor(r.verdict)),
                labelStyle: TextStyle(color: verdictColor(r.verdict), fontWeight: FontWeight.w600),
              ),
            ),
          if (list.length > _shown)
            TextButton(onPressed: () => setState(() => _shown += 12), child: Text(context.tr('Show more (${list.length - _shown})', 'اعرض أكتر (${list.length - _shown})'))),
        ],
      ]),
    );
  }
}

String verdictLabelOf(BuildContext context, String v) => switch (v) {
      'keep' => context.tr('Keep', 'أبقيه'),
      'tweak' => context.tr('Tweak', 'عدّله'),
      'drop' => context.tr('Drop', 'احذفه'),
      _ => v,
    };

/// Arabic for the fixed Health Connect messages produced in health_sync.dart.
String _healthMessage(BuildContext context, String m) => switch (m) {
      'Health Connect is Android only.' => context.tr(m, 'Health Connect متاح على أندرويد فقط.'),
      'Choose whose phone this is first.' => context.tr(m, 'اختار الأول التليفون ده بتاع مين.'),
      'Health Connect is not installed on this phone.' => context.tr(m, 'Health Connect مش متسطّب على التليفون ده.'),
      'No Health Connect permission granted.' => context.tr(m, 'لم يتم منح إذن Health Connect.'),
      _ => m.startsWith('Sync failed:') ? context.tr(m, 'فشلت المزامنة:${m.substring('Sync failed:'.length)}') : m,
    };

String verdictLabel(String v) => switch (v) { 'keep' => 'Keep', 'tweak' => 'Tweak', 'drop' => 'Drop', _ => v };
Color verdictColor(String v) => switch (v) { 'keep' => AppColors.herb, 'tweak' => AppColors.saffron, 'drop' => AppColors.chili, _ => Colors.grey };
