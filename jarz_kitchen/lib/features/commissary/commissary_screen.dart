import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/clock.dart';
import '../../core/db/database.dart' show Dish, Component, Ingredient, PantryStock;
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../library/library_repository.dart' show componentsProvider, dishesProvider, ingredientNamesArProvider;
import '../prep/method_view.dart';
import '../shop/shop_format.dart' show formatQty, shopLabelsAr, shopLabelsEn;
import '../shop/shop_repository.dart' show pantryStocksProvider, shopIngredientsProvider;
import 'commissary_logic.dart';
import 'commissary_month_card.dart';
import 'commissary_repository.dart';

enum _CommissaryView { planAndPack, shoppingList }

class CommissaryScreen extends ConsumerStatefulWidget {
  const CommissaryScreen({super.key});

  @override
  ConsumerState<CommissaryScreen> createState() => _CommissaryScreenState();
}

class _CommissaryScreenState extends ConsumerState<CommissaryScreen> {
  CommissaryWave _wave = CommissaryWave.redMeat;
  _CommissaryView _view = _CommissaryView.planAndPack;
  bool? _shareArabicOverride;
  final Set<String> _packing = <String>{};

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _setDishCount(String dishId, int next) async {
    final sel = ref.read(commissaryWaveSelectionProvider(_wave)).value ?? const WaveSelection();
    final updated = Map<String, int>.from(sel.dishes);
    if (next <= 0) {
      updated.remove(dishId);
    } else {
      updated[dishId] = next;
    }
    await ref.read(commissaryRepoProvider).saveWaveSelection(_wave, sel.copyWith(dishes: updated));
  }

  Future<void> _setComponentCount(String compId, int next) async {
    final sel = ref.read(commissaryWaveSelectionProvider(_wave)).value ?? const WaveSelection();
    final updated = Map<String, int>.from(sel.components);
    if (next <= 0) {
      updated.remove(compId);
    } else {
      updated[compId] = next;
    }
    await ref.read(commissaryRepoProvider).saveWaveSelection(_wave, sel.copyWith(components: updated));
  }

  Future<void> _clearWave() async {
    await ref.read(commissaryRepoProvider).saveWaveSelection(_wave, const WaveSelection());
  }

  Future<void> _packDish(Dish d) async {
    if (_packing.contains(d.id)) return;
    setState(() => _packing.add(d.id));
    try {
      final today = ref.read(todayProvider);
      await ref.read(commissaryRepoProvider).packDishBag(d, packedOn: today);
      if (!mounted) return;
      final name = context.isArabic && (d.nameAr ?? '').isNotEmpty ? d.nameAr! : d.name;
      _snack(context.tr('Packed 1 bag of $name to freezer', 'تم تعبئة كيس $name في الفريزر'));
    } finally {
      if (mounted) setState(() => _packing.remove(d.id));
    }
  }

  Future<void> _packComponent(Component c, int plannedCount) async {
    if (_packing.contains(c.id)) return;
    setState(() => _packing.add(c.id));
    try {
      final count = math.max(1, plannedCount);
      final today = ref.read(todayProvider);
      await ref.read(commissaryRepoProvider).packComponentBatch(c, batches: count, madeOn: today);
      if (!mounted) return;
      final name = context.isArabic && (c.nameAr ?? '').isNotEmpty ? c.nameAr! : c.name;
      final loc = c.freezable ? context.tr('freezer', 'الفريزر') : context.tr('fridge', 'التلاجة');
      _snack(context.tr('Packed $count batch of $name ($loc)', 'تم تعبئة $count دفعة من $name ($loc)'));
    } finally {
      if (mounted) setState(() => _packing.remove(c.id));
    }
  }

  Future<void> _shareList(String text) async {
    if (text.isEmpty) {
      _snack(context.tr('Select bags or batches first', 'اختر أكياس أو دفعات أولاً'));
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      _snack(context.tr('Sharing not available, list copied', 'المشاركة غير متاحة، تم نسخ القائمة'));
    }
  }

