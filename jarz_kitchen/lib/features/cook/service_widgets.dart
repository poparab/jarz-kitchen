// Shared pieces of a dish's service card (Pull -> Fire -> Finish + her plate), used by Cook mode
// and by the Today screen so there is exactly one rendering.
import '../../core/service_card_of.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


import '../../core/clock.dart';
import '../../core/db/database.dart' show Dish, PrepBatch;
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart' show dateOnly;
import '../prep/at_thaw.dart' show atThawComponentIds, marinadeIsInBag;
import '../track/track_widgets.dart' show personLabelOf;
import '../prep/prep_list.dart' show MiseComponent;
import 'cook_timer.dart';
import 'cook_timers_provider.dart';
import '../../core/theme/app_theme.dart';

/// Picks the Arabic text when the app is in Arabic and it exists.
String serviceText(BuildContext c, String en, String? ar) => c.isArabic && (ar ?? '').isNotEmpty ? ar! : en;

String serviceModeLabel(BuildContext c, String m) => switch (m) {
      'grab' => c.tr('Grab and go', 'خد وامشي'),
      'set_and_forget' => c.tr('Set and forget', 'شغّل وسيبه'),
      _ => c.tr('Cook fresh', 'طازة'),
    };

String serviceApplianceLabel(BuildContext c, String a) => switch (a) {
      'microwave' => c.tr('Microwave', 'ميكروويف'),
      'air_fryer' => c.tr('Air fryer', 'القلاية الهوائية'),
      'toaster' => c.tr('Toaster', 'محمصة'),
      'electric_grill' => c.tr('Electric grill', 'شواية كهربائية'),
      'stove' => c.tr('Stove', 'البوتجاز'),
      'oven' => c.tr('Oven', 'الفرن'),
      _ => c.tr('No appliance', 'من غير جهاز'),
    };

IconData serviceApplianceIcon(String? a) => switch (a) {
      'microwave' => Icons.microwave_outlined,
      'air_fryer' => Icons.air,
      'toaster' => Icons.bakery_dining_outlined,
      'electric_grill' => Icons.outdoor_grill_outlined,
      'stove' => Icons.local_fire_department_outlined,
      'oven' => Icons.countertops_outlined,
      _ => Icons.back_hand_outlined,
    };

/// Why a pull item may have no prepped batch (W3-01): only [fromPrep] is a real shortage.
enum PullNeed { fromPrep, atThaw, makeFresh, madeTonight, plannedLater, notPlanned, inBag }

/// Decides what a pull line expects from stock.
/// - [PullNeed.notPlanned]: the dish is not on the plan for [cookDay] (opened from the Library), so
///   there is no stock plan to check against.
/// - [PullNeed.inBag]: the marinade is already on the protein in its bag (frozen or fridged with it): no jar to pull.
/// - [PullNeed.atThaw]: the item is a marinade mixed on the cook day (at-thaw rule).
/// - [PullNeed.makeFresh]: one of the dish's own steps makes the component on the cook day.
/// - [PullNeed.plannedLater]: not made yet, but a prep session that is not done yet makes it before this dinner ([scheduledOn]).
/// - otherwise [PullNeed.fromPrep]: it should be a prepped batch in the fridge.
PullNeed pullNeedFor({
  required PullItem item,
  required Dish dish,
  required Map<String, MiseComponent> components,
  required DateTime cookDay,
  required bool plannedOnCookDay,
  DateTime? scheduledOn,
}) {
  final id = item.componentId;
  if (id == null) return PullNeed.fromPrep;
  if (!plannedOnCookDay) return PullNeed.notPlanned;
  final comp = components[id];
  if (comp != null && marinadeIsInBag(dish: dish, c: comp, cookDay: cookDay)) return PullNeed.inBag;
  // One at-thaw rule for Prep, Today and Cook (prep/at_thaw.dart).
  if (atThawComponentIds(dish: dish, components: components, cookDay: dateOnly(cookDay)).contains(id)) return PullNeed.atThaw;
  final card = serviceCardOf(dish);
  final makes = card.fire.any((f) => f.makesComponentId == id) ||
      decodeList(dish.stepsJson, CookStep.fromJson).any((s) => s.makesComponentId == id);
  if (makes) return PullNeed.makeFresh;
  // A Friday dinner's sauces are made in that evening's prep, before it is cooked: not missing, not yet made.
  if (dateOnly(cookDay).weekday == DateTime.friday) return PullNeed.madeTonight;
  // A session that is not done yet makes it before this dinner: planned, not missing.
  if (scheduledOn != null) return PullNeed.plannedLater;
  return PullNeed.fromPrep;
}

