import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/settings_repo.dart';
import '../../core/clock.dart';
import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../prep/prep_constants.dart';
import '../prep/prep_stock.dart' show prepBatchesProvider, jarName, componentNamesProvider;
import '../track/track_repository.dart' show dishesByIdProvider;
import '../commissary/commissary_logic.dart' show StockTotals, stockTotals;
import 'freezer_logic.dart';
import 'freezer_repository.dart';
import 'label_widgets.dart';
import 'thaw_move.dart';

/// Reconciles the hub's count: "23 dinner bags · 3 bases & butters = 26 items" (freezer stock only).
class _TotalsLine extends StatelessWidget {
  const _TotalsLine({required this.totals});
  final StockTotals totals;

  @override
  Widget build(BuildContext context) {
    if (totals.total == 0) return const SizedBox.shrink();
    final parts = <String>[
      context.tr('${totals.dinnerBags} dinner bags', '${totals.dinnerBags} كيس عشا'),
      if (totals.thawing > 0) context.tr('${totals.thawing} thawing', '${totals.thawing} بيفك'),
      if (totals.otherBags > 0) context.tr('${totals.otherBags} other bags', '${totals.otherBags} أكياس تانية'),
      if (totals.jars > 0) context.tr('${totals.jars} bases & butters', '${totals.jars} أساسيات وزبدة'),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${parts.join(' · ')} = ${context.tr('${totals.total} items', '${totals.total} عنصر')}',
        key: const ValueKey('freezer-totals'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}

class FreezerScreen extends ConsumerWidget {
  const FreezerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(freezerBagsProvider);
    final repo = ref.watch(freezerRepoProvider);
    final db = ref.watch(dbProvider);
    final jars = ref.watch(prepBatchesProvider).value ?? const <PrepBatch>[];

    Future<void> after() => scheduleThawReminders(db);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Fridge & freezer', 'الثلاجة والفريزر')),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/')),
        actions: [
          IconButton(
            tooltip: context.tr('Commissary', 'تحضير الفريزر'),
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => context.push('/commissary'),
          ),
          if (!kIsWeb)
            IconButton(
              tooltip: context.tr('Scan a label', 'مسح ملصق'),
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _scan(context, repo, after, ref.read(todayProvider)),
            ),
          IconButton(
            tooltip: context.tr('Share labels', 'مشاركة الملصقات'),
            icon: const Icon(Icons.ios_share),
            onPressed: () {
              final bags = (async.value ?? const <FreezerBag>[]).where(bagIsActive).toList();
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LabelSheetPage(bags: bags)));
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, repo, null, after),
        icon: const Icon(Icons.add),
        label: Text(context.tr('Add bag', 'إضافة كيس')),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(context.tr('Could not load bags: $e', 'تعذر تحميل الأكياس: $e'))),
        data: (bags) {
          final sections = {for (final s in BagSection.values) s: <FreezerBag>[]};
          for (final b in bags) {
            sections[sectionOf(b)]!.add(b);
          }
          final today = ref.watch(todayProvider);
          final buffer = bufferCount(bags, today: today);
          final wave = planThawWave(bags, today, cookedDishIds: ref.watch(cookedDishIdsProvider).value ?? const {});
          Widget bagList(List<FreezerBag> l) => Column(children: [
                for (final b in l) _BagCard(bag: b, repo: repo, after: after, onEdit: () => _edit(context, repo, b, after)),
              ]);
          return LayoutBuilder(builder: (context, c) {
            final children = <Widget>[
              Card(
                color: buffer >= bufferTarget ? AppColors.herb.withValues(alpha: 0.15) : AppColors.saffron.withValues(alpha: 0.2),
                child: ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text(context.tr('Emergency buffer: $buffer of $bufferTarget dinners', 'احتياطي الطوارئ: $buffer من $bufferTarget عشاء')),
                  subtitle: Text(buffer >= bufferTarget
                      ? context.tr('Covered. Use one and re-stock it on Friday.', 'تمام. لو استخدمت واحد عوّضه يوم الجمعة.')
                      : context.tr(
                          'Mark ${bufferTarget - buffer} more frozen dinner${bufferTarget - buffer == 1 ? '' : 's'} as buffer (extra kebab logs, marinated chicken).',
                          'علّم ${bufferTarget - buffer} عشاء مجمّد كمان كاحتياطي (كباب زيادة، فراخ متبلة).')),
                ),
              ),
              _TotalsLine(totals: stockTotals(bags, jars.where((j) => j.location == 'freezer').length)),
              if (wave.moveNow.isNotEmpty) _ThawWaveCard(wave: wave, repo: repo, today: today, after: after),
              if (bags.isEmpty && jars.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.l),
                    child: Text(
                      context.tr('Nothing here yet. Tick a "Pack & label" job or a "Make ..." job in the prep session and it appears here, or add a bag by hand.',
                          'مفيش حاجة هنا لسه. علّم شغلانة "تعبئة وتسمية" أو "حضّر ..." في جلسة التحضير وهتظهر هنا، أو أضف كيس بإيدك.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              _header(context.tr('Freezer', 'الفريزر'), sections[BagSection.freezer]!.length),
              if (sections[BagSection.freezer]!.isEmpty && bags.isNotEmpty) _EmptyLine(context.tr('Nothing frozen.', 'مفيش حاجة مجمّدة.')),
              bagList(sections[BagSection.freezer]!),
              _header(context.tr('Fridge', 'الثلاجة'), sections[BagSection.fridge]!.length),
              if (sections[BagSection.fridge]!.isEmpty && bags.isNotEmpty) _EmptyLine(context.tr('Nothing thawing.', 'مفيش حاجة بتفك تجميد.')),
              bagList(sections[BagSection.fridge]!),
              if (jars.isNotEmpty) ...[
                _header(context.tr('Prepped sauces and jars (fridge ones not counted above)', 'صوصات وبرطمانات التحضير (برطمانات التلاجة مش محسوبة فوق)'), jars.length),
                for (final j in jars)
                  Card(
                    child: ListTile(
                      leading: Icon(j.location == 'freezer' ? Icons.ac_unit : Icons.kitchen_outlined),
                      title: Text(jarName(j, ref.watch(componentNamesProvider).en, ref.watch(componentNamesProvider).ar, context.isArabic)),
                      subtitle: Text(context.tr(
                          '${fmtQty(context, j.qtyLeft.round(), j.unit)} left, ${j.location == 'freezer' ? 'freezer' : 'fridge'}, use by ${fmtDate(context, 'EEE d MMM', j.useBy)}',
                          'فاضل ${fmtQty(context, j.qtyLeft.round(), j.unit)}، ${j.location == 'freezer' ? 'فريزر' : 'تلاجة'}، يُستخدم قبل ${fmtDate(context, 'EEE d MMM', j.useBy)}')),
                    ),
                  ),
              ],
              if (sections[BagSection.used]!.isNotEmpty)
                Card(
                  child: ExpansionTile(
                    title: Text(context.tr('Used (${sections[BagSection.used]!.length})', 'مستخدم (${sections[BagSection.used]!.length})')),
                    children: [bagList(sections[BagSection.used]!)],
                  ),
                ),
              const SizedBox(height: 80),
            ];
            return ListView(
              padding: EdgeInsets.symmetric(horizontal: c.maxWidth >= 840 ? AppSpace.xl : AppSpace.m, vertical: AppSpace.m),
              children: children,
            );
          });
        },
      ),
    );
  }

  Widget _header(String t, int n) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, AppSpace.m, 0, AppSpace.xs),
        child: Text('$t ($n)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      );

  Future<void> _scan(BuildContext context, FreezerRepository repo, Future<void> Function() after, DateTime today) async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const ScanBagPage()));
    if (id == null || !context.mounted) return;
    final bag = await repo.byId(id);
    if (!context.mounted) return;
    if (bag == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('That label is not in this kitchen.', 'الملصق ده مش من المطبخ ده.'))));
      return;
    }
    final guard = OnceGuard();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BagLabelCard(bag: bag),
            const SizedBox(height: AppSpace.m),
            Row(children: [
              if (bag.location == 'freezer' && bag.status == 'frozen')
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    onPressed: () => guard.run(() async {
                      final moved = await moveBagToFridge(ctx, repo, bag, today);
                      if (!moved) return;
                      await after();
                      popOnce(ctx);
                    }),
                    child: Text(context.tr('Move to fridge', 'انقل للثلاجة')),
                  ),
                ),
              if (bag.location == 'freezer' && bag.status == 'frozen') const SizedBox(width: AppSpace.s),
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () => guard.run(() async {
                    await repo.markUsed(bag.id);
                    await after();
                    popOnce(ctx);
                  }),
                  child: Text(context.tr('Used', 'تم الاستخدام')),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, FreezerRepository repo, FreezerBag? bag, Future<void> Function() after) async {
    await showDialog<void>(context: context, builder: (_) => _EditDialog(bag: bag, repo: repo, after: after));
  }
}

