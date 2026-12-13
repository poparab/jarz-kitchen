import '../../core/nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import 'components_tab.dart';
import 'ingredients_tab.dart';
import 'library_repository.dart';
import 'library_widgets.dart';

class DishFilterNotifier extends Notifier<DishFilter> {
  @override
  DishFilter build() => const DishFilter();
  void set(DishFilter f) => state = f;
}

final dishFilterProvider = NotifierProvider<DishFilterNotifier, DishFilter>(DishFilterNotifier.new);

/// Dishes after applying the current filter.
final filteredDishesProvider = Provider<List<Dish>>((ref) {
  final dishes = ref.watch(dishesProvider).value ?? const <Dish>[];
  return applyDishFilter(dishes, ref.watch(dishFilterProvider),
      ratings: ref.watch(avgRatingProvider), lastCooked: ref.watch(lastCookedProvider).value ?? const {});
});

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: deepLinkBack(context, '/kitchen'),
          title: Text(context.tr('Library', 'المكتبة')),
          bottom: TabBar(tabs: [Tab(text: context.tr('Dishes', 'الأطباق')), Tab(text: context.tr('Components', 'المكونات الأساسية')), Tab(text: context.tr('Ingredients', 'المكونات'))]),
        ),
        body: const TabBarView(children: [_DishesTab(), ComponentsTab(), IngredientsTab()]),
      ),
    );
  }
}

class _DishesTab extends ConsumerWidget {
  const _DishesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(dishFilterProvider);
    final all = ref.watch(dishesProvider);
    final shown = ref.watch(filteredDishesProvider);
    final ratings = ref.watch(avgRatingProvider);
    final notifier = ref.read(dishFilterProvider.notifier);
    final dishes = all.value ?? const <Dish>[];
    final traditions = ({for (final d in dishes) if (d.tradition != null && d.tradition!.isNotEmpty) d.tradition!}.toList()..sort());

    Widget menu<T>(String title, T? value, List<T> options, String Function(T) show, void Function(T?) set) {
      return PopupMenuButton<int>(
        tooltip: title,
        onSelected: (i) => set(i < 0 ? null : options[i]),
        itemBuilder: (_) => [
          PopupMenuItem(value: -1, child: Text(context.tr('Any ${title.toLowerCase()}', 'أي $title'))),
          for (var i = 0; i < options.length; i++) PopupMenuItem(value: i, child: Text(show(options[i]))),
        ],
        child: Chip(
          label: Text(value == null ? title : '$title: ${show(value as T)}'),
          backgroundColor: value == null ? null : Theme.of(context).colorScheme.primaryContainer,
        ),
      );
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/library/edit/new'),
        icon: const Icon(Icons.add),
        label: Text(context.tr('New dish', 'طبق جديد')),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 4),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search dishes', 'ابحث في الأطباق'), border: const OutlineInputBorder()),
            onChanged: (v) => notifier.set(filter.copyWith(query: v)),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsetsDirectional.symmetric(horizontal: 12), children: [
            for (final w in [
              menu<String>(context.tr('Meal', 'الوجبة'), filter.mealType, mealTypes, (s) => tlabel(context, s), (v) => notifier.set(filter.copyWith(mealType: v))),
              menu<String>(context.tr('Protein', 'البروتين'), filter.protein, proteinTypes, (s) => tlabel(context, s), (v) => notifier.set(filter.copyWith(protein: v))),
              menu<String>(context.tr('Tradition', 'المطبخ'), filter.tradition, traditions, (s) => s, (v) => notifier.set(filter.copyWith(tradition: v))),
              menu<int>(context.tr('Heat', 'الحرارة'), filter.heat, const [0, 1, 2, 3], (h) => h == 0 ? context.tr('Mild', 'خفيف') : context.tr('Heat $h', 'حار $h'), (v) => notifier.set(filter.copyWith(heat: v))),
              menu<String>(context.tr('Difficulty', 'الصعوبة'), filter.difficulty, difficulties, (s) => tlabel(context, s), (v) => notifier.set(filter.copyWith(difficulty: v))),
              menu<String>(context.tr('Status', 'الحالة'), filter.status, dishStatuses, (s) => tlabel(context, s), (v) => notifier.set(filter.copyWith(status: v))),
              menu<int>(context.tr('Max active', 'أقصى وقت شغل'), filter.maxActiveMin, const [15, 20, 30, 45], (m) => context.tr('$m min', '$m دقيقة'), (v) => notifier.set(filter.copyWith(maxActiveMin: v))),
              menu<DishSort>(context.tr('Sort', 'الترتيب'), filter.sort, DishSort.values, (s) => context.tr(label(s.name), const {'name': 'الاسم', 'rating': 'التقييم', 'recent': 'الأحدث'}[s.name] ?? label(s.name)), (v) => notifier.set(filter.copyWith(sort: v ?? DishSort.name))),
            ])
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Center(child: w)),
            if (filter.hasFilters)
              TextButton(onPressed: () => notifier.set(DishFilter(query: filter.query, sort: filter.sort)), child: Text(context.tr('Clear filters', 'امسح الفلاتر'))),
          ]),
        ),
        Expanded(
          child: all.isLoading
              ? const Center(child: CircularProgressIndicator())
              : shown.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(dishes.isEmpty ? context.tr('No dishes yet', 'مفيش أطباق لسه') : context.tr('No dish matches these filters', 'مفيش طبق مطابق للفلاتر دي')),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () => dishes.isEmpty ? context.push('/library/edit/new') : notifier.set(const DishFilter()),
                          child: Text(dishes.isEmpty ? context.tr('Add a dish', 'ضيف طبق') : context.tr('Clear filters', 'امسح الفلاتر')),
                        ),
                      ]),
                    )
                  : LayoutBuilder(builder: (context, c) {
                      final cols = c.maxWidth >= 1200 ? 3 : (c.maxWidth >= 840 ? 2 : 1);
                      return GridView.builder(
                        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 88),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisExtent: 208, crossAxisSpacing: 8, mainAxisSpacing: 4),
                        itemCount: shown.length,
                        itemBuilder: (_, i) {
                          final d = shown[i];
                          return DishCard(dish: d, avgStars: ratings[d.id], onTap: () => context.push('/library/dish/${d.id}'));
                        },
                      );
                    }),
        ),
      ]),
    );
  }
}

/// Re-exported so other screens can decode quickly.
List<IngredientLine> dishLines(Dish d) => decodeList(d.ingredientsJson, IngredientLine.fromJson);