  Future<void> _copyList(String text) async {
    if (text.isEmpty) {
      _snack(context.tr('Select bags or batches first', 'اختر أكياس أو دفعات أولاً'));
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _snack(context.tr('Shopping list copied', 'تم نسخ قائمة التسوق'));
  }

  @override
  Widget build(BuildContext context) {
    final dishesAsync = ref.watch(dishesProvider);
    final compsAsync = ref.watch(componentsProvider);
    final ings = ref.watch(shopIngredientsProvider).value ?? const <Ingredient>[];
    final pantry = ref.watch(pantryStocksProvider).value ?? const <PantryStock>[];
    final selection = ref.watch(commissaryWaveSelectionProvider(_wave)).value ?? const WaveSelection();
    final allSelections = {
      for (final w in CommissaryWave.values) w: ref.watch(commissaryWaveSelectionProvider(w)).value ?? const WaveSelection(),
    };
    final includeSeafood = ref.watch(commissaryIncludeSeafoodProvider).value ?? true;
    final totalStock = ref.watch(dinnersStockedProvider).value ?? 0;
    final dishStock = ref.watch(commissaryStockByDishProvider).value ?? const <String, int>{};
    final compStock = ref.watch(commissaryStockByComponentProvider).value ?? const <String, ({int batches, double qtyLeft, String unit})>{};

    final ar = context.isArabic;
    final shareArabic = _shareArabicOverride ?? ar;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Monthly Commissary', 'التجهيز الشهري')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/')),
        actions: [
          IconButton(
            tooltip: context.tr('Prep & storage guide', 'دليل التحضير والتخزين'),
            icon: const Icon(Icons.eco_outlined),
            onPressed: () => context.push('/prep-guide'),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpace.m),
            child: Chip(
              avatar: const Icon(Icons.ac_unit_rounded, size: 18),
              label: Text(
                context.tr(
                  '$totalStock dinners',
                  '$totalStock عشا',
                ),
              ),
            ),
          ),
        ],
      ),
      body: (dishesAsync.isLoading || compsAsync.isLoading)
          ? const Center(child: CircularProgressIndicator())
          : (dishesAsync.hasError || compsAsync.hasError)
              ? Center(
                  child: Text(
                    context.tr('Could not load commissary data.', 'تعذر تحميل بيانات التجهيز.'),
                  ),
                )
              : Builder(builder: (context) {
                  final allDishes = dishesAsync.value ?? const <Dish>[];
                  final allComps = compsAsync.value ?? const <Component>[];
                  final dishMap = {for (final d in allDishes) d.id: d};
                  final compMap = {for (final c in allComps) c.id: c};

                  final plan = buildCommissaryPlan(
                    wave: _wave,
                    dishBagCounts: selection.dishes,
                    componentBatchCounts: selection.components,
                    dishes: dishMap,
                    components: compMap,
                    ingredients: ings,
                    pantry: pantry,
                    packedOn: ref.watch(todayProvider),
                  );

                  // Month plan + session budget across every wave's saved draft.
                  final packedOn = ref.watch(todayProvider);
                  final monthWaves = [
                    for (final w in CommissaryWave.values)
                      if (includeSeafood || w != CommissaryWave.seafood) w,
                  ];
                  final allPlans = [
                    for (final w in monthWaves)
                      w == _wave
                          ? plan
                          : buildCommissaryPlan(
                              wave: w,
                              dishBagCounts: allSelections[w]!.dishes,
                              componentBatchCounts: allSelections[w]!.components,
                              dishes: dishMap,
                              components: compMap,
                              ingredients: ings,
                              pantry: pantry,
                              packedOn: packedOn,
                            ),
                  ];
                  final plannedByDish = <String, int>{};
                  for (final w in monthWaves) {
                    final s = allSelections[w]!;
                    for (final e in s.dishes.entries) {
                      plannedByDish[e.key] = (plannedByDish[e.key] ?? 0) + e.value;
                    }
                  }
                  final month = buildMonthPlan(dishes: dishMap, stockByDish: dishStock, plannedByDish: plannedByDish, includeSeafood: includeSeafood);
                  final budget = buildSessionBudget(allPlans);

                  final waveDishes = [
                    for (final d in allDishes)
                      if (dishMatchesWave(d, _wave)) d,
                  ]..sort((a, b) {
                      final na = (ar && (a.nameAr ?? '').isNotEmpty) ? a.nameAr! : a.name;
                      final nb = (ar && (b.nameAr ?? '').isNotEmpty) ? b.nameAr! : b.name;
                      return na.toLowerCase().compareTo(nb.toLowerCase());
                    });

                  final waveComps = [
                    for (final c in allComps)
                      if (componentMatchesWave(c, _wave)) c,
                  ]..sort((a, b) {
                      final na = (ar && (a.nameAr ?? '').isNotEmpty) ? a.nameAr! : a.name;
                      final nb = (ar && (b.nameAr ?? '').isNotEmpty) ? b.nameAr! : b.name;
                      return na.toLowerCase().compareTo(nb.toLowerCase());
                    });

                  return LayoutBuilder(builder: (context, constraints) {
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
                                MonthPlanCard(
                                  month: month,
                                  budget: budget,
                                  split: proposeSessionSplit(allPlans),
                                  onIncludeSeafood: (v) {
                                    if (!v && _wave == CommissaryWave.seafood) setState(() => _wave = CommissaryWave.redMeat);
                                    ref.read(commissaryRepoProvider).setIncludeSeafood(v);
                                  },
                                ),
                                const SizedBox(height: AppSpace.m),

                                // Wave chips
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (final w in monthWaves) ...[
                                        ChoiceChip(
                                          selected: _wave == w,
                                          label: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                            child: Text(w.label(ar)),
                                          ),
                                          onSelected: (_) => setState(() => _wave = w),
                                        ),
                                        const SizedBox(width: AppSpace.s),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpace.m),

                                // Summary card + View toggle
                                _WaveSummaryCard(
                                  wave: _wave,
                                  plan: plan,
                                  view: _view,
                                  onViewChanged: (v) => setState(() => _view = v),
                                  onClear: (plan.totalBags > 0 || plan.totalComponentBatches > 0) ? _clearWave : null,
                                ),
                                const SizedBox(height: AppSpace.m),

                                // Collapsible guide
                                const _BatchingAndStorageGuideCard(),
                                const SizedBox(height: AppSpace.m),

                                if (_view == _CommissaryView.planAndPack)
                                  _PlanAndPackSection(
                                    wave: _wave,
                                    wide: wide,
                                    dishes: waveDishes,
                                    components: waveComps,
                                    dishCounts: selection.dishes,
                                    compCounts: selection.components,
                                    dishStock: dishStock,
                                    compStock: compStock,
                                    packingIds: _packing,
                                    onDishCount: _setDishCount,
                                    onCompCount: _setComponentCount,
                                    onPackDish: _packDish,
                                    onPackComp: _packComponent,
                                    namesAr: ref.watch(ingredientNamesArProvider),
                                  )
                                else
                                  _WaveShoppingListSection(
                                    plan: plan,
                                    shareArabic: shareArabic,
                                    onToggleShareLang: (v) => setState(() => _shareArabicOverride = v),
                                    onShare: () => _shareList(formatCommissaryShopText(plan, arabic: shareArabic)),
                                    onCopy: () => _copyList(formatCommissaryShopText(plan, arabic: shareArabic)),
                                    onSwitchToPlan: () => setState(() => _view = _CommissaryView.planAndPack),
                                  ),

                                const SizedBox(height: AppSpace.xl),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  });
                }),
    );
  }
}

