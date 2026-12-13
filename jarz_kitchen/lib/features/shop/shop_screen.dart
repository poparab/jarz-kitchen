import '../../core/nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../planner/swipe/swipe_repository.dart' show swipeRepositoryProvider;
import 'shop_aisles.dart';
import 'shop_format.dart';
import 'shop_repository.dart';
import 'shopping_generator.dart';
import '../../core/providers.dart' show addDays;

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  @override
  void initState() {
    super.initState();
    // Share text defaults to Arabic when the app language is Arabic.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.isArabic && !ref.read(shopUiProvider).arabic) {
        ref.read(shopUiProvider.notifier).setArabic(true);
      }
      // a plan edited since the list was built is picked up on opening, too
      if (mounted) _autoRegenerate(onlyIfPlanChanged: true);
    });
  }

  CategoryLookup _lookup = CategoryLookup(const []);

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Map<String, String> _namesAr() {
    final ings = ref.watch(shopIngredientsProvider).value ?? const <Ingredient>[];
    return {
      for (final i in ings)
        if (i.nameAr != null && i.nameAr!.isNotEmpty) ...{i.id: i.nameAr!, 'n:${normName(i.nameEn)}': i.nameAr!},
    };
  }

  final _autoGuard = OnceGuard();

  /// R6-P3: the plan changed while the list is open (or was changed before it was opened): bring the list in line.
  /// Only a week that already has a list is touched; the result is said once in a snackbar.
  Future<void> _autoRegenerate({bool onlyIfPlanChanged = false}) => _autoGuard.run(() async {
        final week = ref.read(shopWeekProvider);
        final repo = ref.read(shopRepositoryProvider);
        final items = await repo.watchItems(week).first;
        if (items.isEmpty || !mounted) return;
        if (onlyIfPlanChanged && !await repo.planChangedSinceList(week)) return;
        final r = await ref.read(shopRepositoryProvider).regenerate(week, includeBuffer: ref.read(shopUiProvider).buffer);
        if (!mounted || (r.inserted == 0 && r.updated == 0 && r.removed == 0)) return;
        _snack(context.tr('Shopping list updated from the plan: added ${r.inserted}, updated ${r.updated}, removed ${r.removed}',
            'قائمة التسوق اتحدّثت من الخطة: إضافة ${r.inserted}، تحديث ${r.updated}، حذف ${r.removed}'));
      });

  Future<void> _regenerate() async {
    final week = ref.read(shopWeekProvider);
    final ui = ref.read(shopUiProvider);
    final r = await ref.read(shopRepositoryProvider).regenerate(week, includeBuffer: ui.buffer);
    if (!mounted) return;
    final notes = r.notes.isEmpty ? '' : '. ${r.notes.join('. ')}';
    if (r.inserted == 0 && r.updated == 0 && r.removed == 0) {
      _snack('${context.tr('List is up to date', 'القائمة محدّثة')}$notes');
      return;
    }
    _snack(context.tr('Added ${r.inserted}, updated ${r.updated}, removed ${r.removed}',
        'تمت إضافة ${r.inserted}، وتحديث ${r.updated}، وحذف ${r.removed}') + notes);
  }

  final _buildGuard = OnceGuard();

  /// Empty week: confirm the plan as it is (this builds the list and the prep sessions), or send
  /// the user to plan the week first.
  Future<void> _build(DateTime week) => _buildGuard.run(() async {
        setState(() {});
        final repo = ref.read(swipeRepositoryProvider);
        final router = GoRouter.of(context);
        final messenger = ScaffoldMessenger.of(context);
        final needPlan = context.tr('Plan the week first', 'خطط الأسبوع الأول');
        final done = context.tr('Week confirmed: the shopping list is built', 'الأسبوع اتأكد: قائمة التسوق اتبنت');
        final buffer = ref.read(shopUiProvider).buffer;
        try {
          final entries = await repo.weekEntries(week);
          if (!entries.any((e) => e.slot == 'dinner' && e.dishId != null)) {
            messenger.showSnackBar(SnackBar(content: Text(needPlan)));
            router.go('/plan');
            return;
          }
          await repo.confirmCurrent(week, includeBuffer: buffer);
          messenger.showSnackBar(SnackBar(content: Text(done)));
        } finally {
          if (mounted) setState(() {});
        }
      });

  Future<void> _share(String text) async {
    if (text.isEmpty) {
      _snack(context.tr('Nothing left to buy here', 'مفيش حاجة تتشترى هنا'));
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) _snack(context.tr('Sharing not available, list copied', 'المشاركة غير متاحة، تم نسخ القائمة'));
    }
  }

  Future<void> _whatsapp(String text) async {
    if (text.isEmpty) {
      _snack(context.tr('Nothing left to buy here', 'مفيش حاجة تتشترى هنا'));
      return;
    }
    final uri = Uri.https('wa.me', '/', {'text': text});
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _snack(context.tr('Could not open WhatsApp', 'تعذر فتح واتساب'));
    } catch (_) {
      if (mounted) _snack(context.tr('Could not open WhatsApp', 'تعذر فتح واتساب'));
    }
  }

  Future<void> _addItem({String shop = 'grocery'}) async {
    final res = await showDialog<_ItemForm>(context: context, builder: (_) => _ItemDialog(shop: shop));
    if (res == null) return;
    await ref.read(shopRepositoryProvider).addManual(ref.read(shopWeekProvider),
        name: res.name, qty: res.qty, unit: res.unit, shop: res.shop, price: res.price);
  }

  Future<void> _edit(ShoppingItem item) async {
    final res = await showDialog<_ItemForm>(context: context, builder: (_) => _ItemDialog(item: item));
    if (res == null) return;
    await ref.read(shopRepositoryProvider).update(item.id,
        name: res.name,
        qty: res.qty,
        clearQty: res.qty == null,
        unit: res.unit ?? '',
        shop: res.shop,
        price: res.price,
        clearPrice: res.price == null);
  }

  @override
  Widget build(BuildContext context) {
    final week = ref.watch(shopWeekProvider);
    final ui = ref.watch(shopUiProvider);
    ref.listen<AsyncValue<int>>(shopPlanTickProvider(week), (prev, next) {
      final a = prev?.value, b = next.value;
      if (a != null && b != null && a != b) _autoRegenerate();
    });
    final itemsAsync = ref.watch(shopItemsProvider(week));
    final lastAsync = ref.watch(shopItemsProvider(addDays(week, -7)));
    final namesAr = _namesAr();
    _lookup = CategoryLookup(ref.watch(shopIngredientsProvider).value ?? const <Ingredient>[]);

    return Scaffold(
      appBar: AppBar(
        leading: deepLinkBack(context, '/plan'),
        title: Text(context.tr('Shopping', 'التسوق')),
        actions: [
          IconButton(
            tooltip: context.tr('Pantry', 'المخزن'),
            icon: const Icon(Icons.kitchen_outlined),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const _PantrySheet(),
            ),
          ),
          IconButton(
            tooltip: context.tr('Regenerate from plan', 'تحديث من الخطة'),
            icon: const Icon(Icons.autorenew),
            onPressed: _regenerate,
          ),
          IconButton(
            tooltip: context.tr('Share all shops', 'مشاركة كل المحلات'),
            icon: const Icon(Icons.ios_share),
            onPressed: () {
              final items = itemsAsync.value ?? const <ShoppingItem>[];
              _share(buildShareAll(byShop: _group(items), weekStart: week, arabic: ui.arabic, namesAr: namesAr));
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addItem,
        icon: const Icon(Icons.add),
        label: Text(context.tr('Add item', 'إضافة صنف')),
      ),
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(context.tr('Could not load list: $e', 'تعذر تحميل القائمة: $e'))),
        data: (items) => _body(context, week, ui, items, lastAsync.value ?? const [], namesAr),
      ),
    );
  }

  Map<String, List<ShoppingItem>> _group(List<ShoppingItem> items) => {
        for (final s in shopKeys) s: items.where((i) => i.shop == s).toList(),
      };

  Widget _body(BuildContext context, DateTime week, ShopUi ui, List<ShoppingItem> items, List<ShoppingItem> last,
      Map<String, String> namesAr) {
    final grouped = _group(items);
    final spend = spendSummary(items, last);
    final header = _Header(
      week: week,
      ui: ui,
      spend: spend,
      onRegenerate: _regenerate,
    );

    Widget section(String shop) {
      final all = grouped[shop] ?? const <ShoppingItem>[];
      final shown = ui.hideChecked ? all.where((i) => !i.checked).toList() : all;
      return _ShopSection(
        shop: shop,
        all: all,
        shown: shown,
        arabic: ui.arabic || context.isArabic,
        namesAr: namesAr,
        lookup: _lookup,
        onToggle: (i, v) => ref.read(shopRepositoryProvider).setChecked(i.id, v ?? false),
        onEdit: _edit,
        onHave: (i) async {
          await ref.read(shopRepositoryProvider).markHave(i);
          if (mounted) _snack(context.tr('${i.name}: marked as in the pantry', '${i.name}: اتضاف للمخزن'));
        },
        onDelete: (i) => ref.read(shopRepositoryProvider).delete(i.id),
        onShare: () => _share(buildShareText(
            shop: shop, items: all, weekStart: week, arabic: ui.arabic, namesAr: namesAr)),
        onWhatsapp: () => _whatsapp(buildShareText(
            shop: shop, items: all, weekStart: week, arabic: ui.arabic, namesAr: namesAr)),
        onAdd: () => _addItem(shop: shop),
      );
    }

    if (items.isEmpty) {
      return Column(children: [
        header,
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.l),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.shopping_cart_outlined, size: 40),
                const SizedBox(height: AppSpace.s),
                Text(context.tr('Confirm the week to build the list', 'أكد الأسبوع علشان القائمة تتبني'), style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
                const SizedBox(height: AppSpace.m),
                FilledButton.icon(
                  key: const ValueKey('build-list'),
                  onPressed: _buildGuard.running ? null : () => _build(week),
                  icon: const Icon(Icons.playlist_add_check),
                  label: Text(context.tr('Build', 'ابني القائمة')),
                ),
              ]),
            ),
          ),
        ),
      ]);
    }

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 840) {
        final colW = (c.maxWidth / 4).clamp(280.0, 520.0);
        return Column(children: [
          header,
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final s in shopKeys) SizedBox(width: colW, child: section(s)),
              ],
            ),
          ),
        ]);
      }
      return DefaultTabController(
        length: shopKeys.length,
        child: Column(children: [
          header,
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final s in shopKeys)
                Tab(
                  height: 56,
                  text:
                      '${context.tr(shopShortEn[s]!, shopShortAr[s]!)} (${(grouped[s] ?? const []).where((i) => !i.checked).length})',
                ),
            ],
          ),
          Expanded(child: TabBarView(children: [for (final s in shopKeys) section(s)])),
        ]),
      );
    });
  }
}