/// Timer name in the app language: the Arabic label, else (in Arabic) the first clause of the Arabic step
/// text, else the English label. Never an English name between Arabic text when Arabic text exists (R2-U14).
String timerLabelText(BuildContext c, {String? label, String? labelAr, required String text, String? textAr}) {
  if (!c.isArabic) return label ?? text;
  if ((labelAr ?? '').isNotEmpty) return labelAr!;
  if ((textAr ?? '').isNotEmpty) {
    final clause = textAr!.split(RegExp(r'[،,.؛;]')).first.trim();
    return clause.length > 28 ? '${clause.substring(0, 28).trim()}...' : clause;
  }
  return label ?? text;
}

/// Second line of a pull item: the prepped batch it comes from (made, use-by, left), or what is
/// expected when none is in stock. Null for lines that are not a component, and for dishes not planned
/// today. Only [PullNeed.fromPrep] can be `missing` (red). Shared by Today and Cook mode.
({String text, bool missing})? pullStockLine(BuildContext c, PullItem item, PrepBatch? batch, {PullNeed need = PullNeed.fromPrep, double? needQty, double? totalLeft, DateTime? plannedOn}) {
  if (item.componentId == null) return null;
  if (batch == null) {
    return switch (need) {
      PullNeed.fromPrep => (text: c.tr('No prepped batch in stock (tick it in Prep when it is made)', 'مفيش دفعة جاهزة في المخزون (علّمها في التحضير لما تخلص)'), missing: true),
      PullNeed.atThaw => (text: c.tr('Mixed when the protein thaws', 'بتتخلط وقت فك البروتين'), missing: false),
      PullNeed.makeFresh => (text: c.tr('Made fresh while cooking', 'بتتعمل طازة وانت بتطبخ'), missing: false),
      PullNeed.madeTonight => (text: c.tr('Made in tonight\'s prep (tick it in Prep when it is made)', 'بتتعمل في تحضير الليلة (علّمها في التحضير لما تخلص)'), missing: false),
      PullNeed.plannedLater => (
          text: plannedOn == null
              ? c.tr('Planned in a prep session before this dinner', 'متخطط في جلسة تحضير قبل العشا ده')
              : c.tr('Planned: made in Prep on ${fmtDate(c, 'EEE d MMM', plannedOn)} (not made yet)', 'متخطط: بيتعمل في التحضير ${fmtDate(c, 'EEE d MMM', plannedOn)} (لسه ما اتعملش)'),
          missing: false
        ),
      PullNeed.notPlanned || PullNeed.inBag => null,
    };
  }
  // Latin digits and Arabic unit words in both languages (fmtDate / fmtQty), never a mix of digit systems.
  final made = fmtDate(c, 'EEE d MMM', batch.madeOn);
  final by = fmtDate(c, 'EEE d MMM', batch.useBy);
  // R8-U6: every jar of the component counts, not only the one named
  final have = totalLeft != null && totalLeft > batch.qtyLeft ? totalLeft : batch.qtyLeft;
  final left = fmtQty(c, have.round(), batch.unit);
  if (needQty != null && needQty > 0 && have + 1e-6 < needQty) {
    final want = fmtQty(c, needQty.round(), batch.unit);
    return (
      text: c.tr('Made $made, use by $by: only $left left, need $want', 'اتعملت $made، تُستخدم قبل $by: فاضل $left بس والمطلوب $want'),
      missing: true,
    );
  }
  return (
    text: c.tr('Made $made, use by $by ($left left)', 'اتعملت $made، تُستخدم قبل $by (فاضل $left)'),
    missing: false,
  );
}

/// A section heading with an icon (Cook mode style).
class ServiceHeading extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool compact;
  const ServiceHeading({super.key, required this.text, required this.icon, this.compact = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: compact ? AppSpace.s : AppSpace.m, bottom: AppSpace.xs),
        child: Row(children: [
          Icon(icon, color: AppColors.ember, size: compact ? 20 : 24),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text(text, style: compact ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.titleLarge)),
        ]),
      );
}

/// One bullet line (finish lines, extras).
class ServiceBullet extends StatelessWidget {
  final String text;
  final double fontSize;
  const ServiceBullet(this.text, {super.key, this.fontSize = 19});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 8)),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text(text, style: TextStyle(fontSize: fontSize, height: 1.3))),
        ]),
      );
}

/// Finish lines as bullets.
class FinishList extends StatelessWidget {
  final List<String> lines;
  final double fontSize;
  const FinishList({super.key, required this.lines, this.fontSize = 19});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final l in lines) ServiceBullet(l, fontSize: fontSize),
      ]);
}

/// One checkable "pull from the fridge" line. [subtitle] is optional extra info (batch details).
class PullTile extends StatelessWidget {
  final String text;
  final bool done;
  final ValueChanged<bool> onChanged;
  final String? subtitle;
  final Color? subtitleColor;
  final double fontSize;
  const PullTile({
    super.key,
    required this.text,
    required this.done,
    required this.onChanged,
    this.subtitle,
    this.subtitleColor,
    this.fontSize = 19,
  });

