// Small shared widgets for Track + Today: cards, two-column layout, number keypad sheet.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyUpEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/person_names.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import 'track_repository.dart';

// fmtDate moved to core/l10n/fmt.dart (interface I4); re-exported so existing imports keep working.
export '../../core/l10n/fmt.dart' show fmtDate;

Color personColor(String person) => person == her ? AppColors.her : AppColors.him;
/// Localized "Him" / "Her".
String personLabelOf(BuildContext context, String person) => personLabelById(context, person);

/// Dish name in the app language (falls back to the stored English name).
String dishTitle(BuildContext context, Dish d) => context.isArabic && (d.nameAr ?? '').trim().isNotEmpty ? d.nameAr! : d.name;

/// Rounded card with an icon + title row; the whole card is tappable when [onTap] is set.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.icon, required this.child, this.onTap, this.trailing, this.accent, this.tint, this.semanticLabel});
  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? accent;

  /// Card background override (a warning state, R7-B2).
  final Color? tint;

  /// Accessible name of the card group (R7-U4), e.g. the dish on a dinner card.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final card = Card(
      margin: EdgeInsets.zero,
      color: tint == null ? cs.surfaceContainerLow : Color.alphaBlend(tint!, cs.surfaceContainerLow),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(icon, color: accent ?? cs.primary, size: 22),
                const SizedBox(width: AppSpace.s),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                if (trailing != null) trailing!,
              ]),
              const SizedBox(height: AppSpace.s + 4),
              child,
            ],
          ),
        ),
      ),
    );
    return semanticLabel == null ? card : Semantics(container: true, label: semanticLabel, child: card);
  }
}

/// Stacks [children] on a phone and splits them into two columns on a tablet (>= 840 dp).
class TwoColumn extends StatelessWidget {
  const TwoColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = AppSpace.m;
      if (c.maxWidth < 840) {
        return Column(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: gap), children[i]],
        ]);
      }
      final left = <Widget>[], right = <Widget>[];
      for (var i = 0; i < children.length; i++) {
        (i.isEven ? left : right).add(children[i]);
      }
      Widget col(List<Widget> l) => Column(children: [
            for (var i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(height: gap), l[i]],
          ]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: col(left)),
        const SizedBox(width: gap),
        Expanded(child: col(right)),
      ]);
    });
  }
}

/// "Whose phone is this?" — asked once; writes Settings `device.person`.
class DevicePersonCard extends ConsumerWidget {
  const DevicePersonCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(dbProvider);
    return SectionCard(
      title: context.tr('Whose phone is this?', 'هذا تليفون مين؟'),
      icon: Icons.phone_android,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('Health data, reminders and ratings are saved for the person who owns this phone.', 'بيانات الصحة والتذكيرات والتقييمات بتتسجل باسم صاحب التليفون.')),
        const SizedBox(height: AppSpace.m),
        Row(children: [
          for (final p in const [him, her]) ...[
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: personColor(p), foregroundColor: AppColors.onColor(personColor(p)), minimumSize: const Size.fromHeight(56)),
                onPressed: () => setDevicePerson(db, p),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(personLabelOf(context, p), maxLines: 1, softWrap: false)),
              ),
            ),
            if (p == him) const SizedBox(width: AppSpace.s),
          ],
        ]),
      ]),
    );
  }
}

class KeypadField {
  const KeypadField({required this.label, required this.unit, this.initial, this.decimal = true, this.min = 0, this.max = 1000, this.optional = false, this.step});
  final String label;
  final String unit;
  final double? initial;
  final bool decimal;
  final double min;
  final double max;
  final bool optional;

  /// Only multiples of [step] are valid (0.25 L of water); a field with a step takes two decimals (R6-P3).
  final double? step;
  int get places => step == null ? 1 : 2;
}

/// True when [v] is a multiple of [step] (or there is no step).
bool onStep(double v, double? step) => step == null || ((v / step) - (v / step).round()).abs() < 1e-6;

