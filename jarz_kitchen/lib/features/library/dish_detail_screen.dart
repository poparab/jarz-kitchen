import '../../core/nav.dart';
import '../../core/widgets/snack_on_navigation.dart' show showUndoSnackBar;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/person_names.dart' show personLabelById;
import '../../core/media/media.dart';
import '../../core/models/models.dart';
import '../../core/clock.dart' show todayProvider;
import '../../core/providers.dart';
import '../../core/group_names_ar.dart' show ingredientGroupAr;
import '../../core/rules/portions.dart';
import '../../core/tag_names_ar.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../cook/service_widgets.dart' show serviceText;
import '../planner/plan_repository.dart';
import '../planner/rules/fridge_life.dart';
import '../planner/rules/household_rules.dart';
import '../planner/rules/plates.dart';
import '../prep/method_view.dart';
import 'library_repository.dart';
import 'library_widgets.dart';

enum PlateView { table, him, her }

/// Short person label for the narrow segmented button (full names on wide screens).
String _short(BuildContext c, String id) {
  final narrow = MediaQuery.sizeOf(c).width < 600;
  return switch (id) {
    'him' => narrow ? c.tr('Him', 'هو') : personLabelById(c, 'him'),
    _ => narrow ? c.tr('Her', 'هي') : personLabelById(c, 'her'),
  };
}

class DishDetailScreen extends ConsumerStatefulWidget {
  final String id;
  const DishDetailScreen({super.key, required this.id});
  @override
  ConsumerState<DishDetailScreen> createState() => _DishDetailScreenState();
}

class _DishDetailScreenState extends ConsumerState<DishDetailScreen> {
  PlateView view = PlateView.table;
  final _menuGuard = OnceGuard();

  Future<void> _duplicate(Dish dish) => _menuGuard.run(() async {
        final id = await ref.read(libraryRepositoryProvider).duplicate(dish);
        if (mounted) context.push('/library/edit/$id');
      });

  Future<void> _delete(Dish dish) => _menuGuard.run(() async {
        final repo = ref.read(libraryRepositoryProvider);
        final messenger = ScaffoldMessenger.of(context);
        final undoLabel = context.tr('Undo', 'تراجع');
        final doneText = context.tr('Dish deleted', 'الطبق اتمسح');
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(c.tr('Delete this dish?', 'نمسح الطبق ده؟')),
            content: Text(c.tr('It leaves the library and any plan that uses it will show an empty slot.', 'هيتشال من المكتبة وأي خطة بتستخدمه هتظهر فيها خانة فاضية.')),
            actions: [
              TextButton(onPressed: () => popOnce(c, false), child: Text(c.tr('Cancel', 'إلغاء'))),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error),
                onPressed: () => popOnce(c, true),
                child: Text(c.tr('Delete', 'امسح')),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        await repo.deleteDish(dish.id);
        showUndoSnackBar(messenger, SnackBar(content: Text(doneText), action: SnackBarAction(label: undoLabel, onPressed: () => repo.undeleteDish(dish.id))));
        if (mounted) popOrGo(context, '/library');
      });

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(dishesProvider).isLoading;
    final dish = ref.watch(dishProvider(widget.id));
    if (dish == null) {
      return Scaffold(
        appBar: AppBar(leading: deepLinkBack(context, '/library'), title: Text(context.tr('Dish', 'الطبق'))),
        body: Center(child: loading ? const CircularProgressIndicator() : Text(context.tr('This dish was not found', 'الطبق ده مش موجود'))),
      );
    }
    final ings = ref.watch(ingredientMapProvider);
    final comps = ref.watch(componentMapProvider);
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    final issues = checkDish(dish, people: people, ingredients: ings, components: comps);
    final ratings = (ref.watch(allRatingsProvider).value ?? const <Rating>[]).where((r) => r.dishId == dish.id).toList();
    final avg = ref.watch(avgRatingProvider)[dish.id];
    final lines = decodeList(dish.ingredientsJson, IngredientLine.fromJson);
    final steps = decodeList(dish.stepsJson, CookStep.fromJson);
    final prep = decodeList(dish.prepTasksJson, PrepTask.fromJson);
    final refs = decodeList(dish.componentsJson, DishComponentRef.fromJson);
    final freezer = FreezerInfo.parse(dish.freezerJson);
    final safety = SafetyInfo.parse(dish.safetyJson);
    final tags = displayTags(decodeStrings(dish.tagsJson), arabic: context.isArabic);
    final svc = ServiceCard.parse(dish.serviceJson);
    final fzNote = context.isArabic ? freezer.labelNoteAr : freezer.labelNote;
    final ar = context.isArabic;
    final summary = ar ? svc.summaryAr : dish.summary;
    final splitNote = ar ? svc.splitNoteAr : dish.splitNote;
    final carbSide = ar ? svc.carbSideAr : dish.carbSide;
    final tradition = traditionIn(dish.tradition, arabic: ar);
    final repo = ref.read(libraryRepositoryProvider);
    final t = Theme.of(context).textTheme;