  @override
  Widget build(BuildContext context) => CheckboxListTile(
        value: done,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (v) => onChanged(v == true),
        title: Text(text, style: TextStyle(fontSize: fontSize, decoration: done ? TextDecoration.lineThrough : null)),
        subtitle: subtitle == null ? null : Text(subtitle!, style: TextStyle(color: subtitleColor)),
      );
}

/// One fire step: minute offset, text, temperature. A timer button shows only when [timerLabel] is set
/// (Cook mode; it names the timer); [compact] drops the card for the read-only list on Today.
class FireStepTile extends StatelessWidget {
  final FireStep step;
  final String? timerLabel;
  final bool compact;
  const FireStepTile({super.key, required this.step, this.timerLabel, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final f = step;
    final ar = context.isArabic;
    final text = serviceText(context, f.text, f.textAr);
    if (compact) {
      final meta = [
        if (f.minutes != null) context.tr('${f.minutes} min', '${f.minutes} د'),
        if (f.tempC != null) ar ? '${f.tempC} °م' : '${f.tempC} °C',
      ].join(' · ');
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 56,
            child: Text(context.tr('At ${f.atMin}', 'عند ${f.atMin}'), style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.ember)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: const TextStyle(fontSize: 16, height: 1.3)),
              if (meta.isNotEmpty) Text(meta, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ]),
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('At ${f.atMin} min', 'عند دقيقة ${f.atMin}'), style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.ember)),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(fontSize: 20, height: 1.3)),
          if (f.tempC != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Chip(avatar: const Icon(Icons.thermostat, size: 18), label: Text(ar ? '${f.tempC} °م' : '${f.tempC} °C')),
            ),
          if (f.minutes != null && timerLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s),
              child: StartTimerButton(label: timerLabel!, minutes: f.minutes!),
            ),
        ]),
      ),
    );
  }
}

/// "Her plate" note card. [lines] are already localized; empty -> nothing.
class HerPlateNote extends StatelessWidget {
  final List<String> lines;
  final double fontSize;
  final EdgeInsetsGeometry margin;
  const HerPlateNote({super.key, required this.lines, this.fontSize = 18, this.margin = const EdgeInsets.only(top: AppSpace.m)});

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    return Card(
      color: AppColors.her.withValues(alpha: 0.12),
      margin: margin,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.person, color: AppColors.her),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < lines.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
                  child: Text(i == 0 ? '${context.tr('${personLabelOf(context, 'her')}\'s plate', 'طبق ${personLabelOf(context, 'her')}')}: ${lines[i]}' : lines[i], style: TextStyle(fontSize: fontSize)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}


/// "Start timer: 8 min" that turns into the running countdown with a Stop button (W3-21). The timer
/// itself lives in [cookTimersProvider], so leaving the screen and coming back shows it still running;
/// a second tap while it runs starts nothing.
class StartTimerButton extends ConsumerStatefulWidget {
  final String label;
  final int minutes;
  final String? caption;
  final double height;
  final double fontSize;
  const StartTimerButton({super.key, required this.label, required this.minutes, this.caption, this.height = 56, this.fontSize = 18});

  @override
  ConsumerState<StartTimerButton> createState() => _StartTimerButtonState();
}

class _StartTimerButtonState extends ConsumerState<StartTimerButton> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _mine(ref.read(cookTimersProvider)) != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  CookTimer? _mine(List<CookTimer> all) {
    for (final t in all) {
      if (t.label == widget.label) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final timer = _mine(ref.watch(cookTimersProvider));
    final n = ref.read(cookTimersProvider.notifier);
    final now = ref.read(clockProvider.notifier).now();
    final cap = widget.caption == null ? '' : ' (${widget.caption})';
    if (timer != null) {
      final done = timer.isDone(now);
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: FilledButton.tonalIcon(
          style: done ? FilledButton.styleFrom(backgroundColor: AppColors.chili.withValues(alpha: 0.25)) : null,
          onPressed: () => n.cancel(timer.id),
          icon: Icon(done ? Icons.notifications_active_outlined : Icons.stop_circle_outlined, size: 28),
          label: Text(
              done
                  ? context.tr('Done! Tap to clear', 'خلص! اضغط للمسح')
                  : context.tr('Running ${formatCountdown(timer.remainingSec(now))}: tap to stop', 'شغال ${formatCountdown(timer.remainingSec(now))}: اضغط للإيقاف'),
              style: TextStyle(fontSize: widget.fontSize)),
        ),
      );
    }
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: FilledButton.tonalIcon(
        onPressed: () {
          final ok = n.start(widget.label, widget.minutes * 60);
          if (!ok) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(context.tr('Too many timers running', 'مؤقتات كتير شغالة'))));
          }
        },
        icon: const Icon(Icons.timer_outlined, size: 28),
        label: Text(context.tr('Start timer: ${widget.minutes} min$cap', 'ابدأ المؤقت: ${widget.minutes} دقيقة$cap'), style: TextStyle(fontSize: widget.fontSize)),
      ),
    );
  }
}