String fmtNum(double v, {bool decimal = true, int places = 1}) {
  if (!decimal) return v.round().toString();
  if (places > 1) {
    final t = v.toStringAsFixed(places);
    return t.contains('.') ? t.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : t;
  }
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// Big numeric keypad in a bottom sheet for one or more fields. Returns the values
/// (null for an optional field left empty), or null when dismissed.
Future<List<double?>?> showKeypadSheet(
  BuildContext context, {
  required String title,
  required List<KeypadField> fields,
  Color? color,
  String? saveLabel,
}) {
  return showModalBottomSheet<List<double?>>(
    context: context,
    // R3-U9: on the app's own (root) navigator, so the sheet is above the whole shell, bottom bar included, from
    // its first frame; on the tab's navigator it slid up under the bar for about a second before it settled.
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _KeypadSheet(title: title, fields: fields, color: color, saveLabel: saveLabel),
  );
}

class _KeypadSheet extends StatefulWidget {
  const _KeypadSheet({required this.title, required this.fields, this.color, required this.saveLabel});
  final String title;
  final List<KeypadField> fields;
  final Color? color;
  final String? saveLabel;

  @override
  State<_KeypadSheet> createState() => _KeypadSheetState();
}

const _digitKeys = [
  LogicalKeyboardKey.digit0, LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5, LogicalKeyboardKey.digit6, LogicalKeyboardKey.digit7, LogicalKeyboardKey.digit8, LogicalKeyboardKey.digit9,
];
const _numpadKeys = [
  LogicalKeyboardKey.numpad0, LogicalKeyboardKey.numpad1, LogicalKeyboardKey.numpad2, LogicalKeyboardKey.numpad3, LogicalKeyboardKey.numpad4,
  LogicalKeyboardKey.numpad5, LogicalKeyboardKey.numpad6, LogicalKeyboardKey.numpad7, LogicalKeyboardKey.numpad8, LogicalKeyboardKey.numpad9,
];

/// The digit a hardware key stands for, from the key itself (top row or numpad); null for any other key.
String? _digitOf(LogicalKeyboardKey k) {
  final i = _digitKeys.indexOf(k);
  if (i >= 0) return '$i';
  final j = _numpadKeys.indexOf(k);
  return j >= 0 ? '$j' : null;
}

class _KeypadSheetState extends State<_KeypadSheet> {
  late final List<String> _text = [for (final f in widget.fields) f.initial == null ? '' : fmtNum(f.initial!, decimal: f.decimal, places: f.places)];
  int _focus = 0;
  bool _fresh = true; // first key replaces the prefilled value

  KeypadField get _f => widget.fields[_focus];

  late final FocusNode _focusNode = FocusNode(debugLabel: 'keypad');

  @override
  void initState() {
    super.initState();
    // autofocus alone is not enough on web when a button of the page still holds the focus
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  /// Hardware keyboard (web): digits, dot, backspace, Enter (W3-25).
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final ch = e.character;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _key('<');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (_valid) _submit();
      return KeyEventResult.handled;
    }
    // Some browsers and desktop shells report no character for a key down: read the key itself (R2-U13).
    final noChar = ch == null || ch.isEmpty;
    final digit = noChar ? _digitOf(key) : null;
    if (digit != null) {
      _key(digit);
      return KeyEventResult.handled;
    }
    if (noChar && (key == LogicalKeyboardKey.period || key == LogicalKeyboardKey.numpadDecimal || key == LogicalKeyboardKey.comma) && _f.decimal) {
      _key('.');
      return KeyEventResult.handled;
    }
    if (ch != null && ch.length == 1) {
      if (RegExp(r'[0-9]').hasMatch(ch)) {
        _key(ch);
        return KeyEventResult.handled;
      }
      if ((ch == '.' || ch == ',') && _f.decimal) {
        _key('.');
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _submit() => popOnce(context, [for (var i = 0; i < widget.fields.length; i++) _value(i)]);

  void _key(String k) {
    _focusNode.requestFocus(); // a tapped key must not take the hardware keyboard away (web)
    setState(() {
      var t = _fresh ? '' : _text[_focus];
      _fresh = false;
      if (k == '<') {
        t = t.isEmpty ? '' : t.substring(0, t.length - 1);
      } else if (k == '.') {
        if (_f.decimal && !t.contains('.')) t = t.isEmpty ? '0.' : '$t.';
      } else {
        final dot = t.indexOf('.');
        if (dot >= 0 && t.length - dot > _f.places) {
          // one decimal only (two for a field with a step)
        } else if (t.length < 6) {
          t = t == '0' ? k : '$t$k';
        }
      }
      _text[_focus] = t;
    });
  }

  double? _value(int i) => double.tryParse(_text[i]);

  bool get _valid {
    for (var i = 0; i < widget.fields.length; i++) {
      final f = widget.fields[i];
      final v = _value(i);
      if (v == null) {
        if (!f.optional) return false;
        continue;
      }
      if (v < f.min || v > f.max) return false;
      if (!onStep(v, f.step)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = widget.color ?? cs.primary;
    return Focus(
      autofocus: true,
      focusNode: _focusNode,
      onKeyEvent: _onKey,
      child: SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, 0, AppSpace.m, AppSpace.m),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpace.s),
          for (var i = 0; i < widget.fields.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() {
                  _focusNode.requestFocus();
                  _focus = i;
                  _fresh = true;
                }),
                child: Container(
                  // Fixed height: the row must not change size when the value or a backspace changes,
                  // or the keys move under the finger.
                  height: 60,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: i == _focus ? color : cs.outlineVariant, width: i == _focus ? 2 : 1),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(widget.fields[i].label + (widget.fields[i].optional ? context.tr(' (optional)', ' (اختياري)') : ''), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(_text[i].isEmpty ? '-' : _text[i],
                        maxLines: 1,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.2)),
                    const SizedBox(width: 6),
                    Text(widget.fields[i].unit, maxLines: 1),
                  ]),
                ),
              ),
            ),
          for (final f in widget.fields)
            if (f.step != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                    context.tr('${fmtNum(f.min, places: 2)} to ${fmtNum(f.max, places: 2)} ${f.unit}, in steps of ${fmtNum(f.step!, places: 2)}',
                        '${fmtNum(f.min, places: 2)} لـ ${fmtNum(f.max, places: 2)} ${f.unit}، بزيادة ${fmtNum(f.step!, places: 2)}'),
                    key: const Key('keypad-step-hint'),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
          const SizedBox(height: AppSpace.s),
          // The keypad keeps its familiar left-to-right layout in both languages.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(children: [
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
                ['.', '0', '<'],
              ])
                Row(children: [
                  for (final k in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: SizedBox(
                          height: 64,
                          child: FilledButton.tonal(
                            onPressed: (k == '.' && !_f.decimal) ? null : () => _key(k),
                            child: k == '<' ? const Icon(Icons.backspace_outlined) : Text(k, style: const TextStyle(fontSize: 24)),
                          ),
                        ),
                      ),
                    ),
                ]),
            ]),
          ),
          const SizedBox(height: AppSpace.s),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppColors.onColor(color)),
              onPressed: _valid ? _submit : null,
              child: Text(widget.saveLabel ?? context.tr('Save', 'حفظ'), style: const TextStyle(fontSize: 18)),
            ),
          ),
        ]),
      ),
    ));
  }
}