class _EmptyLine extends StatelessWidget {
  final String text;
  const _EmptyLine(this.text);
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.s, horizontal: 4), child: Text(text));
}

class _ThawWaveCard extends ConsumerStatefulWidget {
  final ThawWavePlan wave;
  final FreezerRepository repo;
  final DateTime today;
  final Future<void> Function() after;
  const _ThawWaveCard({required this.wave, required this.repo, required this.today, required this.after});

  @override
  ConsumerState<_ThawWaveCard> createState() => _ThawWaveCardState();
}

class _ThawWaveCardState extends ConsumerState<_ThawWaveCard> {
  final _guard = OnceGuard();

  String _bagTitle(BuildContext context, FreezerBag b, Map<String, Dish> dishMap) {
    if (context.isArabic && b.dishId != null) {
      final ar = bagTitleArabic(b, dishMap[b.dishId!]);
      if (ar != null) return ar;
    }
    return b.treatment ?? b.label;
  }

  String _holdNote(BuildContext context, FreezerBag b) {
    if (isRawSeafood(b.protein)) {
      return context.tr('Raw seafood thaws the night before only', 'المأكولات البحرية بتتفك ليلة قبلها بس');
    }
    if ((b.protein ?? '').toLowerCase() == 'chicken') {
      return context.tr('Chicken max 2 days', 'الفراخ بحد أقصى يومين');
    }
    return context.tr('Max 2 days in fridge', 'بحد أقصى يومين في التلاجة');
  }

