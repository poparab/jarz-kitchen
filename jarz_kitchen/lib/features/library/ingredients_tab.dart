import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import 'library_repository.dart';
import 'library_widgets.dart';

class IngredientsTab extends ConsumerStatefulWidget {
  const IngredientsTab({super.key});
  @override
  ConsumerState<IngredientsTab> createState() => _IngredientsTabState();
}

class _IngredientsTabState extends ConsumerState<IngredientsTab> {
  String q = '';
  String? category;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ingredientsProvider);
    final all = async.value ?? const <Ingredient>[];
    final cats = ({for (final i in all) i.category}.toList()..sort());
    final s = q.trim().toLowerCase();
    final shown = all.where((i) {
      if (category != null && i.category != category) return false;
      return s.isEmpty || '${i.nameEn} ${i.nameAr ?? ''}'.toLowerCase().contains(s);
    }).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 4),
        child: TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search ingredients (English or Arabic)', 'ابحث في المكونات (إنجليزي أو عربي)'), border: const OutlineInputBorder()),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsetsDirectional.symmetric(horizontal: 12), children: [
          for (final c in cats)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(label: Text(tlabel(context, c)), selected: category == c, onSelected: (v) => setState(() => category = v ? c : null)),
            ),
        ]),
      ),
      Expanded(
        child: async.isLoading
            ? const Center(child: CircularProgressIndicator())
            : shown.isEmpty
                ? Center(child: Text(context.tr('No ingredients found', 'مفيش مكونات')))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final ing = shown[i];
                      final flags = decodeStrings(ing.flagsJson);
                      return ListTile(
                        title: Text(context.isArabic && (ing.nameAr?.isNotEmpty ?? false) ? ing.nameAr! : ing.nameEn),
                        subtitle: Text([if (!context.isArabic && ing.nameAr != null) ing.nameAr!, tlabel(context, ing.category), tlabel(context, ing.defaultShop)].join(' · ')),
                        trailing: flags.isEmpty ? null : const Icon(Icons.flag, color: Colors.orange),
                        onTap: () => _showIngredient(context, ing),
                      );
                    },
                  ),
      ),
    ]);
  }
}

void _showIngredient(BuildContext context, Ingredient ing) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, sc) => Consumer(builder: (ctx, ref, _) {
        final subs = (ref.watch(substitutionsProvider).value ?? const <Substitution>[])
            .where((s) => s.fromName.toLowerCase() == ing.nameEn.toLowerCase() || s.toName.toLowerCase() == ing.nameEn.toLowerCase())
            .toList();
        final flags = decodeStrings(ing.flagsJson);
        String n(double? v) => v == null ? '-' : fmtNum(v);
        return ListView(controller: sc, padding: const EdgeInsets.all(16), children: [
          Text(ctx.isArabic && (ing.nameAr?.isNotEmpty ?? false) ? ing.nameAr! : ing.nameEn, style: Theme.of(ctx).textTheme.headlineSmall),
          if (!ctx.isArabic && ing.nameAr != null) Text(ing.nameAr!, style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            Chip(label: Text(tlabel(ctx, ing.category))),
            Chip(label: Text(ctx.tr('Shop: ${label(ing.defaultShop)}', 'من: ${tlabel(ctx, ing.defaultShop)}'))),
            Chip(label: Text(ctx.tr('Unit: ${ing.unit}', 'الوحدة: ${ing.unit}'))),
            if (ing.role != null) Chip(label: Text(ing.role!)),
            for (final f in flags) Chip(label: Text(flagLabel(ctx, f)), backgroundColor: Colors.orange.withValues(alpha: 0.2)),
          ]),
          const SizedBox(height: 8),
          Text(ctx.tr('Per 100 g', 'لكل 100 جم'), style: Theme.of(ctx).textTheme.titleMedium),
          Text(ctx.tr('${n(ing.kcal100)} kcal · protein ${n(ing.protein100)} g · carbs ${n(ing.carbs100)} g · fat ${n(ing.fat100)} g · fiber ${n(ing.fiber100)} g', '${n(ing.kcal100)} سعرة · بروتين ${n(ing.protein100)} جم · كارب ${n(ing.carbs100)} جم · دهون ${n(ing.fat100)} جم · ألياف ${n(ing.fiber100)} جم')),
          if (ing.nutritionSource != null) Text(ctx.tr('Source: ${ing.nutritionSource}', 'المصدر: ${ing.nutritionSource}'), style: Theme.of(ctx).textTheme.bodySmall),
          if (ing.gramsPerPiece != null) Text(ctx.tr('1 piece = ${fmtNum(ing.gramsPerPiece!)} g', 'الحبة = ${fmtNum(ing.gramsPerPiece!)} جم')),
          if (ing.notes != null) Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(ing.notes!)),
          const SizedBox(height: 12),
          Text(ctx.tr('Substitutions', 'البدائل'), style: Theme.of(ctx).textTheme.titleMedium),
          if (subs.isEmpty) Text(ctx.tr('None listed', 'مفيش بدائل مسجلة')),
          for (final s in subs) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${s.fromName}  ->  ${s.toName}'), subtitle: s.note == null ? null : Text(s.note!)),
        ]);
      }),
    ),
  );
}

/// Humanized ingredient flag ("allergen:oats" -> "Oats (allergy)").
String flagLabel(BuildContext c, String f) {
  const ar = {'oats': 'شوفان', 'quinoa': 'كينوا', 'wheat bran': 'نخالة القمح', 'bulgur': 'برغل'};
  if (f.startsWith('allergen:') || f.startsWith('allergen ')) {
    final k = f.substring(9).replaceAll('_', ' ').trim().toLowerCase();
    return c.isArabic ? '${ar[k] ?? k} (حساسية)' : '${label(k)} (allergy)';
  }
  return switch (f) {
    'her_excluded' => c.tr('Excluded for her', 'مستبعد عندها'),
    'him_excluded' => c.tr('Excluded for him', 'مستبعد عنده'),
    'no_cabbage' => c.tr('Cabbage (not eaten)', 'كرنب (مش بياكلوه)'),
    _ => label(f),
  };
}