/// A weigh-in this far (kg) from the last one (or the start weight) asks for a second look.
const weighInJumpKg = 5.0;

/// Whether [kg] is implausible next to [referenceKg] (the last weigh-in, or the start weight when none).
bool weighInNeedsConfirm(double kg, double? referenceKg) => referenceKg != null && (kg - referenceKg).abs() > weighInJumpKg;

/// Weigh-in sheet used from both Track and Today. Returns (kg, waist?) or null. A change of more than
/// [weighInJumpKg] from [lastKg] (or [startKg] when there is no last one) asks "Save 252.5 kg?" first.
Future<({double kg, double? waist})?> askWeighIn(BuildContext context, String person, {double? lastKg, double? lastWaist, double? startKg}) async {
  double? typedKg = lastKg, typedWaist = lastWaist;
  while (true) {
  if (!context.mounted) return null;
  final r = await showKeypadSheet(
    context,
    title: context.tr('${personLabelOf(context, person)}: weigh-in', '${personLabelOf(context, person)}: تسجيل الوزن'),
    color: personColor(person),
    fields: [
      KeypadField(label: context.tr('Weight', 'الوزن'), unit: context.tr('kg', 'كجم'), initial: typedKg, min: 30, max: 400),
      KeypadField(label: context.tr('Waist', 'الوسط'), unit: context.tr('cm', 'سم'), initial: typedWaist, min: 40, max: 250, optional: true),
    ],
  );
  if (r == null || r[0] == null) return null;
  final kg = r[0]!;
  if (weighInNeedsConfirm(kg, lastKg ?? startKg)) {
    if (!context.mounted) return null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.tr('Save ${fmtNum(kg)} kg?', 'نحفظ ${fmtNum(kg)} كجم؟')),
        content: Text(c.tr(
            'That is more than ${fmtNum(weighInJumpKg)} kg away from ${lastKg != null ? 'your last weigh-in' : 'your start weight'} (${fmtNum((lastKg ?? startKg)!)} kg).',
            'ده بعيد أكتر من ${fmtNum(weighInJumpKg)} كجم عن ${lastKg != null ? 'آخر وزن' : 'وزن البداية'} (${fmtNum((lastKg ?? startKg)!)} كجم).')),
        actions: [
          TextButton(onPressed: () => popOnce(c, false), child: Text(c.tr('Cancel', 'إلغاء'))),
          FilledButton(onPressed: () => popOnce(c, true), child: Text(c.tr('Save', 'حفظ'))),
        ],
      ),
    );
    if (ok != true) {
      // Cancel goes back to the keypad with what was typed (R2-U13), not out of the sheet.
      typedKg = kg;
      typedWaist = r[1];
      continue;
    }
  }
  return (kg: kg, waist: r[1]);
  }
}
