// Shared pieces of a dish's service card (Pull -> Fire -> Finish + her plate), used by Cook mode
// and by the Today screen so there is exactly one rendering.
import 'package:flutter/material.dart';

import 'package:intl/intl.dart';

import '../../core/db/database.dart' show PrepBatch;
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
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
      _ => c.tr('No appliance', 'من غير جهاز'),
    };

IconData serviceApplianceIcon(String? a) => switch (a) {
      'microwave' => Icons.microwave_outlined,
      'air_fryer' => Icons.air,
      'toaster' => Icons.bakery_dining_outlined,
      'electric_grill' => Icons.outdoor_grill_outlined,
      'stove' => Icons.local_fire_department_outlined,
      _ => Icons.back_hand_outlined,
    };

/// Second line of a pull item: the prepped batch it comes from (made, use-by, left), or a warning
/// that none is in stock. Null for lines that are not a component. Shared by Today and Cook mode.
({String text, bool missing})? pullStockLine(BuildContext c, PullItem item, PrepBatch? batch) {
  if (item.componentId == null) return null;
  if (batch == null) {
    return (text: c.tr('No prepped batch in stock (tick it in Prep when it is made)', 'مفيش دفعة جاهزة في المخزون (علّمها في التحضير لما تخلص)'), missing: true);
  }
  final df = DateFormat('EEE d MMM', Localizations.localeOf(c).toLanguageTag());
  return (
    text: c.tr(
        'Made ${df.format(batch.madeOn)}, use by ${df.format(batch.useBy)} (${batch.qtyLeft.round()} ${batch.unit} left)',
        'اتعملت ${df.format(batch.madeOn)}، تُستخدم قبل ${df.format(batch.useBy)} (فاضل ${batch.qtyLeft.round()} ${batch.unit})'),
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

/// One fire step: minute offset, text, temperature. A timer button shows only when [onTimer] is set
/// (Cook mode); [compact] drops the card for the read-only list on Today.
class FireStepTile extends StatelessWidget {
  final FireStep step;
  final VoidCallback? onTimer;
  final bool compact;
  const FireStepTile({super.key, required this.step, this.onTimer, this.compact = false});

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
          if (f.minutes != null && onTimer != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s),
              child: SizedBox(
                height: 56,
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: onTimer,
                  icon: const Icon(Icons.timer_outlined),
                  label: Text(context.tr('Start timer: ${f.minutes} min', 'ابدأ المؤقت: ${f.minutes} دقيقة'), style: const TextStyle(fontSize: 18)),
                ),
              ),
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
                  child: Text(i == 0 ? '${context.tr('Her plate', 'طبق ريم')}: ${lines[i]}' : lines[i], style: TextStyle(fontSize: fontSize)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