class _AddedAfterHeader {
  const _AddedAfterHeader();
}

/// The heading of the rest of a shop's list (no aisles) under the "added after shopping" group.
class _RestHeader {
  const _RestHeader();
}

class _Header extends ConsumerWidget {
  final DateTime week;
  final ShopUi ui;
  final SpendSummary spend;
  final VoidCallback onRegenerate;
  const _Header({required this.week, required this.ui, required this.spend, required this.onRegenerate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uiN = ref.read(shopUiProvider.notifier);
    final weekN = ref.read(shopWeekProvider.notifier);
    final delta = spend.delta;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.s, AppSpace.m, AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconButton(
              tooltip: context.tr('Previous week', 'الأسبوع السابق'), onPressed: () => weekN.shift(-1), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Text('${fmtDate(context, 'EEE d MMM', week)} - ${fmtDate(context, 'EEE d MMM', addDays(week, 6))}',
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton(tooltip: context.tr('Next week', 'الأسبوع التالي'), onPressed: () => weekN.shift(1), icon: const Icon(Icons.chevron_right)),
        ]),
        Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FilterChip(
            label: Text(context.tr('Hide checked', 'إخفاء المشتراة')),
            selected: ui.hideChecked,
            onSelected: uiN.setHideChecked,
          ),
          FilterChip(
            label: Text(context.tr('2-dinner buffer', 'احتياطي عشاءين')),
            tooltip: context.tr('On regenerate, add 1 extra kebab log + 1 marinated chicken for the freezer',
                'عند التحديث، أضف قطعة كباب وفراخ متبلة للفريزر'),
            selected: ui.buffer,
            onSelected: uiN.setBuffer,
          ),
          Tooltip(
            message: context.tr('Language of the shared list', 'لغة القائمة المشاركة'),
            child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('EN')),
              ButtonSegment(value: true, label: Text('العربية')),
            ],
            selected: {ui.arabic},
            onSelectionChanged: (s) => uiN.setArabic(s.first),
          )),
        ]),
        const SizedBox(height: AppSpace.xs),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s + 4),
            child: Row(children: [
              const Icon(Icons.payments_outlined),
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: Text(
                  spend.pricedCount == 0
                      ? context.tr('Tick when bought. Use the menu (three dots) to add a price.',
                          'علّم الصنف لما تشتريه. استخدم القائمة (النقط التلات) علشان تسجّل السعر.')
                      : context.tr(
                          'This week ${fmtInt(context, spend.thisWeek)} EGP (${spend.pricedCount}/${spend.totalCount} priced)'
                              '${spend.lastWeek > 0 ? ' | last week ${fmtInt(context, spend.lastWeek)} EGP (${delta >= 0 ? '+' : ''}${fmtInt(context, delta)})' : ''}',
                          'الأسبوع ده ${fmtInt(context, spend.thisWeek)} ج.م (${spend.pricedCount}/${spend.totalCount} مسعّر)'
                              '${spend.lastWeek > 0 ? ' | الأسبوع اللي فات ${fmtInt(context, spend.lastWeek)} ج.م (${delta >= 0 ? '+' : ''}${fmtInt(context, delta)})' : ''}'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ShopSection extends StatelessWidget {
  final String shop;
  final List<ShoppingItem> all;
  final List<ShoppingItem> shown;
  final bool arabic;
  final Map<String, String> namesAr;
  final CategoryLookup lookup;
  final void Function(ShoppingItem, bool?) onToggle;
  final void Function(ShoppingItem) onEdit;
  final void Function(ShoppingItem) onHave;
  final void Function(ShoppingItem) onDelete;
  final VoidCallback onShare;
  final VoidCallback onWhatsapp;
  final VoidCallback onAdd;
  const _ShopSection({
    required this.shop,
    required this.all,
    required this.shown,
    required this.arabic,
    required this.namesAr,
    required this.lookup,
    required this.onToggle,
    required this.onEdit,
    required this.onHave,
    required this.onDelete,
    required this.onShare,
    required this.onWhatsapp,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final left = all.where((i) => !i.checked).length;
    final theme = Theme.of(context);
    // The grocery shop is long (50+ items): group it by aisle with a header per group.
    // R3-U3: what the plan needed after the shopping started sits in its own group at the top.
    final late = [for (final i in shown) if (isAddedAfterShopping(i)) i];
    final rest = [for (final i in shown) if (!isAddedAfterShopping(i)) i];
    final List<Object> rows = [
      if (late.isNotEmpty) ...[const _AddedAfterHeader(), ...late],
      ...(shop == 'grocery'
          ? [
              for (final g in groupByAisle(rest, lookup)) ...[g.$1, ...g.$2],
            ]
          : [if (late.isNotEmpty && rest.isNotEmpty) const _RestHeader(), ...rest]),
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.s, AppSpace.s, 0),
        child: Row(children: [
          Expanded(
            child: Text(context.tr('${shopLabelsEn[shop]}  (${fmtInt(context, left)} left)', '${shopLabelsAr[shop]}  (${fmtInt(context, left)} متبقي)'),
                style: theme.textTheme.titleSmall),
          ),
          IconButton(tooltip: context.tr('Share ${shopLabelsEn[shop]} list', 'مشاركة قائمة ${shopLabelsAr[shop]}'), onPressed: onShare, icon: const Icon(Icons.ios_share)),
          if (shop == 'butcher' || shop == 'chicken_shop' || shop == 'fish_shop')
            IconButton(
              tooltip: context.tr('Send to ${shopShortEn[shop]} on WhatsApp', 'إرسال إلى ${shopShortAr[shop]} على واتساب'),
              onPressed: onWhatsapp,
              icon: const Icon(Icons.send),
            ),
        ]),
      ),
      Expanded(
        child: shown.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(all.isEmpty ? context.tr('Nothing here yet.', 'مفيش حاجة هنا لسه.') : context.tr('All done here.', 'خلصنا من هنا.'), style: theme.textTheme.bodyLarge),
                    const SizedBox(height: AppSpace.s),
                    FilledButton.tonalIcon(
                        onPressed: onAdd, icon: const Icon(Icons.add), label: Text(context.tr('Add item', 'إضافة صنف'))),
                  ]),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 128), // clear of the Add item button, so the last row's menu stays tappable
                itemCount: rows.length,
                itemBuilder: (_, k) {
                  final row = rows[k];
                  if (row is _AddedAfterHeader) {
                    return Padding(
                      key: const Key('shop-added-after'),
                      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.m, AppSpace.m, AppSpace.xs),
                      child: Text(context.tr('ADDED AFTER SHOPPING', 'اتضاف بعد الشراء'),
                          style: theme.textTheme.labelLarge?.copyWith(color: AppColors.saffron, letterSpacing: 0.6, fontWeight: FontWeight.w800)),
                    );
                  }
                  if (row is _RestHeader) {
                    return Padding(
                      key: const Key('shop-rest-heading'),
                      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.m, AppSpace.m, AppSpace.xs),
                      child: Text(context.tr('THE REST OF THE LIST', 'باقي القائمة'),
                          style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary, letterSpacing: 0.6, fontWeight: FontWeight.w800)),
                    );
                  }
                  if (row is Aisle) {
                    return Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.m, AppSpace.m, AppSpace.xs),
                      child: Text(context.tr(aisleTitleEn[row]!, aisleTitleAr[row]!).toUpperCase(),
                          style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary, letterSpacing: 0.6, fontWeight: FontWeight.w800)),
                    );
                  }
                  final i = row as ShoppingItem;
                  final ar = arabicNameFor(i, namesAr);
                  final title = arabic && ar != null ? ar : i.name;
                  final sub = arabic ? i.name : ar;
                  final q = formatQty(i.qty, i.unit, arabic: arabic);
                  // No swipe-to-delete: a horizontal drag here fights the tab swipe and shifted
                  // the whole list sideways. Remove is in the item menu.
                  return InkWell(
                      onTap: () => onToggle(i, !i.checked),
                      onLongPress: () => onEdit(i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Row(children: [
                          Transform.scale(
                            scale: 1.3,
                            child: Checkbox(value: i.checked, onChanged: (v) => onToggle(i, v)),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(title,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                        decoration: i.checked ? TextDecoration.lineThrough : null,
                                        color: i.checked ? theme.disabledColor : null)),
                                if (sub != null && sub.isNotEmpty)
                                  Text(sub, style: theme.textTheme.bodySmall),
                                if ((i.note ?? '').isNotEmpty && !isAddedAfterShopping(i)) Text(i.note!, style: theme.textTheme.bodySmall),
                              ]),
                            ),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                            if (q.isNotEmpty) Text(q, style: theme.textTheme.titleSmall),
                            if (i.priceEgp != null)
                              Text(context.tr('${fmtInt(context, i.priceEgp!)} EGP', '${fmtInt(context, i.priceEgp!)} ج.م'), style: theme.textTheme.bodySmall),
                          ]),
                          PopupMenuButton<String>(
                            tooltip: context.tr('Item options', 'خيارات الصنف'),
                            onSelected: (v) {
                              if (v == 'edit') onEdit(i);
                              if (v == 'have') onHave(i);
                              if (v == 'delete') onDelete(i);
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'edit', child: Text(context.tr('Edit qty / price', 'تعديل الكمية / السعر'))),
                              PopupMenuItem(value: 'have', child: Text(context.tr('We have this', 'عندنا ده'))),
                              PopupMenuItem(value: 'delete', child: Text(context.tr('Remove', 'حذف'))),
                            ],
                          ),
                        ]),
                      ),
                    );
                },
              ),
      ),
    ]);
  }
}

