// Service card of an assembly dish in Cook mode: Pull -> Fire -> Finish (+ her note).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../shop/shop_format.dart';
import 'cook_repository.dart';
import 'cook_timers_provider.dart';

class ServiceTab extends ConsumerStatefulWidget {
  final CookDish cd;
  final Map<String, String> namesAr;
  const ServiceTab({super.key, required this.cd, this.namesAr = const {}});

  @override
  ConsumerState<ServiceTab> createState() => _ServiceTabState();
}

class _ServiceTabState extends ConsumerState<ServiceTab> {
  final _pulled = <int>{};

  String _t(BuildContext c, String en, String? ar) => c.isArabic && (ar ?? '').isNotEmpty ? ar! : en;

  void _timer(BuildContext context, String label, int minutes) {
    final ok = ref.read(cookTimersProvider.notifier).start(label, minutes * 60);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(ok ? context.tr('Timer started: $label', 'بدأ المؤقت: $label') : context.tr('Too many timers running', 'مؤقتات كتير شغالة'))));
  }

  Widget _head(BuildContext c, String text, IconData icon) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.m, bottom: AppSpace.xs),
        child: Row(children: [
          Icon(icon, color: AppColors.ember),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text(text, style: Theme.of(c).textTheme.titleLarge)),
        ]),
      );

  String _modeLabel(BuildContext c, String m) => switch (m) {
        'grab' => c.tr('Grab and go', 'خد وامشي'),
        'set_and_forget' => c.tr('Set and forget', 'شغّل وسيبه'),
        _ => c.tr('Cook fresh', 'طازة'),
      };

  String _applianceLabel(BuildContext c, String a) => switch (a) {
        'microwave' => c.tr('Microwave', 'ميكروويف'),
        'air_fryer' => c.tr('Air fryer', 'القلاية الهوائية'),
        'toaster' => c.tr('Toaster', 'محمصة'),
        'electric_grill' => c.tr('Electric grill', 'شواية كهربائية'),
        'stove' => c.tr('Stove', 'البوتجاز'),
        _ => c.tr('No appliance', 'من غير جهاز'),
      };

  @override
  Widget build(BuildContext context) {
    final card = widget.cd.card;
    final ar = context.isArabic;
    final df = DateFormat('EEE d MMM', Localizations.localeOf(context).toLanguageTag());
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        if (card.activeMin != null) Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text(context.tr('${card.activeMin} min active', '${card.activeMin} د شغل فعلي'))),
        if ((card.mode ?? '').isNotEmpty) Chip(label: Text(_modeLabel(context, card.mode!))),
        if ((card.appliance ?? '').isNotEmpty && card.appliance != 'none') Chip(avatar: const Icon(Icons.microwave_outlined, size: 18), label: Text(_applianceLabel(context, card.appliance!))),
        if (card.waitMin != null) Chip(avatar: const Icon(Icons.hourglass_bottom, size: 18), label: Text(context.tr('${card.waitMin} min hands-off', '${card.waitMin} د من غير تدخل'))),
      ]),
      if (card.pull.isNotEmpty) ...[
        _head(context, context.tr('Pull', 'اسحب'), Icons.kitchen_outlined),
        for (var i = 0; i < card.pull.length; i++) _pullTile(context, i, card.pull[i], df, ar),
      ],
      if (card.fire.isNotEmpty) ...[
        _head(context, context.tr('Fire', 'شغّل'), Icons.local_fire_department),
        for (final f in card.fire) _fireTile(context, f),
      ],
      if (card.finish.isNotEmpty || widget.cd.finishes.isNotEmpty) ...[
        _head(context, context.tr('Finish', 'اللمسة الأخيرة'), Icons.auto_awesome),
        for (final f in card.finish) _bullet(context, f.of(ar)),
        for (final cf in widget.cd.finishes) ...[
          for (final l in cf.lines)
            _bullet(context, '${_t(context, cf.name, cf.nameAr)}: ${l.name} ${formatQty(l.qty, l.unit, arabic: ar)}'.trim()),
          for (final s in cf.steps) _bullet(context, s.of(ar)),
        ],
      ],
      if ((card.herNote ?? '').isNotEmpty)
        Card(
          color: AppColors.her.withValues(alpha: 0.12),
          margin: const EdgeInsets.only(top: AppSpace.m),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.m),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.person, color: AppColors.her),
              const SizedBox(width: AppSpace.s),
              Expanded(child: Text('${context.tr('Her plate', 'طبق ريم')}: ${_t(context, card.herNote!, card.herNoteAr)}', style: const TextStyle(fontSize: 18))),
            ]),
          ),
        ),
      const SizedBox(height: AppSpace.xl),
    ]);
  }

  Widget _bullet(BuildContext c, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 8)),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 19, height: 1.3))),
        ]),
      );

  Widget _pullTile(BuildContext context, int i, PullItem item, DateFormat df, bool ar) {
    final batch = item.componentId == null ? null : widget.cd.batches[item.componentId];
    final done = _pulled.contains(i);
    String? sub;
    if (item.componentId != null) {
      sub = batch == null
          ? context.tr('No prepped batch in stock', 'مفيش دفعة جاهزة في المخزون')
          : context.tr(
              'From the batch made ${df.format(batch.madeOn)}, use by ${df.format(batch.useBy)} (${batch.qtyLeft.round()} ${batch.unit} left)',
              'من دفعة ${df.format(batch.madeOn)}، تُستخدم قبل ${df.format(batch.useBy)} (فاضل ${batch.qtyLeft.round()} ${batch.unit})');
    }
    return CheckboxListTile(
      value: done,
      controlAffinity: ListTileControlAffinity.leading,
      onChanged: (v) => setState(() => v == true ? _pulled.add(i) : _pulled.remove(i)),
      title: Text(_t(context, item.text, item.textAr), style: TextStyle(fontSize: 19, decoration: done ? TextDecoration.lineThrough : null)),
      subtitle: sub == null ? null : Text(sub, style: TextStyle(color: batch == null && item.componentId != null ? AppColors.chili : null)),
    );
  }

  Widget _fireTile(BuildContext context, FireStep f) {
    final label = f.timerLabel ?? _t(context, f.text, f.textAr);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('At ${f.atMin} min', 'عند دقيقة ${f.atMin}'), style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.ember)),
          const SizedBox(height: 2),
          Text(_t(context, f.text, f.textAr), style: const TextStyle(fontSize: 20, height: 1.3)),
          if (f.tempC != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Chip(avatar: const Icon(Icons.thermostat, size: 18), label: Text(context.isArabic ? '${f.tempC} °م' : '${f.tempC} °C')),
            ),
          if (f.minutes != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s),
              child: SizedBox(
                height: 56,
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => _timer(context, label, f.minutes!),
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