    final groups = <String, List<IngredientLine>>{};
    for (final l in lines) {
      (groups[l.group ?? ''] ??= []).add(l);
    }

    final himPortions = ServiceCard.parse(dish.serviceJson).himPlate?.portions ?? hisFactor;
    final himNums = himPlate(dish), herNums = herPlate(dish);

    String qtyFor(IngredientLine l) {
      if (l.qty == null) return lineQty(context, null, l.unit);
      final q = switch (view) {
        PlateView.table => l.qty,
        PlateView.him => plateQty(l, 'him', himPortions: himPortions),
        PlateView.her => plateQty(l, 'her'),
      };
      return lineQty(context, q, l.unit);
    }

    return Scaffold(
      appBar: AppBar(
        leading: deepLinkBack(context, '/library'),
        title: Text(dishTitle(context, dish), overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(tooltip: context.tr('Edit', 'تعديل'), icon: const Icon(Icons.edit), onPressed: () => context.push('/library/edit/${dish.id}')),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'duplicate') {
                _duplicate(dish);
              } else if (v == 'delete') {
                _delete(dish);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'duplicate', child: Text(context.tr('Duplicate', 'نسخ'))),
              PopupMenuItem(value: 'delete', child: Text(context.tr('Delete', 'مسح'))),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => context.push('/cook/${dish.id}'),
                icon: const Icon(Icons.play_arrow),
                label: Text(context.tr('Cook now', 'اطبخ دلوقتي')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => _addToPlan(context, ref, dish),
                icon: const Icon(Icons.event_available),
                label: Text(context.tr('Add to plan', 'ضيف للخطة')),
              ),
            ),
          ]),
        ),
      ),
      body: ListView(padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24), children: [
        DishPhoto(dishId: dish.id, proteinType: dish.proteinType),
        if (ref.watch(dishCreditsProvider).value?[dish.id] case final credit?)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 4),
            child: Text(credit, style: t.bodySmall?.copyWith(color: Colors.grey)),
          ),
        const SizedBox(height: 12),
        // the other-language name: the Arabic name under the English title; in Arabic no English line
        if (!context.isArabic && dish.nameAr != null) Text(dish.nameAr!, style: t.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          StatusPill(dish.status),
          HeatIcons(dish.heat),
          StarsRow(avg),
          Chip(label: Text(tlabel(context, dish.mealType))),
          if (dish.proteinType != null) Chip(label: Text(tlabel(context, dish.proteinType!))),
          if (tradition != null) Chip(label: Text(tradition)),
          Chip(label: Text(tlabel(context, dish.difficulty))),
          if (dish.activeMin != null) Chip(label: Text(context.tr('${dish.activeMin} min active', '${dish.activeMin} دقيقة شغل فعلي'))),
          if (dish.totalMin != null) Chip(label: Text(context.tr('${dish.totalMin} min total', '${dish.totalMin} دقيقة إجمالي'))),
        ]),
        if (summary != null && summary.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(summary)),
        const SizedBox(height: 8),
        Row(children: [
          Text(context.tr('Status: ', 'الحالة: ')),
          Expanded(
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'keep', label: Text(context.tr('Keep', 'نحتفظ'))),
                ButtonSegment(value: 'tweak', label: Text(context.tr('Tweak', 'نعدّل'))),
                ButtonSegment(value: 'drop', label: Text(context.tr('Drop', 'نستبعد'))),
                ButtonSegment(value: 'want_to_try', label: Text(context.tr('Try', 'نجرّب'))),
              ],
              emptySelectionAllowed: true,
              selected: {if (const {'keep', 'tweak', 'drop', 'want_to_try'}.contains(dish.status)) dish.status},
              onSelectionChanged: (s) => repo.setStatus(dish.id, s.isEmpty ? 'active' : s.first),
            ),
          ),
        ]),
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(context.tr('Household rules', 'قواعد البيت'), style: t.titleMedium),
          for (final i in issues) IssueTile(i),
        ],
        const Divider(height: 32),
        if (refs.isNotEmpty) ...[
          Text(context.tr('Components', 'المكونات الأساسية'), style: t.titleMedium),
          Wrap(spacing: 8, children: [
            for (final r in refs) Chip(label: Text('${tlabel(context, r.role)}: ${(context.isArabic ? comps[r.componentId]?.nameAr : null) ?? comps[r.componentId]?.name ?? r.componentId}')),
          ]),
          const SizedBox(height: 12),
        ],
        Text(context.tr('Ingredients', 'المكونات'), style: t.titleMedium),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<PlateView>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: PlateView.table, label: Text(context.tr('Table', 'السفرة'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ButtonSegment(value: PlateView.him, label: Text(_short(context, 'him'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ButtonSegment(value: PlateView.her, label: Text(_short(context, 'her'), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            selected: {view},
            onSelectionChanged: (s) => setState(() => view = s.first),
          ),
        ),
        if (splitNote != null && splitNote.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(top: 4), child: Text(context.tr('Split: $splitNote', 'التقسيم: $splitNote'), style: t.bodySmall)),
        if (lines.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(context.tr('No ingredients yet. Tap Edit to add them.', 'مفيش مكونات لسه. اضغط تعديل علشان تضيفها.'))),
        for (final g in groups.entries) ...[
          if (g.key.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(ar ? (ingredientGroupAr[g.key] ?? 'المكونات') : g.key, style: t.titleSmall)),
          for (final l in g.value)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: view == PlateView.table ? null : Icon(Icons.circle, size: 10, color: view == PlateView.him ? AppColors.him : AppColors.her),
              title: Text(l.nameIn(context.isArabic, {if (l.ingredientId != null && (ings[l.ingredientId]?.nameAr ?? '').isNotEmpty) l.ingredientId!: ings[l.ingredientId]!.nameAr!}) + (l.finisher ? context.tr('  (finisher)', '  (للتشطيب)') : '')),
              subtitle: [if (!context.isArabic) ings[l.ingredientId]?.nameAr, context.isArabic ? l.noteAr : l.note].whereType<String>().isEmpty ? null : Text([if (!context.isArabic) ings[l.ingredientId]?.nameAr, context.isArabic ? l.noteAr : l.note].whereType<String>().join(' · ')),
              trailing: Text(qtyFor(l), style: t.titleSmall),
            ),
        ],
        if (carbSide != null && carbSide.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(context.tr('Carb side: $carbSide', 'طبق النشويات: $carbSide'))),
        const Divider(height: 32),
        Text(context.tr('Steps', 'الخطوات'), style: t.titleMedium),
        if (steps.isEmpty) Text(context.tr('No steps yet', 'مفيش خطوات لسه')),
        for (var i = 0; i < steps.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
            title: Text(serviceText(context, steps[i].text, steps[i].textAr)),
            subtitle: [if (steps[i].minutes != null) context.tr('${steps[i].minutes} min', '${steps[i].minutes} دقيقة'), if (steps[i].tempC != null) '${steps[i].tempC} °C'].isEmpty
                ? null
                : Text([if (steps[i].minutes != null) context.tr('${steps[i].minutes} min', '${steps[i].minutes} دقيقة'), if (steps[i].tempC != null) '${steps[i].tempC} °C'].join(' · ')),
          ),
        if (prep.isNotEmpty) ...[
          const Divider(height: 32),
          Text(context.tr('Prep tasks', 'مهام التحضير'), style: t.titleMedium),
          for (final p in prep) ...[
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(p.who == 'him' ? Icons.person : (p.who == 'her' ? Icons.person_outline : Icons.people), color: p.who == 'him' ? AppColors.him : (p.who == 'her' ? AppColors.her : null)),
              title: Text(serviceText(context, p.title, p.titleAr)),
              subtitle: Text('${tlabel(context, p.when)} · ${tlabel(context, p.kind)} · ${context.tr('${p.minutes} min', '${p.minutes} دقيقة')}'),
            ),
            if (p.steps.isNotEmpty)
              ExpansionTile(
                key: PageStorageKey('method-${p.id}'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(context.tr('How to make it', 'طريقة العمل')),
                children: [MethodSteps(p.steps)],
              ),
          ],
        ],
        const Divider(height: 32),
        Text(context.tr('Freezer and safety', 'الفريزر والأمان'), style: t.titleMedium),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.ac_unit),
          title: Text(freezer.freezable ? context.tr('Freezes well${freezer.acidAtThaw ? ' (add the acid at thaw)' : ''}', 'بيتجمد كويس${freezer.acidAtThaw ? ' (ضيف الحموضة وقت التسييح)' : ''}') : context.tr('Not for the freezer', 'مش للفريزر')),
          subtitle: [if (fzNote != null) fzNote, if (freezer.keepsDaysFridge != null) context.tr('Fridge: ${freezer.keepsDaysFridge} days', 'التلاجة: ${freezer.keepsDaysFridge} يوم')].isEmpty
              ? null
              : Text([if (fzNote != null) fzNote, if (freezer.keepsDaysFridge != null) context.tr('Fridge: ${freezer.keepsDaysFridge} days', 'التلاجة: ${freezer.keepsDaysFridge} يوم')].join(' · ')),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.health_and_safety, color: AppColors.her),
          title: Text(safety.herTargetTempC != null ? context.tr('Her portion: ${safety.herTargetTempC} C', 'نصيبها: ${safety.herTargetTempC} °C') : context.tr('No target temperature saved for her', 'مفيش درجة حرارة محفوظة ليها')),
          subtitle: (ar ? safety.noteAr : safety.note) == null ? null : Text((ar ? safety.noteAr : safety.note)!),
        ),
        if (dish.kcalPerPortion != null)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.local_fire_department_outlined),
            title: Text(context.tr(
                '${personLabelById(context, 'her')} ${fmtInt(context, herNums.kcal)} kcal · ${fmtInt(context, herNums.proteinG)} g protein',
                '${personLabelById(context, 'her')} ${fmtInt(context, herNums.kcal)} سعرة · ${fmtInt(context, herNums.proteinG)} جم بروتين')),
            subtitle: Text(context.tr(
                '${personLabelById(context, 'him')} ${fmtInt(context, himNums.kcal)} kcal · ${fmtInt(context, himNums.proteinG)} g protein (${fmtInt(context, himPortions)} portions, finishers 1.3x)',
                '${personLabelById(context, 'him')} ${fmtInt(context, himNums.kcal)} سعرة · ${fmtInt(context, himNums.proteinG)} جم بروتين (${fmtInt(context, himPortions)} حصة، التشطيبات 1.3 مرة)')),
          ),
        if (tags.isNotEmpty) Wrap(spacing: 6, children: [for (final tg in tags) Chip(label: Text(tg), visualDensity: VisualDensity.compact)]),
        const Divider(height: 32),
        Text(context.tr('Ratings and tweaks', 'التقييمات والتعديلات'), style: t.titleMedium),
        if (dish.tweakNotes != null) Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(context.tr('Tweak notes: ${dish.tweakNotes}', 'ملاحظات التعديل: ${dish.tweakNotes}')))),
        if (ratings.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(context.tr('Not rated yet. Ratings come after you cook it.', 'لسه متقيّمش. التقييم بيجي بعد ما تطبخه.'))),
        for (final r in ratings)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.person, color: r.person == 'him' ? AppColors.him : AppColors.her),
            title: Text('${personLabelById(context, r.person)}: ${tlabel(context, r.verdict)}${r.stars != null ? context.tr(' · ${r.stars} stars', ' · ${r.stars} نجوم') : ''}'),
            subtitle: Text('${fmtDate(context, 'd MMM y', r.day)}${r.note == null ? '' : '\n${r.note}'}'),
          ),
      ]),
    );
  }
}

