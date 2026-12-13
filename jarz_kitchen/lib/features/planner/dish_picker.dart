// Searchable dish picker sheet with live rule warnings.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/media/media.dart';
import '../../core/models/models.dart' show decodeStrings;
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../library/library_repository.dart';
import '../library/library_widgets.dart';
import 'rules/household_rules.dart';

/// R8-U6: one row per dish name and per variant group ("Beef pho" listed as a dinner and as a soup, three Adana kebabs):
/// [ordered] is best first, so the first of each group stays.
List<Dish> dedupeForPicker(List<Dish> ordered) {
  final seen = <String>{};
  final out = <Dish>[];
  for (final d in ordered) {
    final keys = ['name:${d.name.toLowerCase().trim()}', for (final t in decodeStrings(d.tagsJson)) if (t.startsWith('variant:')) t];
    if (keys.any(seen.contains)) continue;
    seen.addAll(keys);
    out.add(d);
  }
  return out;
}

Set<String> mealTypesForSlot(String slot) => switch (slot) {
      'breakfast' => {'breakfast'},
      'snack' => {'snack', 'drink', 'side'},
      _ => {'dinner', 'soup', 'side'},
    };

/// Returns the picked dish id, '' to clear the slot, or null if dismissed.
Future<String?> showDishPicker(
  BuildContext context, {
  required String slot,
  required DateTime day,
  required List<PlanEntry> weekEntries,
  List<int> swimDays = const [],
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (ctx, sc) => _Picker(scroll: sc, slot: slot, day: day, weekEntries: weekEntries, swimDays: swimDays),
    ),
  );
}

class _Picker extends ConsumerStatefulWidget {
  final ScrollController scroll;
  final String slot;
  final DateTime day;
  final List<PlanEntry> weekEntries;
  final List<int> swimDays;
  const _Picker({required this.scroll, required this.slot, required this.day, required this.weekEntries, required this.swimDays});
  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  String q = '';
  String? protein;

