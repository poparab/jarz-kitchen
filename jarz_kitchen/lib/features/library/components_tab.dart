import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import 'library_repository.dart';
import 'library_widgets.dart';

class ComponentsTab extends ConsumerStatefulWidget {
  const ComponentsTab({super.key});
  @override
  ConsumerState<ComponentsTab> createState() => _ComponentsTabState();
}

class _ComponentsTabState extends ConsumerState<ComponentsTab> {
  String q = '';
  String? role;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(componentsProvider);
    ref.watch(ingredientNamesArProvider); // kept alive for the component sheet, which reads it
    final all = async.value ?? const <Component>[];
    final roles = ({for (final c in all) c.role}.toList()..sort());
    final shown = all.where((c) {
      if (role != null && c.role != role) return false;
      final s = q.trim().toLowerCase();
      return s.isEmpty || '${c.name} ${c.nameAr ?? ''}'.toLowerCase().contains(s);
    }).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 4),
        child: TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search components', 'ابحث في المكونات الأساسية'), border: const OutlineInputBorder()),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsetsDirectional.symmetric(horizontal: 12), children: [
          for (final r in roles)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(label: Text(tlabel(context, r)), selected: role == r, onSelected: (v) => setState(() => role = v ? r : null)),
            ),
        ]),
      ),
      Expanded(
        child: async.isLoading
            ? const Center(child: CircularProgressIndicator())
            : shown.isEmpty
                ? Center(child: Text(context.tr('No components yet. Marinades, sauces and rubs appear here.', 'مفيش مكونات أساسية لسه. المتبلات والصوصات والتتبيلات هتظهر هنا.')))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final c = shown[i];
                      return ListTile(
                        title: Text(context.isArabic && (c.nameAr?.isNotEmpty ?? false) ? c.nameAr! : c.name),
                        subtitle: Text([tlabel(context, c.role), if (!context.isArabic && c.nameAr != null) c.nameAr!, if (c.keepsDays != null) context.tr('keeps ${c.keepsDays} d', 'تتحفظ ${c.keepsDays} يوم'), if (c.freezable) context.tr('freezable', 'تتجمد')].join(' · ')),
                        trailing: HeatIcons(c.heat),
                        onTap: () => _showComponent(context, c),
                      );
                    },
                  ),
      ),
    ]);
  }
}

void _showComponent(BuildContext context, Component c) {
  final lines = decodeList(c.ingredientsJson, IngredientLine.fromJson);
  final steps = decodeStrings(c.stepsJson);
  final namesAr = ProviderScope.containerOf(context, listen: false).read(ingredientNamesArProvider);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.all(16), children: [
        Text(ctx.isArabic && (c.nameAr?.isNotEmpty ?? false) ? c.nameAr! : c.name, style: Theme.of(ctx).textTheme.headlineSmall),
        if (!ctx.isArabic && c.nameAr != null) Text(c.nameAr!),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          Chip(label: Text(tlabel(ctx, c.role))),
          if (c.keepsDays != null) Chip(label: Text(ctx.tr('Keeps ${c.keepsDays} days', 'بتتحفظ ${c.keepsDays} يوم'))),
          if (c.freezable) Chip(label: Text(ctx.tr('Freezable', 'تتجمد'))),
          HeatIcons(c.heat),
        ]),
        const SizedBox(height: 8),
        Text(ctx.tr('Ingredients (full table)', 'المكونات (للسفرة كلها)'), style: Theme.of(ctx).textTheme.titleMedium),
        for (final l in lines) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(l.nameIn(ctx.isArabic, namesAr)), trailing: Text(lineQty(ctx, l.qty, l.unit))),
        if (steps.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(ctx.tr('Steps', 'الخطوات'), style: Theme.of(ctx).textTheme.titleMedium),
          for (var i = 0; i < steps.length; i++) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: CircleAvatar(radius: 12, child: Text('${i + 1}')), title: Text(steps[i])),
        ],
        if (c.notes != null) Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(c.notes!)),
      ]),
    ),
  );
}