  @override
  Widget build(BuildContext context) {
    final wave = widget.wave;
    final dishMap = context.isArabic ? (ref.watch(dishesByIdProvider).value ?? const <String, Dish>{}) : const <String, Dish>{};
    return Card(
      key: const Key('thaw-wave-card'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.kitchen_outlined),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: Text(
                    context.tr('2-3 Day Thaw Rotation', 'تدوير الفك 2-3 أيام'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (wave.moveNow.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s),
              for (final b in wave.moveNow)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '• ${_bagTitle(context, b, dishMap)} — ${fmtDate(context, 'EEE d MMM', b.cookDay!)}',
                  ),
                ),
              const SizedBox(height: AppSpace.s),
              FilledButton.tonal(
                key: const Key('move-wave-to-fridge'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => _guard.run(() async {
                  await widget.repo.moveWaveToFridge([for (final b in wave.moveNow) b.id], now: widget.today);
                  await widget.after();
                }),
                child: Text(
                  context.tr(
                    'Move wave to fridge (${wave.moveNow.length})',
                    'انقل المجموعة للتلاجة (${wave.moveNow.length})',
                  ),
                ),
              ),
            ],
            if (wave.holdForNightBefore.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s),
              Text(
                context.tr('Hold for night before:', 'استنّى ليلة قبلها:'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              for (final b in wave.holdForNightBefore)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '• ${_bagTitle(context, b, dishMap)} — ${fmtDate(context, 'EEE d MMM', b.cookDay!)} (${_holdNote(context, b)})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

Color _expiryColor(Expiry e) {
  switch (e) {
    case Expiry.ok:
      return AppColors.herb;
    case Expiry.soon:
      return AppColors.saffron;
    case Expiry.today:
      return Colors.deepOrange;
    case Expiry.expired:
      return AppColors.chili;
  }
}

String expiryChipText(BuildContext context, Expiry e, DateTime useBy, {DateTime? forDinner, DateTime? today}) {
  final d = fmtDate(context, 'EEE d MMM', useBy);
  // R7-B2: a use-by before the dinner is a conflict, never "For Wed dinner": both dates, and what to do
  if (forDinner != null && dateOnly(useBy).isBefore(dateOnly(forDinner))) {
    return bagConflictText(useBy, forDinner, arabic: context.isArabic);
  }
  switch (e) {
    case Expiry.ok:
    case Expiry.soon:
      return context.tr('Use by $d', 'يُستخدم قبل $d');
    case Expiry.today:
      return context.tr('Use today', 'استخدمه النهاردة');
    case Expiry.expired:
      return context.tr('Expired $d', 'انتهت صلاحيته $d');
  }
}

class _BagCard extends ConsumerStatefulWidget {
  final FreezerBag bag;
  final FreezerRepository repo;
  final Future<void> Function() after;
  final VoidCallback onEdit;
  const _BagCard({required this.bag, required this.repo, required this.after, required this.onEdit});

  @override
  ConsumerState<_BagCard> createState() => _BagCardState();
}

class _BagCardState extends ConsumerState<_BagCard> {
  final _guard = OnceGuard();

  @override
  Widget build(BuildContext context) {
    final bag = widget.bag;
    final repo = widget.repo;
    final after = widget.after;
    final onEdit = widget.onEdit;
    final active = bagIsActive(bag);
    final today = ref.watch(todayProvider);
    final ar = context.isArabic ? ref.watch(bagArabicProvider(bag)).value : null;
    // R6-U9: the Arabic title never waits for (or falls back to) the English label: it comes from the dish's Arabic name
    // as soon as the dishes are loaded, so a re-labelled bag (after a swap) is Arabic at once.
    final dishId = bag.dishId;
    final dishMap = context.isArabic ? (ref.watch(dishesByIdProvider).value ?? const <String, Dish>{}) : const <String, Dish>{};
    final dish = dishId == null ? null : dishMap[dishId];
    final arTitle = ar?.title ?? bagTitleArabic(bag, dish);
    final conflict = bagUseByBeforeDinner(bag);
    final exp = conflict ? Expiry.expired : expiryOf(bag.useBy, today, location: bag.location);
    final inFreezer = bag.location == 'freezer' && bag.status == 'frozen';
    // A bag moved out of the freezer remembers the day it thawed (never refrozen, never an emergency buffer).
    final thawedRaw = ref.watch(settingProvider(thawedKey(bag.id))).value;
    final thawedOn = thawedRaw == null ? null : DateTime.tryParse(thawedRaw);
    final thawed = active && !inFreezer && thawedOn != null;
    Future<void> run(Future<void> Function() f) => _guard.run(() async {
          await f();
          await after();
        });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(arTitle ?? bag.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          if (bag.cookDay != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                context.tr(
                    'Cook ${fmtDate(context, 'EEE d MMM', bag.cookDay!)} · packed ${fmtDate(context, 'EEE d MMM', bag.packedOn)}',
                    'الطهي ${fmtDate(context, 'EEE d MMM', bag.cookDay!)} · اتغلّف ${fmtDate(context, 'EEE d MMM', bag.packedOn)}'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: AppSpace.s),
          Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
            if (bag.cookDay != null)
              Chip(
                  avatar: const Icon(Icons.local_fire_department, size: 18),
                  label: Text(context.tr('Cook ${fmtDate(context, 'EEE d MMM', bag.cookDay!)}', 'الطهي ${fmtDate(context, 'EEE d MMM', bag.cookDay!)}'))),
            if (thawed)
              Chip(
                  avatar: const Icon(Icons.water_drop_outlined, size: 18),
                  label: Text(thawedOn == dateOnly(today)
                      ? context.tr('Thawed today', 'فكّ النهاردة')
                      : context.tr('Thawed ${fmtDate(context, 'EEE d MMM', thawedOn)}', 'فكّ ${fmtDate(context, 'EEE d MMM', thawedOn)}'))),
            if (bag.useBy != null && active)
              Chip(
                backgroundColor: _expiryColor(exp).withValues(alpha: 0.18),
                side: BorderSide(color: _expiryColor(exp)),
                label: Text(expiryChipText(context, exp, bag.useBy!, forDinner: conflict ? bag.cookDay : null, today: today), style: TextStyle(color: _expiryColor(exp), fontWeight: FontWeight.w700)),
              ),
            if (bag.emergencyBuffer && active)
              Chip(avatar: const Icon(Icons.shield, size: 18), label: Text(context.tr('Emergency buffer', 'احتياطي طوارئ'))),
            if (isCommissaryStockBag(bag))
              Chip(avatar: const Icon(Icons.inventory_2_outlined, size: 18), label: Text(context.tr('Commissary stock', 'مخزون الفريزر'))),
            if (!active) Chip(label: Text(bag.status == 'used' ? context.tr('Used', 'تم الاستخدام') : context.tr('Discarded', 'مرمي'))),
          ]),
          if (bag.atThaw != null && bag.atThaw!.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpace.s),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.ac_unit, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(context.tr('At thaw: ${atThawBody(bag.atThaw!)}', 'عند فك التجميد: ${atThawBody(ar?.note ?? bag.atThaw!)}'), style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
          const SizedBox(height: AppSpace.s),
          Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
            if (bagExpiredOutsideFreezer(bag, today)) ...[
              Padding(
                key: const Key('past-use-by-discard'),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(context.tr('Past its use-by: discard', 'عدّى تاريخ الاستخدام: ارميه'), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.chili)),
              ),
              FilledButton.icon(
                key: const Key('discard-expired'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: AppColors.chili),
                onPressed: () => run(() => repo.discard(bag.id)),
                icon: const Icon(Icons.delete_outline),
                label: Text(context.tr('Discard', 'رمي')),
              ),
            ],
            if (active && !inFreezer && !thawed && rawSeafoodAction(bag, today) == RawSeafoodAction.freeze)
              FilledButton.icon(
                key: const Key('freeze-it-today'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => run(() => repo.freezeNow(bag.id, now: today)),
                icon: const Icon(Icons.ac_unit),
                label: Text(context.tr('Freeze it today', 'جمّده النهاردة')),
              ),
            if (active && inFreezer)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => run(() => moveBagToFridge(context, repo, bag, today)),
                icon: const Icon(Icons.kitchen),
                label: Text(context.tr('Move to fridge', 'انقل للثلاجة')),
              ),
            if (active)
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => run(() => repo.markUsed(bag.id)),
                icon: const Icon(Icons.check),
                label: Text(context.tr('Used', 'تم الاستخدام')),
              ),
            if (!active)
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => run(() => repo.restore(bag.id)),
                child: Text(context.tr('Put back', 'رجّعه')),
              ),
            PopupMenuButton<String>(
              tooltip: context.tr('More', 'المزيد'),
              onSelected: (v) {
                switch (v) {
                  case 'edit':
                    onEdit();
                  case 'label':
                    showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(child: Padding(padding: const EdgeInsets.all(AppSpace.m), child: BagLabelCard(bag: bag))),
                    );
                  case 'buffer':
                    run(() => repo.setBuffer(bag.id, !bag.emergencyBuffer));
                  case 'discard':
                    run(() => repo.discard(bag.id));
                  case 'delete':
                    run(() => repo.softDelete(bag.id));
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.tr('Edit', 'تعديل'))),
                PopupMenuItem(value: 'label', child: Text(context.tr('Show label + QR', 'عرض الملصق + QR'))),
                if (active && !thawed)
                  PopupMenuItem(
                      value: 'buffer',
                      child: Text(bag.emergencyBuffer
                          ? context.tr('Remove from buffer', 'إزالة من الاحتياطي')
                          : context.tr('Mark as emergency buffer', 'علّمه كاحتياطي طوارئ'))),
                if (active) PopupMenuItem(value: 'discard', child: Text(context.tr('Discard', 'رمي'))),
                PopupMenuItem(value: 'delete', child: Text(context.tr('Delete entry', 'حذف السجل'))),
              ],
            ),
          ]),
        ]),
      ),
    );
  }
}

