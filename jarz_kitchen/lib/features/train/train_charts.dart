// Progress charts (fl_chart): top-set weight per exercise and swim distance per session.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'train_i18n.dart';
import 'train_models.dart';

class _Line extends StatelessWidget {
  final List<ProgressPoint> points;
  final Color color;
  final String unit;
  const _Line({required this.points, required this.color, required this.unit});

  String _unit(BuildContext c) => c.isArabic ? (unit == 'kg' ? 'كجم' : (unit == 'm' ? 'م' : unit)) : unit;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('d MMM', Localizations.localeOf(context).toLanguageTag());
    final spots = [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].value)];
    final maxY = points.map((p) => p.value).fold<double>(0, (a, b) => b > a ? b : a);
    final minY = points.map((p) => p.value).fold<double>(maxY, (a, b) => b < a ? b : a);
    final pad = (maxY - minY).abs() < 1 ? 2.0 : (maxY - minY) * 0.2;
    final interval = (points.length / 4).ceilToDouble().clamp(1, 100).toDouble();
    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minY: (minY - pad).clamp(0, double.infinity),
          maxY: maxY + pad,
          gridData: const FlGridData(drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (v, meta) => SideTitleWidget(meta: meta, child: Text(v.toStringAsFixed(0), style: Theme.of(context).textTheme.labelSmall)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: interval,
                reservedSize: 28,
                getTitlesWidget: (v, meta) {
                  final i = v.round();
                  if (i < 0 || i >= points.length || (v - i).abs() > 0.01) return const SizedBox.shrink();
                  return SideTitleWidget(meta: meta, child: Text(df.format(points[i].date), style: Theme.of(context).textTheme.labelSmall));
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (touched) => [
                for (final s in touched)
                  LineTooltipItem(
                    points[s.x.round()].reps > 0 ? '${_f(points[s.x.round()].value)} ${_unit(context)} x ${points[s.x.round()].reps}' : '${_f(points[s.x.round()].value)} ${_unit(context)}',
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: false,
              color: color,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(show: true, color: color.withValues(alpha: 0.12)),
            ),
          ],
        ),
      ),
    );
  }
}

String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Per-exercise chart with an exercise dropdown.
class ExerciseProgressCard extends StatelessWidget {
  final List<WorkoutSession> sessions;
  final List<WorkoutSet> sets;
  final Map<String, Exercise> exercises;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final Color color;
  const ExerciseProgressCard({
    super.key,
    required this.sessions,
    required this.sets,
    required this.exercises,
    required this.selectedId,
    required this.onSelect,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ids = loggedExerciseIds(sessions, sets).where(exercises.containsKey).toList()..sort((a, b) => exName(context, exercises[a]).compareTo(exName(context, exercises[b])));
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Lift progress', 'تقدم الأوزان'), style: t.titleMedium),
          const SizedBox(height: AppSpace.s),
          if (ids.isEmpty)
            Text(context.tr('Finish a workout and your top set per exercise shows up here.', 'خلّص تمرين وأعلى مجموعة لكل تمرين هتظهر هنا.'))
          else ...[
            DropdownButtonFormField<String>(
              initialValue: ids.contains(selectedId) ? selectedId : ids.first,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('Exercise', 'التمرين')),
              items: [for (final id in ids) DropdownMenuItem(value: id, child: Text(exName(context, exercises[id]), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => v == null ? null : onSelect(v),
            ),
            const SizedBox(height: AppSpace.m),
            Builder(builder: (_) {
              final id = ids.contains(selectedId) ? selectedId! : ids.first;
              final pts = exercisePoints(sessions, sets, id);
              if (pts.length < 2) return Text(pts.isEmpty ? context.tr('No data yet.', 'مفيش بيانات لسه.') : context.tr('Top set so far: ${_f(pts.first.value)} kg x ${pts.first.reps}. One more session draws the line.', 'أعلى مجموعة لحد دلوقتي: ${_f(pts.first.value)} كجم x ${pts.first.reps}. تمرين كمان ويترسم الخط.'));
              return _Line(points: pts, color: color, unit: 'kg');
            }),
            const SizedBox(height: AppSpace.xs),
            Text(context.tr('Top set weight (kg) per session', 'وزن أعلى مجموعة (كجم) في كل تمرين'), style: t.bodySmall),
          ],
        ]),
      ),
    );
  }
}

class SwimProgressCard extends StatelessWidget {
  final List<WorkoutSession> sessions;
  final List<WorkoutSet> sets;
  final Color color;
  const SwimProgressCard({super.key, required this.sessions, required this.sets, required this.color});

  @override
  Widget build(BuildContext context) {
    final pts = swimPoints(sessions, sets).where((p) => p.value > 0).toList();
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Swim distance', 'مسافة السباحة'), style: t.titleMedium),
          const SizedBox(height: AppSpace.s),
          if (pts.length < 2)
            Text(pts.isEmpty ? context.tr('Log a swim with distances and the trend appears here.', 'سجّل سباحة بالمسافات والاتجاه هيظهر هنا.') : context.tr('First swim: ${_f(pts.first.value)} m. One more session draws the line.', 'أول سباحة: ${_f(pts.first.value)} م. تمرين كمان ويترسم الخط.'))
          else ...[
            _Line(points: pts, color: color, unit: 'm'),
            const SizedBox(height: AppSpace.xs),
            Text(context.tr('Meters per session', 'الأمتار في كل تمرين'), style: t.bodySmall),
          ],
        ]),
      ),
    );
  }
}