class _WaveSummaryCard extends StatelessWidget {
  final CommissaryWave wave;
  final CommissaryPlan plan;
  final _CommissaryView view;
  final ValueChanged<_CommissaryView> onViewChanged;
  final VoidCallback? onClear;

  const _WaveSummaryCard({
    required this.wave,
    required this.plan,
    required this.view,
    required this.onViewChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final totalUnits = wave == CommissaryWave.basesAndButters ? plan.totalComponentBatches : plan.totalBags;
    final unitLabel = wave == CommissaryWave.basesAndButters
        ? context.tr(totalUnits == 1 ? 'batch planned' : 'batches planned', totalUnits == 1 ? 'دفعة مخططة' : 'دفعات مخططة')
        : context.tr(totalUnits == 1 ? 'bag planned' : 'bags planned', totalUnits == 1 ? 'كيس مخطط' : 'أكياس مخططة');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(wave.label(ar), style: tt.titleLarge),
                      const SizedBox(height: AppSpace.xs),
                      Text(wave.subtitle(ar), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (onClear != null)
                  TextButton.icon(
                    onPressed: onClear,
                    icon: const Icon(Icons.clear_all_rounded),
                    label: Text(context.tr('Clear', 'مسح')),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            Wrap(
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              children: [
                _StatPill(
                  icon: Icons.inventory_2_outlined,
                  label: '${fmtInt(context, totalUnits)} $unitLabel',
                  color: totalUnits > 0 ? AppColors.ember : cs.onSurfaceVariant,
                ),
                if (plan.totalActiveMin > 0)
                  _StatPill(
                    icon: Icons.timer_outlined,
                    label: context.tr(
                      '~${fmtInt(context, plan.totalActiveMin)} min active',
                      '~${fmtInt(context, plan.totalActiveMin)} د شغل يدوي',
                    ),
                    color: AppColors.him,
                  ),
                if (plan.totalPassiveMin > 0)
                  _StatPill(
                    icon: Icons.hourglass_bottom_rounded,
                    label: context.tr(
                      '+${fmtInt(context, plan.totalPassiveMin)} min passive',
                      '+${fmtInt(context, plan.totalPassiveMin)} د انتظار',
                    ),
                    color: cs.onSurfaceVariant,
                  ),
                if (plan.atThawChecklist.isNotEmpty)
                  _StatPill(
                    icon: Icons.science_outlined,
                    label: context.tr(
                      '${plan.atThawChecklist.length} at-thaw acid',
                      '${plan.atThawChecklist.length} حمضيات وقت الفك',
                    ),
                    color: AppColors.saffron,
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            SegmentedButton<_CommissaryView>(
              selected: {view},
              onSelectionChanged: (s) => onViewChanged(s.first),
              segments: [
                ButtonSegment(
                  value: _CommissaryView.planAndPack,
                  icon: const Icon(Icons.kitchen_rounded),
                  label: Text(context.tr('Plan & Pack', 'الخطة والتعبئة')),
                ),
                ButtonSegment(
                  value: _CommissaryView.shoppingList,
                  icon: const Icon(Icons.shopping_basket_rounded),
                  label: Text(
                    context.tr(
                      'Wave Shopping List (${plan.needs.length})',
                      'قائمة تسوق الموجة (${plan.needs.length})',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatPill({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _BatchingAndStorageGuideCard extends StatelessWidget {
  const _BatchingAndStorageGuideCard();

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.menu_book_outlined, color: AppColors.herb),
        title: Text(
          context.tr('Marinade Batching & Veg Storage Guide', 'دليل تتبيل الدفعات وحفظ الخضار'),
          style: tt.titleMedium,
        ),
        subtitle: Text(
          context.tr('Dry rubs, acid hold-back, garlic/oil 4-day rule & herb prep', 'البهارات الجافة، سيب الحمضيات، قاعدة الـ 4 أيام للثوم، وحفظ الأعشاب'),
          style: tt.bodySmall,
        ),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, 0, AppSpace.m, AppSpace.m),
        children: [
          const Divider(),
          const SizedBox(height: AppSpace.s),
          Text(
            context.tr('Marinade Batching Rules', 'قواعد تجهيز التتبيلات'),
            style: tt.titleSmall?.copyWith(color: AppColors.ember),
          ),
          const SizedBox(height: AppSpace.xs),
          _GuideBullet(
            title: context.tr('Dry rubs (60 days · Pantry)', 'البهارات الجافة (60 يوم · الدولاب)'),
            detail: context.tr(
              'Mix in bulk and store airtight away from heat. Dust directly onto proteins when bagging.',
              'اخلطها بكميات كبيرة في برطمان محكم بعيد عن الحرارة، ورشها على البروتين وقت التعبئة.',
            ),
          ),
          _GuideBullet(
            title: context.tr('Freezable oil/spice marinades (60–90 days · Freezer)', 'تتبيلات الزيت والتوابل (60–90 يوم · الفريزر)'),
            detail: context.tr(
              'Batch flat or in ice-cube trays. Always hold back lemon, lime, and vinegar and add at thaw.',
              'جمّدها مسطحة أو في مكعبات ثلج. سيب الليمون والخل لوقت الفك دايماً.',
            ),
          ),
          _GuideBullet(
            title: context.tr('Fresh/garlic-in-oil pastes (max 4 days · Fridge ≤4 °C)', 'خلطات الثوم والزيت الطازجة (4 أيام كحد أقصى · التلاجة ≤4 °م)'),
            detail: context.tr(
              'Make 1–2 days before buying day, or freeze flat immediately.',
              'تتعمل قبل الشراء بـ 1–2 يوم أو تتجمد فوراً.',
            ),
          ),
          const SizedBox(height: AppSpace.s),
          Text(
            context.tr('Veg, Herb & Citrus Storage', 'حفظ الخضار والأعشاب والليمون'),
            style: tt.titleSmall?.copyWith(color: AppColors.herb),
          ),
          const SizedBox(height: AppSpace.xs),
          for (final g in commissaryVegStorageGuide)
            _GuideBullet(
              title: ar ? g.titleAr : g.titleEn,
              detail: ar ? g.detailAr : g.detailEn,
            ),
          Text(
            context.tr(
              'TTC food safety: keep raw seafood ≤1 day in fridge (freeze immediately if not cooking tomorrow).',
              'أمان الحمل: المأكولات البحرية النية تعيش يوم واحد فقط في التلاجة (جمّدها فوراً لو مش هتتطبخ بكرة).',
            ),
            style: tt.bodySmall?.copyWith(color: cs.error, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.s),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/prep-guide'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.eco_outlined),
              label: Text(
                context.tr('Open full Prep & Storage Guide', 'افتح دليل التحضير والتخزين الكامل'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideBullet extends StatelessWidget {
  final String title;
  final String detail;
  const _GuideBullet({required this.title, required this.detail});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: tt.labelLarge),
          const SizedBox(height: 2),
          Text(detail, style: tt.bodyMedium),
        ],
      ),
    );
  }
}

class _PlanAndPackSection extends StatelessWidget {
  final CommissaryWave wave;
  final bool wide;
  final List<Dish> dishes;
  final List<Component> components;
  final Map<String, int> dishCounts;
  final Map<String, int> compCounts;
  final Map<String, int> dishStock;
  final Map<String, ({int batches, double qtyLeft, String unit})> compStock;
  final Set<String> packingIds;
  final Future<void> Function(String id, int next) onDishCount;
  final Future<void> Function(String id, int next) onCompCount;
  final Future<void> Function(Dish d) onPackDish;
  final Future<void> Function(Component c, int plannedCount) onPackComp;
  final Map<String, String> namesAr;

  const _PlanAndPackSection({
    required this.wave,
    required this.wide,
    required this.dishes,
    required this.components,
    required this.dishCounts,
    required this.compCounts,
    required this.dishStock,
    required this.compStock,
    required this.packingIds,
    required this.onDishCount,
    required this.onCompCount,
    required this.onPackDish,
    required this.onPackComp,
    this.namesAr = const {},
  });

  @override
  Widget build(BuildContext context) {
    final isBases = wave == CommissaryWave.basesAndButters;
    final cards = isBases
        ? [
            for (final c in components)
              _ComponentCard(
                component: c,
                plannedCount: compCounts[c.id] ?? 0,
                stock: compStock[c.id],
                packing: packingIds.contains(c.id),
                onChanged: (v) => onCompCount(c.id, v),
                onPack: () => onPackComp(c, compCounts[c.id] ?? 0),
              ),
          ]
        : [
            for (final d in dishes)
              _DishCard(
                dish: d,
                plannedCount: dishCounts[d.id] ?? 0,
                stockCount: dishStock[d.id] ?? 0,
                packing: packingIds.contains(d.id),
                onChanged: (v) => onDishCount(d.id, v),
                onPack: () => onPackDish(d),
                namesAr: namesAr,
              ),
          ];

    if (cards.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Text(
            context.tr('No items found for this wave yet.', 'مفيش عناصر للموجة دي لسه.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final card in cards) ...[
            card,
            const SizedBox(height: AppSpace.s),
          ],
        ],
      );
    }

    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - AppSpace.m) / 2;
      return Wrap(
        spacing: AppSpace.m,
        runSpacing: AppSpace.m,
        children: [
          for (final card in cards) SizedBox(width: w.floorToDouble(), child: card),
        ],
      );
    });
  }
}

class _DishCard extends StatelessWidget {
  final Dish dish;
  final int plannedCount;
  final int stockCount;
  final bool packing;
  final ValueChanged<int> onChanged;
  final VoidCallback onPack;
  final Map<String, String> namesAr;

  const _DishCard({
    required this.dish,
    required this.plannedCount,
    required this.stockCount,
    required this.packing,
    required this.onChanged,
    required this.onPack,
    this.namesAr = const {},
  });

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final method = tasksWithSteps(decodeList(dish.prepTasksJson, PrepTask.fromJson));
    final name = ar && (dish.nameAr ?? '').isNotEmpty ? dish.nameAr! : dish.name;
    final svc = ServiceCard.parse(dish.serviceJson);
    final split = ar && (svc.splitNoteAr ?? '').isNotEmpty ? svc.splitNoteAr : dish.splitNote;
    final fz = FreezerInfo.parse(dish.freezerJson);
    final atThaw = ar && (fz.labelNoteAr ?? '').isNotEmpty ? fz.labelNoteAr : fz.labelNote;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: tt.titleMedium),
                      if (split != null && split.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(split, style: tt.bodySmall),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                _StockBadge(
                  count: stockCount,
                  label: context.tr('$stockCount in freezer', '$stockCount في الفريزر'),
                ),
              ],
            ),
            if (fz.acidAtThaw || (atThaw != null && atThaw.isNotEmpty)) ...[
              const SizedBox(height: AppSpace.s),
              Row(
                children: [
                  const Icon(Icons.science_outlined, size: 16, color: AppColors.saffron),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      atThaw ?? context.tr('Add acid at thaw (do not freeze)', 'أضف الحمضيات وقت الفك (لا تُجمّد)'),
                      style: tt.bodySmall?.copyWith(color: cs.onSurface),
                    ),
                  ),
                ],
              ),
            ],
            if (method.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: MethodButton(
                  onPressed: () => showMethodSheet(
                    context,
                    title: name,
                    tasks: method,
                    lines: decodeList(dish.ingredientsJson, IngredientLine.fromJson),
                    namesAr: namesAr,
                    meals: math.max(1, plannedCount),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpace.m),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              children: [
                _CountStepper(
                  value: plannedCount,
                  onChanged: onChanged,
                  unitLabel: context.tr(plannedCount == 1 ? 'bag' : 'bags', plannedCount == 1 ? 'كيس' : 'أكياس'),
                ),
                FilledButton.tonalIcon(
                  onPressed: packing ? null : onPack,
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: packing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.ac_unit_rounded, size: 18),
                  label: Text(context.tr('Pack 1 bag to freezer', 'تعبئة كيس للفريزر')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComponentCard extends StatelessWidget {
  final Component component;
  final int plannedCount;
  final ({int batches, double qtyLeft, String unit})? stock;
  final bool packing;
  final ValueChanged<int> onChanged;
  final VoidCallback onPack;

  const _ComponentCard({
    required this.component,
    required this.plannedCount,
    required this.stock,
    required this.packing,
    required this.onChanged,
    required this.onPack,
  });

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final name = ar && (component.nameAr ?? '').isNotEmpty ? component.nameAr! : component.name;
    final info = classifyMarinadeBatching(component);
    final yieldStr = component.yieldQty != null
        ? fmtQty(context, component.yieldQty!, component.yieldUnit ?? 'g')
        : null;
    final stockCount = stock?.batches ?? 0;
    final stockText = stock == null
        ? context.tr('0 in stock', '0 في المخزون')
        : context.tr(
            '${stock!.batches} · ${fmtQty(context, stock!.qtyLeft, stock!.unit)}',
            '${stock!.batches} · ${fmtQty(context, stock!.qtyLeft, stock!.unit)}',
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: tt.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        [
                          component.role.toUpperCase(),
                          if (yieldStr != null) yieldStr,
                        ].join(' · '),
                        style: tt.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                _StockBadge(count: stockCount, label: stockText),
              ],
            ),
            const SizedBox(height: AppSpace.s),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ar ? info.titleAr : info.titleEn, style: tt.labelMedium?.copyWith(color: AppColors.ember)),
                  const SizedBox(height: 2),
                  Text(ar ? info.guidanceAr : info.guidanceEn, style: tt.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.m),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              children: [
                _CountStepper(
                  value: plannedCount,
                  onChanged: onChanged,
                  unitLabel: context.tr(plannedCount == 1 ? 'batch' : 'batches', plannedCount == 1 ? 'دفعة' : 'دفعات'),
                ),
                FilledButton.tonalIcon(
                  onPressed: packing ? null : onPack,
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: packing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(component.freezable ? Icons.ac_unit_rounded : Icons.kitchen_outlined, size: 18),
                  label: Text(
                    plannedCount > 1
                        ? context.tr('Pack $plannedCount batches', 'تعبئة $plannedCount دفعات')
                        : context.tr('Pack batch', 'تعبئة دفعة'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  final int count;
  final String label;

  const _StockBadge({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final color = active ? AppColors.herb : Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: active ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    );
  }
}

class _CountStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final String unitLabel;

  const _CountStepper({
    required this.value,
    required this.onChanged,
    required this.unitLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: context.tr('Decrease', 'إنقاص'),
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.remove),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
          child: Text('${fmtInt(context, value)} $unitLabel', style: tt.titleSmall),
        ),
        IconButton.outlined(
          tooltip: context.tr('Increase', 'زيادة'),
          onPressed: () => onChanged(value + 1),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _WaveShoppingListSection extends StatelessWidget {
  final CommissaryPlan plan;
  final bool shareArabic;
  final ValueChanged<bool> onToggleShareLang;
  final VoidCallback onShare;
  final VoidCallback onCopy;
  final VoidCallback onSwitchToPlan;

  const _WaveShoppingListSection({
    required this.plan,
    required this.shareArabic,
    required this.onToggleShareLang,
    required this.onShare,
    required this.onCopy,
    required this.onSwitchToPlan,
  });

  @override
  Widget build(BuildContext context) {
    final ar = context.isArabic;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    if (plan.needs.isEmpty && plan.atThawChecklist.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
            children: [
              const Icon(Icons.shopping_basket_outlined, size: 42),
              const SizedBox(height: AppSpace.s),
              Text(
                context.tr(
                  'No bags or batches selected for this wave yet.',
                  'مفيش أكياس أو دفعات متختارة للموجة دي لسه.',
                ),
                style: tt.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.m),
              FilledButton.icon(
                onPressed: onSwitchToPlan,
                icon: const Icon(Icons.add_circle_outline),
                label: Text(context.tr('Pick dishes in Plan & Pack', 'اختر أكلات في الخطة والتعبئة')),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.m),
            child: Wrap(
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  selected: shareArabic,
                  label: Text(
                    shareArabic
                        ? context.tr('Share text: Arabic', 'نص المشاركة: عربي')
                        : context.tr('Share text: English', 'نص المشاركة: إنجليزي'),
                  ),
                  avatar: const Icon(Icons.translate_rounded, size: 18),
                  onSelected: onToggleShareLang,
                ),
                FilledButton.icon(
                  onPressed: onShare,
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.ios_share),
                  label: Text(context.tr('Share', 'مشاركة')),
                ),
                OutlinedButton.icon(
                  onPressed: onCopy,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(context.tr('Copy list', 'نسخ القائمة')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.m),
        for (final entry in plan.byShop.entries) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ar ? (shopLabelsAr[entry.key] ?? entry.key) : (shopLabelsEn[entry.key] ?? entry.key),
                    style: tt.titleMedium?.copyWith(color: AppColors.ember),
                  ),
                  const SizedBox(height: AppSpace.s),
                  const Divider(),
                  for (final n in entry.value)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(n.nameFor(ar), style: tt.bodyLarge),
                      trailing: Text(
                        formatQty(n.qty, n.unit, arabic: ar),
                        style: tt.titleSmall?.copyWith(color: cs.primary),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s),
        ],
        if (plan.atThawChecklist.isNotEmpty)
          Card(
            color: AppColors.saffron.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.science_outlined, color: AppColors.saffron),
                      const SizedBox(width: AppSpace.s),
                      Expanded(
                        child: Text(
                          context.tr('Add at thaw (do not freeze with meat)', 'يُضاف وقت الفك (لا يُجمّد مع اللحمة)'),
                          style: tt.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s),
                  for (final l in plan.atThawChecklist)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(l.nameIn(ar), style: tt.bodyMedium)),
                          Text(formatQty(l.qty, l.unit, arabic: ar), style: tt.titleSmall),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
