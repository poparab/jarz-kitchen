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
import 'service_widgets.dart';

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

  Widget _head(BuildContext c, String text, IconData icon) => ServiceHeading(text: text, icon: icon);

  @override
  Widget build(BuildContext context) {
    final card = widget.cd.card;
    final ar = context.isArabic;
    final df = DateFormat('EEE d MMM', Localizations.localeOf(context).toLanguageTag());
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        if (card.activeMin != null) Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text(context.tr('${card.activeMin} min active', '${card.activeMin} د شغل فعلي'))),
        if ((card.mode ?? '').isNotEmpty) Chip(label: Text(serviceModeLabel(context, card.mode!))),
        if ((card.appliance ?? '').isNotEmpty && card.appliance != 'none') Chip(avatar: const Icon(Icons.microwave_outlined, size: 18), label: Text(serviceApplianceLabel(context, card.appliance!))),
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
        for (final f in card.finish) ServiceBullet(f.of(ar)),
        for (final cf in widget.cd.finishes) ...[
          for (final l in cf.lines)
            ServiceBullet('${_t(context, cf.name, cf.nameAr)}: ${l.name} ${formatQty(l.qty, l.unit, arabic: ar)}'.trim()),
          for (final s in cf.steps) ServiceBullet(s.of(ar)),
        ],
      ],
      if ((card.herNote ?? '').isNotEmpty) HerPlateNote(lines: [_t(context, card.herNote!, card.herNoteAr)]),
      const SizedBox(height: AppSpace.xl),
    ]);
  }

  Widget _pullTile(BuildContext context, int i, PullItem item, DateFormat df, bool ar) {
    final batch = item.componentId == null ? null : widget.cd.batches[item.componentId];
    String? sub;
    if (item.componentId != null) {
      sub = batch == null
          ? context.tr('No prepped batch in stock', 'مفيش دفعة جاهزة في المخزون')
          : context.tr(
              'From the batch made ${df.format(batch.madeOn)}, use by ${df.format(batch.useBy)} (${batch.qtyLeft.round()} ${batch.unit} left)',
              'من دفعة ${df.format(batch.madeOn)}، تُستخدم قبل ${df.format(batch.useBy)} (فاضل ${batch.qtyLeft.round()} ${batch.unit})');
    }
    return PullTile(
      text: _t(context, item.text, item.textAr),
      done: _pulled.contains(i),
      onChanged: (v) => setState(() => v ? _pulled.add(i) : _pulled.remove(i)),
      subtitle: sub,
      subtitleColor: batch == null && item.componentId != null ? AppColors.chili : null,
    );
  }

  Widget _fireTile(BuildContext context, FireStep f) {
    final label = f.timerLabel ?? _t(context, f.text, f.textAr);
    return FireStepTile(step: f, onTimer: f.minutes == null ? null : () => _timer(context, label, f.minutes!));
  }
}