class _ItemForm {
  final String name;
  final double? qty;
  final String? unit;
  final String shop;
  final double? price;
  const _ItemForm(this.name, this.qty, this.unit, this.shop, this.price);
}

class _ItemDialog extends StatefulWidget {
  final ShoppingItem? item;
  final String shop;
  const _ItemDialog({this.item, this.shop = 'grocery'});

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final TextEditingController _name;
  late final TextEditingController _qty;
  late final TextEditingController _price;
  late String _unit;
  late String _shop;
  static const _units = ['', 'g', 'ml', 'pc', 'tbsp', 'tsp'];

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _name = TextEditingController(text: i?.name ?? '');
    _qty = TextEditingController(text: i?.qty == null ? '' : _trim(i!.qty!));
    _price = TextEditingController(text: i?.priceEgp == null ? '' : _trim(i!.priceEgp!));
    _unit = _units.contains(i?.unit ?? '') ? (i?.unit ?? '') : '';
    _shop = i?.shop ?? widget.shop;
  }

  static String _trim(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? context.tr('Add item', 'إضافة صنف') : context.tr('Edit item', 'تعديل الصنف')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, decoration: InputDecoration(labelText: context.tr('Name', 'الاسم')), autofocus: widget.item == null),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.tr('Quantity', 'الكمية')),
              ),
            ),
            const SizedBox(width: AppSpace.s),
            DropdownButton<String>(
              value: _unit,
              items: [for (final u in _units) DropdownMenuItem(value: u, child: Text(u.isEmpty ? context.tr('unit', 'الوحدة') : u))],
              onChanged: (v) => setState(() => _unit = v ?? ''),
            ),
          ]),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: context.tr('Price (EGP)', 'السعر (ج.م)')),
          ),
          const SizedBox(height: AppSpace.s),
          DropdownButton<String>(
            value: _shop,
            isExpanded: true,
            items: [for (final s in shopKeys) DropdownMenuItem(value: s, child: Text(context.tr(shopLabelsEn[s]!, shopLabelsAr[s]!)))],
            onChanged: (v) => setState(() => _shop = v ?? _shop),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => popOnce(context), child: Text(context.tr('Cancel', 'إلغاء'))),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            popOnce(
              context,
              _ItemForm(name, double.tryParse(_qty.text.trim().replaceAll(',', '.')), _unit.isEmpty ? null : _unit, _shop,
                  double.tryParse(_price.text.trim().replaceAll(',', '.'))),
            );
          },
          child: Text(context.tr('Save', 'حفظ')),
        ),
      ],
    );
  }
}