Future<void> _addToPlan(BuildContext context, WidgetRef ref, Dish dish) async {
  final todayDay = ref.read(todayProvider);
  final start = prepWeekStart(todayDay);
  final day = await showDatePicker(
    context: context,
    initialDate: todayDay,
    firstDate: addDays(start, -14),
    lastDate: addDays(start, 90),
    helpText: context.tr('Pick a day', 'اختار يوم'),
  );
  if (day == null || !context.mounted) return;
  var slot = switch (dish.mealType) { 'breakfast' => 'breakfast', 'snack' || 'drink' => 'snack', _ => 'dinner' };
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(context.tr('Add to ${fmtDate(context, 'EEE d MMM', day)}', 'ضيف في ${fmtDate(context, 'EEE d MMM', day)}')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          // R2-S8: a fridge-only dish placed beyond its fridge life from the prep session says so here.
          if (slot == 'dinner' && !fridgeLifeOk(dish, day))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s),
              child: Text(
                context.tr(
                    'Warning: ${dish.name} is not for the freezer and keeps ${fridgeOnlyDays(dish)} days in the fridge. By ${fmtDate(context, 'EEEE', day)} it is too old. Pick an earlier day.',
                    'تحذير: ${dish.nameAr ?? dish.name} مش للفريزر وبتتحفظ ${fridgeOnlyDays(dish)} أيام في التلاجة. بحلول ${fmtDate(context, 'EEEE', day)} هتبقى قديمة. اختار يوم أبكر.'),
                key: const Key('fridge-life-warning'),
                style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600),
              ),
            ),
          DropdownButton<String>(
            value: slot,
            isExpanded: true,
            items: [
              DropdownMenuItem(value: 'breakfast', child: Text(context.tr('Breakfast', 'فطار'))),
              DropdownMenuItem(value: 'dinner', child: Text(context.tr('Dinner', 'عشا'))),
              DropdownMenuItem(value: 'snack', child: Text(context.tr('Snack', 'سناك'))),
            ],
            onChanged: (v) => set(() => slot = v ?? slot),
          ),
        ]),
        actions: [TextButton(onPressed: () => popOnce(c, false), child: Text(context.tr('Cancel', 'إلغاء'))), FilledButton(onPressed: () => popOnce(c, true), child: Text(context.tr('Add', 'ضيف')))],
      ),
    ),
  );
  if (ok != true) return;
  await ref.read(planRepositoryProvider).setSlot(day, slot, dish.id);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Added to ${fmtDate(context, 'EEE d MMM', day)} ($slot)', 'اتضاف في ${fmtDate(context, 'EEE d MMM', day)} (${tlabel(context, slot)})'))));
  }
}
