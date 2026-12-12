// Service card of an assembly dish in Cook mode: Pull -> Fire -> Finish (+ her note).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart' show setSetting;
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../shop/shop_format.dart';
import '../today/service_on_today.dart' show decodeTicks, pullTicksKey;
import '../track/track_repository.dart' show settingProvider;
import 'cook_dedupe.dart';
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
  /// Pull ticks live in Settings under the same key Today's "From the fridge" list uses, so a tick
  /// on one screen shows on the other.
  String get _ticksKey => pullTicksKey(today(), widget.cd.dish.id);

  Future<void> _setPulled(Set<int> now, int i, bool on) {
    final next = {...now};
    on ? next.add(i) : next.remove(i);
    return setSetting(ref.read(dbProvider), _ticksKey, jsonEncode(next.toList()..sort()));
  }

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
    final pulled = decodeTicks(ref.watch(settingProvider(_ticksKey)).value);
    final shown = <String>[]; // ingredient names already listed under Finish
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        if (card.activeMin != null) Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text(context.tr('${card.activeMin} min active', '${card.activeMin} د شغل فعلي'))),
        if ((card.mode ?? '').isNotEmpty) Chip(label: Text(serviceModeLabel(context, card.mode!))),
        if ((card.appliance ?? '').isNotEmpty && card.appliance != 'none') Chip(avatar: const Icon(Icons.microwave_outlined, size: 18), label: Text(serviceApplianceLabel(context, card.appliance!))),
        if (card.waitMin != null) Chip(avatar: const Icon(Icons.hourglass_bottom, size: 18), label: Text(context.tr('${card.waitMin} min hands-off', '${card.waitMin} د من غير تدخل'))),
      ]),
      if ((widget.cd.atThaw ?? '').isNotEmpty) ...[
        _head(context, context.tr('At thaw', 'وقت الفك'), Icons.ac_unit),
        ServiceBullet(_t(context, widget.cd.atThaw!, widget.cd.atThawAr)),
      ],
      if (card.pull.isNotEmpty) ...[
        _head(context, context.tr('Pull', 'اسحب'), Icons.kitchen_outlined),
        for (var i = 0; i < card.pull.length; i++) _pullTile(context, i, card.pull[i], pulled),
      ],
      if (card.fire.isNotEmpty) ...[
        _head(context, context.tr('Fire', 'شغّل'), Icons.local_fire_department),
        for (final f in widget.cd.fire) _fireTile(context, f),
      ],
      if (card.finish.isNotEmpty || widget.cd.finishes.isNotEmpty) ...[
        _head(context, context.tr('Finish', 'اللمسة الأخيرة'), Icons.auto_awesome),
        for (final f in card.finish) ServiceBullet(f.of(ar)),
        // The dish's finish list already copies its components' finish steps (seed generator), so only
        // show a component's step or ingredient when the dish's own finish lines don't cover it.
        for (final cf in widget.cd.finishes) ...[
          for (final l in cf.lines)
            if (_firstTime(shown, l.name, card.finish))
              ServiceBullet('${_t(context, cf.name, cf.nameAr)}: ${l.name} ${formatQty(l.qty, l.unit, arabic: ar)}'.trim()),
          for (final s in cf.steps)
            if (!stepMentioned([...card.finish.map((f) => f.text), ...shown], s.text)) ServiceBullet(s.of(ar)),
        ],
      ],
      if ((card.herNote ?? '').isNotEmpty) HerPlateNote(lines: [_t(context, card.herNote!, card.herNoteAr)]),
      const SizedBox(height: AppSpace.xl),
    ]);
  }

  Widget _pullTile(BuildContext context, int i, PullItem item, Set<int> pulled) {
    final batch = item.componentId == null ? null : widget.cd.batches[item.componentId];
    final line = pullStockLine(context, item, batch);
    return PullTile(
      text: _t(context, item.text, item.textAr),
      done: pulled.contains(i),
      onChanged: (v) => _setPulled(pulled, i, v),
      subtitle: line?.text,
      subtitleColor: line != null && line.missing ? AppColors.chili : null,
    );
  }

  /// True the first time an ingredient [name] would be listed: not covered by the dish's own finish
  /// lines and not already listed by an earlier component. Records it in [shown].
  static bool _firstTime(List<String> shown, String name, List<BiText> finish) {
    if (ingredientMentioned([...finish.map((f) => f.text), ...shown], name)) return false;
    shown.add(name);
    return true;
  }

  Widget _fireTile(BuildContext context, FireStep f) {
    final label = f.timerLabel ?? _t(context, f.text, f.textAr);
    return FireStepTile(step: f, onTimer: f.minutes == null ? null : () => _timer(context, label, f.minutes!));
  }
}