class _EditDialog extends StatefulWidget {
  final FreezerBag? bag;
  final FreezerRepository repo;
  final Future<void> Function() after;
  const _EditDialog({required this.bag, required this.repo, required this.after});

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _label = TextEditingController(text: widget.bag?.label ?? '');
  late final _thaw = TextEditingController(text: widget.bag?.atThaw ?? '');
  late DateTime? _cook = widget.bag?.cookDay;
  late DateTime? _useBy = widget.bag?.useBy;
  late String _loc = widget.bag?.location ?? 'freezer';
  bool _buffer = false;
  bool _labelMissing = false;
  String? _dateError;
  final _guard = OnceGuard();

  @override
  void dispose() {
    _label.dispose();
    _thaw.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? cur) => showDatePicker(
        context: context,
        initialDate: cur ?? today(),
        firstDate: addDays(today(), -30),
        lastDate: addDays(today(), 400),
      );

  Future<void> _save() => _guard.run(_saveNow);

  Future<void> _saveNow() async {
    final label = _label.text.trim();
    if (label.isEmpty) {
      setState(() => _labelMissing = true);
      return;
    }
    final err = bagEditError(location: _loc, cookDay: _cook, useBy: _useBy, arabic: context.isArabic);
    if (err != null) {
      setState(() => _dateError = err);
      return;
    }
    if (widget.bag == null) {
      final packed = today();
      final useBy = _useBy ?? planStorage(proteinType: null, packedOn: packed, cookDay: _cook).useBy;
      await widget.repo.insertNew(
        NewBag(
          label: label,
          treatment: label,
          cookDay: _cook,
          packedOn: packed,
          useBy: _loc == 'freezer' ? (_useBy ?? addDays(packed, freezerShelfDays)) : useBy,
          location: _loc,
          status: _loc == 'freezer' ? 'frozen' : 'thawing',
          atThaw: _thaw.text.trim().isEmpty ? null : _thaw.text.trim(),
        ),
        emergency: _buffer,
      );
    } else {
      await widget.repo.edit(widget.bag!.id, label: label, atThaw: _thaw.text.trim(), cookDay: _cook, useBy: _useBy, location: _loc);
    }
    await widget.after();
    popOnce(context);
  }

