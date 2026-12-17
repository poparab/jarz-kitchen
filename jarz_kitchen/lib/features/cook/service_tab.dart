// Service card of an assembly dish in Cook mode: Pull -> Fire -> Finish (+ her note).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/clock.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../planner/rules/household_rules.dart' show weeknightTargetActiveMin;
import '../shop/shop_format.dart';
import '../today/service_on_today.dart' show decodeTicks, pullTicksKey, setPullTick;
import '../track/track_repository.dart' show settingProvider;
import 'cook_dedupe.dart';
import 'cook_repository.dart';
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
  String get _ticksKey => pullTicksKey(ref.read(todayProvider), widget.cd.dish.id);

  Future<void> _setPulled(int i, bool on) => setPullTick(ref.read(dbProvider), _ticksKey, i, on);

  String _t(BuildContext c, String en, String? ar) => c.isArabic && (ar ?? '').isNotEmpty ? ar! : en;

  Widget _head(BuildContext c, String text, IconData icon) => ServiceHeading(text: text, icon: icon);

  @override
  Widget build(BuildContext context) {
    final card = widget.cd.card;
    final ar = context.isArabic;
    ref.watch(todayProvider); // a new day starts a new tick set
    final pulled = decodeTicks(ref.watch(settingProvider(_ticksKey)).value);
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        if (card.activeMin != null)
          Chip(
            avatar: Icon(Icons.timer_outlined, size: 18, color: card.activeMin! <= weeknightTargetActiveMin ? AppColors.herb : null),
            label: Text(card.activeMin! <= weeknightTargetActiveMin
                ? context.tr('≤10 min · ${card.activeMin} min active', '≤10 د · ${card.activeMin} د شغل فعلي')
                : context.tr('${card.activeMin} min active', '${card.activeMin} د شغل فعلي')),
            side: card.activeMin! <= weeknightTargetActiveMin ? const BorderSide(color: AppColors.herb) : null,
          ),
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
        for (final b in finishBullets(widget.cd, arabic: ar, namesAr: widget.namesAr)) ServiceBullet(b),
      ],
      if ((card.herNote ?? '').isNotEmpty) HerPlateNote(lines: [_t(context, card.herNote!, card.herNoteAr)]),
      const SizedBox(height: AppSpace.xl),
    ]);
  }

  Widget _pullTile(BuildContext context, int i, PullItem item, Set<int> pulled) {
    if (widget.cd.needOf(i) == PullNeed.inBag) return const SizedBox.shrink(); // the marinade is on the protein already (R3-U9)
    final batch = item.componentId == null ? null : widget.cd.batches[item.componentId];
    final line = pullStockLine(context, item, batch, need: widget.cd.needOf(i), needQty: item.componentId == null ? null : widget.cd.needQty[item.componentId], totalLeft: item.componentId == null ? null : widget.cd.totalLeft[item.componentId], plannedOn: item.componentId == null ? null : widget.cd.scheduled[item.componentId]);
    return PullTile(
      text: _t(context, item.text, item.textAr),
      done: pulled.contains(i),
      onChanged: (v) => _setPulled(i, v),
      subtitle: line?.text,
      subtitleColor: line != null && line.missing ? AppColors.chili : null,
    );
  }

  Widget _fireTile(BuildContext context, FireStep f) {
    final label = timerLabelText(context, label: f.timerLabel, labelAr: f.timerLabelAr, text: f.text, textAr: f.textAr);
    return FireStepTile(step: f, timerLabel: f.minutes == null ? null : label);
  }
}

/// The bullets of Cook's Finish list, in order: the dish's own finish lines, then, per component, its
/// ingredient lines and finish steps that the dish's lines do not already cover. The dish's finish list
/// copies its components' finish steps with the real amounts (and the component's id): a component whose
/// id is already shown there adds no generic step of its own (R3-A2).
List<String> finishBullets(CookDish cd, {required bool arabic, Map<String, String> namesAr = const {}}) {
  final card = cd.card;
  final shown = <String>[]; // ingredient names already listed
  final covered = {for (final f in card.finish) if (f.componentId != null) f.componentId!};
  String t(String en, String? ar) => arabic && (ar ?? '').isNotEmpty ? ar! : en;
  final out = <String>[for (final f in card.finish) f.of(arabic)];
  for (final cf in cd.finishes) {
    for (final l in cf.lines) {
      if (ingredientMentioned([...card.finish.map((f) => f.text), ...shown], l.name)) continue;
      shown.add(l.name);
      out.add('${t(cf.name, cf.nameAr)}: ${l.nameIn(arabic, namesAr)} ${formatQty(l.qty, l.unit, arabic: arabic)}'.trim());
    }
    if (covered.contains(cf.componentId)) continue;
    for (final s in cf.steps) {
      if (!stepMentioned([...card.finish.map((f) => f.text), ...shown], s.text)) out.add(s.of(arabic));
    }
  }
  return out;
}