  @override
  Widget build(BuildContext context) {
    final dishes = ref.watch(dishesProvider).value ?? const <Dish>[];
    final ratings = ref.watch(avgRatingProvider);
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    final ings = ref.watch(ingredientMapProvider);
    final comps = ref.watch(componentMapProvider);
    final types = mealTypesForSlot(widget.slot);
    final s = q.trim().toLowerCase();
    final ranked = dishes.where((d) {
      if (!types.contains(d.mealType) || d.status == 'drop') return false;
      if (protein != null && d.proteinType != protein) return false;
      return s.isEmpty || '${d.name} ${d.nameAr ?? ''} ${d.tradition ?? ''}'.toLowerCase().contains(s);
    }).toList()
      ..sort((a, b) => (ratings[b.id] ?? 0).compareTo(ratings[a.id] ?? 0) != 0 ? (ratings[b.id] ?? 0).compareTo(ratings[a.id] ?? 0) : a.name.compareTo(b.name));

    final shown = dedupeForPicker(ranked);

    // R4-U6: the entry being replaced is left out by calendar day, and so is any other row of that slot on the
    // same day, so the dish already in the slot is not counted next to its own replacement ("planned 2 times")
    final pickDay = DateTime(widget.day.year, widget.day.month, widget.day.day);
    final others = widget.weekEntries.where((e) => !(DateTime(e.day.year, e.day.month, e.day.day) == pickDay && e.slot == widget.slot)).toList();
    final before = widget.slot == 'dinner' ? checkWeek(widget.weekEntries, dishes, swimDays: widget.swimDays).map((i) => '${i.code}|${i.message}').toSet() : <String>{};

    List<RuleIssue> issuesFor(Dish d) {
      final out = <RuleIssue>[...checkDish(d, people: people, ingredients: ings, components: comps).where((i) => i.severity != Severity.info)];
      if (widget.slot == 'dinner') {
        final sim = [
          ...others,
          PlanEntry(id: 'sim', updatedAt: DateTime.now(), deleted: false, day: widget.day, slot: 'dinner', dishId: d.id, freeText: null, carbDay: false, status: 'planned', note: null),
        ];
        out.addAll(checkWeek(sim, dishes, swimDays: widget.swimDays).where((i) => i.severity != Severity.info && !before.contains('${i.code}|${i.message}') && !i.code.startsWith('rhythm_') && (i.dishId == d.id || i.dishId == null)));
      }
      out.sort(compareIssues);
      return out;
    }

    final baseRhythm = weekRhythm(others, dishes);

    /// Per-dish rhythm hint: only when this dish changes a relevant count.
    ({String text, bool ok})? hintFor(Dish d) {
      if (widget.slot != 'dinner') return null;
      switch (d.proteinType) {
        case 'chicken':
          final n = baseRhythm.chicken + 1;
          return n <= 3
              ? (text: context.tr('adds your ${_ord(n)} chicken dinner', 'بتضيف عشا الفراخ رقم $n'), ok: true)
              : (text: context.tr('would make $n chicken dinners (target 3)', 'هتبقى $n عشا فراخ (المستهدف 3)'), ok: false);
        case 'beef' || 'lamb':
          final n = baseRhythm.redMeat + 1;
          return n <= 2
              ? (text: context.tr('adds your ${_ord(n)} red-meat dinner', 'بتضيف عشا اللحمة رقم $n'), ok: true)
              : (text: context.tr('would make $n red-meat dinners (target 2)', 'هتبقى $n عشا لحمة (المستهدف 2)'), ok: n <= 3);
        case 'fish' || 'shrimp' || 'seafood':
          final n = baseRhythm.seafood + 1;
          return n <= 2
              ? (text: context.tr('adds your ${_ord(n)} seafood dinner', 'بتضيف عشا المأكولات البحرية رقم $n'), ok: true)
              : (text: context.tr('would make $n seafood dinners (target 2)', 'هتبقى $n عشا مأكولات بحرية (المستهدف 2)'), ok: false);
      }
      return null;
    }

    return Column(children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              autofocus: false,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search ${widget.slot} dishes', 'ابحث في أطباق ${tlabel(context, widget.slot)}'), border: const OutlineInputBorder()),
              onChanged: (v) => setState(() => q = v),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: () => popOnce(context, ''), child: Text(context.tr('Clear slot', 'امسح الخانة'))),
        ]),
      ),
      if (widget.slot == 'dinner')
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsetsDirectional.symmetric(horizontal: 12), children: [
            for (final p in const ['chicken', 'beef', 'lamb', 'fish', 'shrimp', 'seafood'])
              Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: FilterChip(label: Text(tlabel(context, p)), selected: protein == p, onSelected: (v) => setState(() => protein = v ? p : null))),
          ]),
        ),
      Expanded(
        child: shown.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    s.isNotEmpty
                        ? context.tr("No dishes match '${q.trim()}'", "مفيش أطباق بتطابق '${q.trim()}'")
                        : (protein != null
                            ? context.tr('No ${tlabel(context, protein!)} dishes for this slot.', 'مفيش أطباق ${tlabel(context, protein!)} للخانة دي.')
                            : context.tr('No dishes for this slot yet. Add one in the library.', 'مفيش أطباق للخانة دي لسه. ضيف واحد في المكتبة.')),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                controller: widget.scroll,
                // room for the bottom navigation bar, so the last row is never hidden under it
                padding: EdgeInsets.only(bottom: Theme.of(context).navigationBarTheme.height ?? 80),
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final d = shown[i];
                  final issues = issuesFor(d);
                  final worst = issues.isEmpty ? null : issues.first;
                  final hint = hintFor(d);
                  return ListTile(
                    leading: DishPhoto(dishId: d.id, proteinType: d.proteinType, size: 48, radius: 8),
                    title: Text(dishTitle(context, d)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text([if (d.proteinType != null) tlabel(context, d.proteinType!), tlabel(context, d.difficulty), if (d.activeMin != null) context.tr('${d.activeMin} min', '${d.activeMin} دقيقة')].join(' · ')),
                      if (worst != null) Text(pickerIssueText(context, worst), style: TextStyle(color: severityColor(worst.severity), fontSize: 12, fontWeight: FontWeight.w600)),
                      if (hint != null) Text('${hint.ok ? '✓ ' : ''}${hint.text}', style: TextStyle(color: hint.ok ? AppColors.herb : Colors.orange.shade800, fontSize: 12)),
                    ]),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      StarsRow(ratings[d.id]),
                      const SizedBox(width: 6),
                      if (worst != null) Icon(severityIcon(worst.severity), color: severityColor(worst.severity)),
                    ]),
                    onTap: () => popOnce(context, d.id),
                  );
                },
              ),
      ),
    ]);
  }
}