  @override
  Widget build(BuildContext context) {
    String fmt(DateTime d) => fmtDate(context, 'EEE d MMM', d);
    return AlertDialog(
      title: Text(widget.bag == null ? context.tr('Add a bag', 'إضافة كيس') : context.tr('Edit bag', 'تعديل الكيس')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
              controller: _label,
              onChanged: (_) {
                if (_labelMissing) setState(() => _labelMissing = false);
              },
              decoration: InputDecoration(
                labelText: context.tr('Label (protein, treatment, split)', 'الوصف (البروتين، التتبيلة، التقسيم)'),
                errorText: _labelMissing ? context.tr('Add a label', 'اكتب وصف') : null,
              ),
              maxLines: 2),
          const SizedBox(height: AppSpace.s),
          TextField(controller: _thaw, decoration: InputDecoration(labelText: context.tr('At thaw (optional)', 'عند فك التجميد (اختياري)'))),
          const SizedBox(height: AppSpace.s),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'freezer', label: Text(context.tr('Freezer', 'الفريزر'))),
              ButtonSegment(value: 'fridge', label: Text(context.tr('Fridge', 'الثلاجة')))
            ],
            selected: {_loc},
            onSelectionChanged: (v) => setState(() { _loc = v.first; _dateError = null; }),
          ),
          const SizedBox(height: AppSpace.s),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await _pick(_cook);
                  if (d != null) setState(() { _cook = d; _dateError = null; });
                },
                child: Text(_cook == null ? context.tr('Cook day', 'يوم الطهي') : context.tr('Cook ${fmt(_cook!)}', 'الطهي ${fmt(_cook!)}')),
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await _pick(_useBy);
                  if (d != null) setState(() { _useBy = d; _dateError = null; });
                },
                child: Text(_useBy == null ? context.tr('Use by', 'يُستخدم قبل') : context.tr('By ${fmt(_useBy!)}', 'قبل ${fmt(_useBy!)}')),
              ),
            ),
          ]),
          if (_dateError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s),
              child: Text(_dateError!, key: const Key('bag-edit-error'), style: const TextStyle(color: AppColors.chili, fontWeight: FontWeight.w700)),
            ),
          if (widget.bag == null)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _buffer,
              onChanged: (v) => setState(() => _buffer = v ?? false),
              title: Text(context.tr('Emergency buffer dinner', 'عشاء احتياطي للطوارئ')),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => popOnce(context), child: Text(context.tr('Cancel', 'إلغاء'))),
        FilledButton(onPressed: _save, child: Text(context.tr('Save', 'حفظ'))),
      ],
    );
  }
}