class _PantrySheet extends ConsumerStatefulWidget {
  const _PantrySheet();

  @override
  ConsumerState<_PantrySheet> createState() => _PantrySheetState();
}

class _PantrySheetState extends ConsumerState<_PantrySheet> {
  final nameC = TextEditingController();

  @override
  void dispose() {
    nameC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stocks = ref.watch(pantryStocksProvider).value ?? const <PantryStock>[];
    final repo = ref.read(shopRepositoryProvider);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.m),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: nameC,
                    decoration: InputDecoration(labelText: context.tr('We have... (e.g. olive oil)', 'عندنا... (مثلاً زيت زيتون)')),
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) repo.upsertPantry(name: v);
                      nameC.clear();
                    },
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                FilledButton(
                  onPressed: () {
                    if (nameC.text.trim().isNotEmpty) repo.upsertPantry(name: nameC.text);
                    nameC.clear();
                  },
                  child: Text(context.tr('Add', 'إضافة')),
                ),
              ]),
            ),
            Flexible(
              child: stocks.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpace.l),
                      child: Text(context.tr('Nothing marked yet. Items you have at home are left off the shopping list.',
                          'لسه مفيش حاجة. الأصناف اللي في البيت مش بتظهر في قائمة التسوق.')),
                    )
                  : ListView(shrinkWrap: true, children: [
                      for (final s in stocks)
                        ListTile(
                          minTileHeight: 56,
                          title: Text(s.name),
                          subtitle: Text('${s.location}${s.qty == null ? context.tr(' - enough', ' - كفاية') : ' - ${formatQty(s.qty, s.unit, arabic: context.isArabic)}'}'),
                          trailing: IconButton(
                            tooltip: context.tr('Remove from pantry', 'إزالة من المخزن'),
                            icon: const Icon(Icons.close),
                            onPressed: () => repo.removePantry(s.id),
                          ),
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}