/// The warning line of a dish in the picker. A repeat is worded for the choice being made: the dish is on the plan
/// once now, and picking it again would be the Nth time (R4-U6: "planned 2 times" read as if it already were).
String pickerIssueText(BuildContext context, RuleIssue i) {
  if (i.code == 'repeat') {
    final n = int.tryParse(RegExp(r'planned (\d+) times').firstMatch(i.message)?.group(1) ?? '');
    if (n != null) {
      return context.tr('Already on the plan this week: this would be time $n', 'موجود في خطة الأسبوع: دي هتبقى المرة رقم $n');
    }
  }
  return issueText(context, i);
}

String _ord(int n) => switch (n) { 1 => '1st', 2 => '2nd', 3 => '3rd', _ => '${n}th' };


/// "Replace this dinner": title, search box and protein filter chips, any dish by default
/// ([suggested] first, e.g. the same protein). Returns the picked dish id or null.
Future<String?> showReplaceDinnerSheet(
  BuildContext context, {
  required List<Dish> candidates,
  Set<String> suggested = const {},
  String? currentName,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (c) => _ReplaceSheet(candidates: candidates, suggested: suggested, currentName: currentName),
  );
}

class _ReplaceSheet extends StatefulWidget {
  final List<Dish> candidates;
  final Set<String> suggested;
  final String? currentName;
  const _ReplaceSheet({required this.candidates, required this.suggested, this.currentName});
  @override
  State<_ReplaceSheet> createState() => _ReplaceSheetState();
}

class _ReplaceSheetState extends State<_ReplaceSheet> {
  String q = '';
  String? protein;

  @override
  Widget build(BuildContext context) {
    final s = q.trim().toLowerCase();
    final shown = [
      for (final d in widget.candidates)
        if ((protein == null || d.proteinType == protein) && (s.isEmpty || '${d.name} ${d.nameAr ?? ''} ${d.tradition ?? ''}'.toLowerCase().contains(s))) d
    ]..sort((a, b) {
        final sa = widget.suggested.contains(a.id) ? 0 : 1, sb = widget.suggested.contains(b.id) ? 0 : 1;
        return sa != sb ? sa.compareTo(sb) : a.name.compareTo(b.name);
      });
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              widget.currentName == null ? context.tr('Replace this dinner', 'غيّر العشا ده') : context.tr('Replace ${widget.currentName}', 'غيّر ${widget.currentName}'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search dinners', 'ابحث في العشا'), border: const OutlineInputBorder()),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsetsDirectional.symmetric(horizontal: 12), children: [
            Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoiceChip(label: Text(context.tr('Any dish', 'أي طبق')), selected: protein == null, onSelected: (_) => setState(() => protein = null))),
            for (final p in const ['chicken', 'beef', 'lamb', 'fish', 'shrimp', 'seafood'])
              Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: FilterChip(label: Text(tlabel(context, p)), selected: protein == p, onSelected: (v) => setState(() => protein = v ? p : null))),
          ]),
        ),
        Flexible(
          child: shown.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(s.isNotEmpty ? context.tr("No dishes match '${q.trim()}'", "مفيش أطباق بتطابق '${q.trim()}'") : context.tr('No other dishes to offer.', 'مفيش أطباق تانية نعرضها.'), textAlign: TextAlign.center),
                )
              : ListView(shrinkWrap: true, padding: EdgeInsets.only(bottom: Theme.of(context).navigationBarTheme.height ?? 80), children: [
                  for (final d in shown.take(60))
                    ListTile(
                      minTileHeight: 64,
                      leading: DishPhoto(dishId: d.id, proteinType: d.proteinType, size: 48),
                      title: Text(dishTitle(context, d), maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(d.activeMin == null ? '' : context.tr('${d.activeMin} min active', '${d.activeMin} دقيقة شغل فعلي')),
                      onTap: () => popOnce(context, d.id),
                    ),
                ]),
        ),
      ]),
    );
  }
}
