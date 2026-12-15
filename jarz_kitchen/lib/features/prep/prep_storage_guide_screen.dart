// In-app Prep & Storage Guide (/prep-guide):
// 1) Vegetable & herb cleaning, cutting, and fridge/freezer storage rules (Fri & Tue)
// 2) Batch marinade playbook (dry rubs, frozen cubes, <=4 d garlic-oil rule, at-thaw acid, TTC thaw limits)
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'prep_storage_guide_data.dart';

class PrepStorageGuideScreen extends StatefulWidget {
  const PrepStorageGuideScreen({super.key});

  @override
  State<PrepStorageGuideScreen> createState() => _PrepStorageGuideScreenState();
}

class _PrepStorageGuideScreenState extends State<PrepStorageGuideScreen> {
  int _tab = 0; // 0: Vegetables & herbs, 1: Marinades & safety
  PrepGuideSession? _sessionFilter;
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final items = filterProduceGuide(session: _sessionFilter, query: _query);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Prep & storage guide', 'دليل التحضير والتخزين')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/kitchen')),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 840;
          final hPad = wide ? AppSpace.xl : AppSpace.m;

          return ListView(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: AppSpace.m),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<int>(
                        segments: [
                          ButtonSegment<int>(
                            value: 0,
                            icon: const Icon(Icons.eco_outlined),
                            label: Text(context.tr('Vegetables & herbs', 'خضار وأعشاب')),
                          ),
                          ButtonSegment<int>(
                            value: 1,
                            icon: const Icon(Icons.science_outlined),
                            label: Text(context.tr('Marinades & safety', 'تتبيلات وأمان')),
                          ),
                        ],
                        selected: {_tab},
                        onSelectionChanged: (s) => setState(() => _tab = s.first),
                      ),
                      const SizedBox(height: AppSpace.m),
                      if (_tab == 0) ...[
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: context.tr('Search vegetables, herbs, garlic...', 'ابحث عن خضار، أعشاب، ثوم...'),
                            border: const OutlineInputBorder(),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.s),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ChoiceChip(
                                selected: _sessionFilter == null,
                                label: Text(context.tr('All (${produceStorageGuide.length})', 'الكل (${produceStorageGuide.length})')),
                                onSelected: (_) => setState(() => _sessionFilter = null),
                              ),
                              const SizedBox(width: AppSpace.s),
                              for (final s in PrepGuideSession.values) ...[
                                ChoiceChip(
                                  selected: _sessionFilter == s,
                                  label: Text(s.label(ar)),
                                  onSelected: (_) => setState(() => _sessionFilter = _sessionFilter == s ? null : s),
                                ),
                                const SizedBox(width: AppSpace.s),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpace.m),
                        if (items.isEmpty)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpace.l),
                              child: Text(
                                context.tr('No matching items.', 'مفيش نتائج مطابقة.'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        else
                          _GridOrColumn(
                            wide: wide,
                            children: [for (final item in items) _ProduceCard(item: item)],
                          ),
                      ] else ...[
                        _GridOrColumn(
                          wide: wide,
                          children: [for (final m in marinadePlaybook) _PlaybookCard(item: m)],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GridOrColumn extends StatelessWidget {
  final bool wide;
  final List<Widget> children;

  const _GridOrColumn({required this.wide, required this.children});

  @override
  Widget build(BuildContext context) {
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children) ...[
            child,
            const SizedBox(height: AppSpace.s),
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = (constraints.maxWidth - AppSpace.m) / 2;
        return Wrap(
          spacing: AppSpace.m,
          runSpacing: AppSpace.m,
          children: [
            for (final child in children) SizedBox(width: w.floorToDouble(), child: child),
          ],
        );
      },
    );
  }
}

class _ProduceCard extends StatelessWidget {
  final ProduceStorageItem item;

  const _ProduceCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final cutBadgeColor = item.cutAhead ? AppColors.herb : AppColors.saffron;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.name(ar),
                    style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(item.session.label(ar)),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: cutBadgeColor.withValues(alpha: 0.14),
                  label: Text(
                    item.cutAhead
                        ? context.tr('Cut ahead', 'يتقطع مسبقاً')
                        : context.tr('Keep whole', 'يفضل سليم'),
                    style: TextStyle(color: cutBadgeColor, fontWeight: FontWeight.w600),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(item.shelf(ar)),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s),
            _DetailRow(
              icon: Icons.water_drop_outlined,
              label: context.tr('Wash & dry', 'الغسل والتجفيف'),
              value: item.washDry(ar),
              color: cs.primary,
            ),
            const SizedBox(height: AppSpace.xs),
            _DetailRow(
              icon: Icons.content_cut_outlined,
              label: context.tr('Cutting', 'التقطيع'),
              value: item.cutRule(ar),
              color: cs.secondary,
            ),
            const SizedBox(height: AppSpace.xs),
            _DetailRow(
              icon: Icons.inventory_2_outlined,
              label: context.tr('Storage', 'التخزين'),
              value: item.container(ar),
              color: AppColors.herb,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaybookCard extends StatelessWidget {
  final MarinadePlaybookItem item;

  const _PlaybookCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final icon = switch (item.location) {
      'freezer' => Icons.ac_unit_rounded,
      'fridge' => Icons.kitchen_outlined,
      _ => Icons.inventory_2_outlined,
    };
    final accent = switch (item.location) {
      'freezer' => AppColors.him,
      'fridge' => AppColors.saffron,
      _ => AppColors.herb,
    };
    final warning = item.warning(ar);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: accent),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: Text(
                    item.title(ar),
                    style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Chip(
              visualDensity: VisualDensity.compact,
              backgroundColor: accent.withValues(alpha: 0.14),
              label: Text(item.shelf(ar), style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: AppSpace.s),
            Text(item.summary(ar), style: tt.bodyMedium),
            const SizedBox(height: AppSpace.s),
            Text(
              '${context.tr('Examples', 'أمثلة')}: ${item.examples(ar)}',
              style: tt.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            if (warning != null && warning.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s),
              Container(
                padding: const EdgeInsets.all(AppSpace.s),
                decoration: BoxDecoration(
                  color: AppColors.chili.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.chili, size: 20),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: Text(
                        warning,
                        style: tt.bodySmall?.copyWith(color: AppColors.chili, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: tt.bodyMedium,
              children: [
                TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
