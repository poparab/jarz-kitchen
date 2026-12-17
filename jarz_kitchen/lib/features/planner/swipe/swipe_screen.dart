// "Swipe to plan the week": step 1 dinners, step 2 breakfasts, step 3 review and confirm.
// Cards: drag right = yes, left = not this week, down = never. The big buttons do the same,
// so it also works with a mouse or a keyboard on the web build.
import '../../../core/widgets/snack_on_navigation.dart' show showUndoSnackBar;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'swipe_repository.dart' show confirmStampProvider;

import '../../../core/db/database.dart';
import '../../../core/clock.dart';
import '../../../core/l10n/fmt.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/person_names.dart' show personLabelById;
import '../../../core/media/media.dart';
import '../../../core/providers.dart';
import '../../../core/rules/portions.dart' show defaultHerKcalMin;
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/heat_dots.dart';
import '../../../core/widgets/tap_guard.dart';
import '../../library/library_widgets.dart';
import '../dish_picker.dart' show showReplaceDinnerSheet;
import '../fix_feedback.dart';
import '../planner_screen.dart' show prepDayStarted;
import '../plan_repository.dart';
import '../rules/auto_plan.dart';
import '../rules/household_rules.dart';
import '../rules/plates.dart';
import '../rules/protein_fix.dart';
import '../../library/library_repository.dart' show ingredientMapProvider, componentMapProvider;
import 'swipe_deck.dart';
import 'swipe_state.dart';
import '../rules/fridge_life.dart';

enum SwipeDir { yes, no, never }

String needLabel(BuildContext c, ProteinNeed n) => switch (n) {
      ProteinNeed.chicken => c.tr('Chicken', 'فراخ'),
      ProteinNeed.red => c.tr('Red meat', 'لحمة'),
      ProteinNeed.fish => c.tr('Fish', 'سمك'),
      ProteinNeed.shrimp => c.tr('Shrimp', 'جمبري'),
      ProteinNeed.any => c.tr('Any', 'أي'),
    };

String needLabelLower(BuildContext c, ProteinNeed n) => switch (n) {
      ProteinNeed.chicken => c.tr('chicken', 'فراخ'),
      ProteinNeed.red => c.tr('red meat', 'لحمة'),
      ProteinNeed.fish => c.tr('fish', 'سمك'),
      ProteinNeed.shrimp => c.tr('shrimp', 'جمبري'),
      ProteinNeed.any => c.tr('other', 'تانية'),
    };

class SwipeScreen extends ConsumerStatefulWidget {
  /// Friday of the week to plan; null = the planning week of today.
  final DateTime? week;
  const SwipeScreen({super.key, this.week});

  @override
  ConsumerState<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends ConsumerState<SwipeScreen> {
  late final DateTime _week = prepWeekStart(widget.week ?? nextUnconfirmedWeek(ref.read(todayProvider), (w) => ref.read(confirmStampProvider(w)) != null));
  bool _confirming = false;
  bool _leaving = false;
  final _leaveGuard = OnceGuard();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(swipeControllerProvider.notifier).open(_week);
    });
  }

  SwipeController get _ctl => ref.read(swipeControllerProvider.notifier);

  Future<bool> _askDiscard() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('Discard picks?', 'نمسح اختياراتك؟')),
        content: Text(context.tr('Your swipes for this week are not saved yet.', 'اختياراتك للأسبوع ده لسه متحفظتش.')),
        actions: [
          TextButton(onPressed: () => popOnce(c, false), child: Text(c.tr('Keep planning', 'كمّل تخطيط'))),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => popOnce(c, true),
            child: Text(c.tr('Discard', 'امسح')),
          ),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _leave() => _leaveGuard.run(_leaveNow);

  Future<void> _leaveNow() async {
    final s = ref.read(swipeControllerProvider);
    if (s.hasPicks && !await _askDiscard()) return;
    if (!mounted) return;
    setState(() => _leaving = true); // lets PopScope through on the next frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctl = _ctl;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/plan');
      }
      ctl.discard();
    });
  }

  Future<void> _confirm() async {
    if (_confirming) return;
    setState(() => _confirming = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final ar = context.isArabic;
    try {
      final r = await _ctl.confirm();
      ref.read(planWeekProvider.notifier).set(_week);
      final base = ar ? 'تم تأكيد الأسبوع - قائمة التسوق والتحضير جاهزين' : 'Week confirmed — shopping list and prep are ready';
      final kept = r.keptSessions.isEmpty
          ? ''
          : (ar ? '. جلسات التحضير بدأت بالفعل - أعد بناءها من شاشة التحضير لو محتاج' : '. Prep sessions already started — rebuild from the Prep screen if needed');
      messenger.showSnackBar(SnackBar(content: Text('$base$kept')));
      router.go('/plan');
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(swipeControllerProvider);
    String df(DateTime d) => fmtDate(context, 'd MMM', d);
    return PopScope(
      canPop: !s.hasPicks || _leaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          return;
        }
        await _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: context.tr('Close', 'إغلاق'), icon: const Icon(Icons.close), onPressed: _leave),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('Plan the week', 'خطط الأسبوع')),
            Text('${df(_week)} - ${df(addDays(_week, 6))}', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        body: !s.isReady
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                _StepIndicator(step: s.step),
                Expanded(child: s.reviewing ? _Review(week: _week, confirming: _confirming, onConfirm: _confirm) : _Cards(state: s)),
              ]),
      ),
    );
  }
}

// ------------------------------------------------------------------------------ step indicator

class _StepIndicator extends StatelessWidget {
  final int step;
  const _StepIndicator({required this.step});

  @override
  Widget build(BuildContext context) {
    final labels = [context.tr('Dinners', 'العشا'), context.tr('Breakfasts', 'الفطار'), context.tr('Review', 'مراجعة')];
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) Expanded(child: Divider(color: i <= step ? cs.primary : cs.outlineVariant, thickness: 2)),
          Semantics(
            label: context.tr('Step ${i + 1} of 3: ${labels[i]}', 'خطوة ${i + 1} من 3: ${labels[i]}'),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: i <= step ? cs.primary : cs.surfaceContainerHighest,
                child: i < step
                    ? Icon(Icons.check, size: 14, color: cs.onPrimary)
                    : Text('${i + 1}', style: TextStyle(fontSize: 12, color: i == step ? cs.onPrimary : cs.onSurfaceVariant)),
              ),
              const SizedBox(width: 6),
              Text(labels[i], style: TextStyle(fontWeight: i == step ? FontWeight.w700 : FontWeight.w400)),
            ]),
          ),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------------------------ cards (steps 1-2)

class _Cards extends ConsumerWidget {
  final SwipeState state;
  const _Cards({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deck = state.deck!;
    final ctl = ref.read(swipeControllerProvider.notifier);
    final phase = deck.phase;
    final card = deck.currentCard;
    final dinnerPhase = phase == DeckPhase.dinners;

    Widget body;
    if (phase == DeckPhase.done) {
      body = _DonePanel(deck: deck);
    } else if (card == null) {
      body = _ExhaustedPanel(deck: deck);
    } else {
      body = _CardStack(
        key: ValueKey('${phase.name}-${card.id}'),
        dish: card,
        isNew: dinnerPhase ? deck.isNewDinner(card) : deck.isNewBreakfast(card),
        stock: dinnerPhase ? deck.stockOf(card.id) : 0,
        onSwiped: (d) {
          switch (d) {
            case SwipeDir.yes:
              ctl.yes(card.id);
            case SwipeDir.no:
              ctl.no(card.id);
            case SwipeDir.never:
              ctl.never(card.id);
              final messenger = ScaffoldMessenger.of(context);
              showUndoSnackBar(messenger, SnackBar(
                content: Text(context.tr('Never offer again: ${dishTitle(context, card)}', 'مش هنعرضه تاني أبدا: ${dishTitle(context, card)}')),
                action: SnackBarAction(label: context.tr('Undo', 'تراجع'), onPressed: ctl.undo),
                persist: false,
                behavior: SnackBarBehavior.floating,
                // above the Not this week / Never / Yes row, so the next tap is never blocked
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 100),
                duration: const Duration(seconds: 4),
              ));
          }
        },
      );
    }

    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(children: [
            _ProgressRow(deck: deck, dinnerPhase: dinnerPhase),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
              child: Row(children: [
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: deck.canUndo ? ctl.undo : null,
                  icon: const Icon(Icons.undo),
                  label: Text(context.tr('Undo', 'تراجع')),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: ctl.autoFillAll,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(context.tr('Let the app choose', 'سيب التطبيق يختار')),
                ),
              ]),
            ),
            Expanded(child: body),
          ]),
        ),
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  final SwipeDeck deck;
  final bool dinnerPhase;
  const _ProgressRow({required this.deck, required this.dinnerPhase});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!dinnerPhase) {
      final n = deck.acceptedBreakfastIds.length;
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 2),
        child: Wrap(spacing: 6, children: [
          Chip(label: Text(context.tr('Breakfasts $n/${deck.breakfastTarget}', 'فطار $n/${deck.breakfastTarget}'))),
        ]),
      );
    }
    final exhausted = deck.exhaustedNeeds;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 2),
      child: Wrap(spacing: 6, runSpacing: 0, children: [
        for (final p in deck.progress)
          Chip(
            visualDensity: VisualDensity.compact,
            backgroundColor: p.full ? AppColors.herb.withValues(alpha: 0.18) : (exhausted.contains(p.need) ? AppColors.saffron.withValues(alpha: 0.25) : cs.surfaceContainerHighest),
            label: Text('${needLabel(context, p.need)} ${p.filled}/${p.target}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ]),
    );
  }
}

class _ExhaustedPanel extends ConsumerWidget {
  final SwipeDeck deck;
  const _ExhaustedPanel({required this.deck});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(swipeControllerProvider.notifier);
    final need = deck.exhaustedNeeds.firstOrNull;
    if (need == null) return const SizedBox();
    final name = needLabelLower(context, need);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.layers_clear_outlined, size: 40),
              const SizedBox(height: 12),
              Text(context.tr('No more $name dishes to show', 'مفيش أطباق $name تانية نعرضها'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              if (!deck.isRelaxed(need))
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: OutlinedButton.icon(onPressed: () => ctl.relax(need), icon: const Icon(Icons.unfold_more), label: Text(context.tr('Show more $name', 'وريني $name أكتر'))),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(onPressed: () => ctl.autoFillNeed(need), icon: const Icon(Icons.auto_awesome), label: Text(context.tr('Let the app choose', 'سيب التطبيق يختار'))),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DonePanel extends ConsumerWidget {
  final SwipeDeck deck;
  const _DonePanel({required this.deck});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(swipeControllerProvider.notifier);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle, size: 44, color: AppColors.herb),
              const SizedBox(height: 12),
              Text(context.tr('All picked', 'خلصت الاختيارات'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                context.tr('${deck.acceptedDinnerIds.length} dinners and ${deck.acceptedBreakfastIds.length} breakfasts. The app puts them on the right days.',
                    '${deck.acceptedDinnerIds.length} عشا و${deck.acceptedBreakfastIds.length} فطار. التطبيق هيوزعهم على الأيام المناسبة.'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (deck.canAddBreakfastSlot)
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: OutlinedButton.icon(onPressed: ctl.addBreakfastSlot, icon: const Icon(Icons.add), label: Text(context.tr('Add a third breakfast', 'ضيف فطار تالت'))),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 64,
                child: FilledButton.icon(onPressed: ctl.toReview, icon: const Icon(Icons.fact_check_outlined), label: Text(context.tr('Review the week', 'راجع الأسبوع'))),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One draggable card with its three big buttons.
class _CardStack extends StatefulWidget {
  final Dish dish;
  final bool isNew;
  final int stock;
  final void Function(SwipeDir) onSwiped;
  const _CardStack({super.key, required this.dish, required this.isNew, this.stock = 0, required this.onSwiped});

  @override
  State<_CardStack> createState() => _CardStackState();
}

class _CardStackState extends State<_CardStack> with SingleTickerProviderStateMixin {
  static const _threshold = 110.0;
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Offset _drag = Offset.zero;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  SwipeDir? _flying;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  SwipeDir? _dirOf(Offset o) {
    if (o.dy > _threshold && o.dy.abs() > o.dx.abs()) return SwipeDir.never;
    if (o.dx > _threshold) return SwipeDir.yes;
    if (o.dx < -_threshold) return SwipeDir.no;
    return null;
  }

  void _fling(SwipeDir d) {
    if (_flying != null) return;
    final size = MediaQuery.sizeOf(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _flying = d;
      widget.onSwiped(d);
      return;
    }
    _flying = d;
    _from = _drag;
    _to = switch (d) {
      SwipeDir.yes => Offset(size.width * 1.3, _drag.dy),
      SwipeDir.no => Offset(-size.width * 1.3, _drag.dy),
      SwipeDir.never => Offset(_drag.dx, size.height),
    };
    _anim.forward(from: 0).whenComplete(() {
      if (mounted) widget.onSwiped(d);
    });
  }

  Offset get _pos => _flying == null ? _drag : Offset.lerp(_from, _to, Curves.easeIn.transform(_anim.value))!;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return Column(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, child) {
                final p = _pos;
                final angle = (p.dx / c.maxWidth).clamp(-1.0, 1.0) * 0.25;
                final dir = _flying ?? _dirOf(p) ?? _leaning(p);
                final strength = _flying != null ? 1.0 : (_progressOf(p, dir)).clamp(0.0, 1.0);
                return Transform.translate(
                  offset: p,
                  child: Transform.rotate(
                    angle: angle,
                    child: Stack(fit: StackFit.expand, children: [
                      child!,
                      if (dir != null && strength > 0.05) IgnorePointer(child: _Tint(dir: dir, strength: strength)),
                    ]),
                  ),
                );
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: _flying != null ? null : (u) => setState(() => _drag += u.delta),
                onPanEnd: _flying != null
                    ? null
                    : (_) {
                        final d = _dirOf(_drag);
                        if (d != null) {
                          _fling(d);
                        } else {
                          setState(() => _drag = Offset.zero);
                        }
                      },
                child: _DishCardFace(dish: widget.dish, isNew: widget.isNew, stock: widget.stock),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 12),
          child: Row(children: [
            Expanded(child: _BigButton(icon: Icons.close, label: context.tr('Not this week', 'مش الأسبوع ده'), color: AppColors.chili, onTap: () => _fling(SwipeDir.no))),
            const SizedBox(width: 8),
            Expanded(child: _BigButton(icon: Icons.block, label: context.tr('Never', 'أبدا'), color: Colors.blueGrey, onTap: () => _fling(SwipeDir.never))),
            const SizedBox(width: 8),
            Expanded(child: _BigButton(icon: Icons.check, label: context.tr('Yes', 'أيوه'), color: AppColors.herb, onTap: () => _fling(SwipeDir.yes), filled: true)),
          ]),
        ),
      ]);
    });
  }

  SwipeDir? _leaning(Offset o) {
    if (o.dy > o.dx.abs() && o.dy > 0) return SwipeDir.never;
    if (o.dx > 0) return SwipeDir.yes;
    if (o.dx < 0) return SwipeDir.no;
    return null;
  }

  double _progressOf(Offset o, SwipeDir? d) => switch (d) {
        SwipeDir.yes => o.dx / _threshold,
        SwipeDir.no => -o.dx / _threshold,
        SwipeDir.never => o.dy / _threshold,
        null => 0,
      };
}

class _Tint extends StatelessWidget {
  final SwipeDir dir;
  final double strength;
  const _Tint({required this.dir, required this.strength});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (dir) {
      SwipeDir.yes => (AppColors.herb, Icons.check_circle),
      SwipeDir.no => (AppColors.chili, Icons.cancel),
      SwipeDir.never => (Colors.blueGrey, Icons.block),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: color.withValues(alpha: 0.45 * strength), borderRadius: BorderRadius.circular(AppSpace.radius)),
      child: Center(child: Icon(icon, size: 96, color: Colors.white.withValues(alpha: strength))),
    );
  }
}

class _BigButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;
  const _BigButton({required this.icon, required this.label, required this.color, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final child = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 26),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ]);
    const size = Size.fromHeight(68);
    return SizedBox(
      height: 68,
      child: filled
          ? FilledButton(style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppColors.onColor(color), minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: 4)), onPressed: onTap, child: child)
          : OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: color, side: BorderSide(color: color), minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: 4)),
              onPressed: onTap,
              child: child),
    );
  }
}

class _DishCardFace extends StatelessWidget {
  final Dish dish;
  final bool isNew;
  final int stock;
  const _DishCardFace({required this.dish, required this.isNew, this.stock = 0});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final him = dish.kcalPerPortion == null ? null : himPlate(dish);
    final minutes = dish.activeMin;
    // R7-U4: the card has an accessible name: the dish, its protein and its time
    final semLabel = [
      dishTitle(context, dish),
      if (dish.proteinType != null) tlabel(context, dish.proteinType!),
      if (minutes != null) context.tr('$minutes min active', '$minutes دقيقة شغل فعلي'),
    ].join(', ');
    return Semantics(
      container: true,
      label: semLabel,
      child: Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: LayoutBuilder(builder: (context, c) {
        final photoH = (c.maxHeight * 0.5).clamp(120.0, 360.0);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: photoH,
            child: Stack(fit: StackFit.expand, children: [
              DishPhoto(dishId: dish.id, proteinType: dish.proteinType, aspectRatio: c.maxWidth / photoH, radius: 0),
              if (stock > 0)
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: Container(
                    key: const ValueKey('in-freezer-marker'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.herb, borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.ac_unit_rounded, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        context.tr(stock == 1 ? 'In freezer · 1 bag' : 'In freezer · $stock bags', stock == 1 ? 'في الفريزر · كيس' : 'في الفريزر · $stock أكياس'),
                        style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ]),
                  ),
                ),
              if (isNew)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.saffron, borderRadius: BorderRadius.circular(12)),
                    child: Text(context.tr('New', 'جديد'), style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black87)),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(dishTitle(context, dish), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (dish.proteinType != null) Chip(visualDensity: VisualDensity.compact, label: Text(tlabel(context, dish.proteinType!))),
                    if (minutes != null)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.timer_outlined, size: 16),
                        const SizedBox(width: 4),
                        Text(context.tr('$minutes min active', '$minutes دقيقة شغل فعلي')),
                      ]),
                    HeatDots(dish.heat, size: 12),
                  ]),
                  if (him != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      context.tr('${dish.mealType == 'dinner' ? 'His dinner share' : 'His share'}: ${fmtInt(context, him.kcal)} kcal · ${fmtInt(context, him.proteinG)} g protein', '${dish.mealType == 'dinner' ? 'نصيبه من العشا' : 'نصيبه'}: ${fmtInt(context, him.kcal)} سعرة · ${fmtInt(context, him.proteinG)} جم بروتين'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.him, fontWeight: FontWeight.w600),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ]);
      }),
    ));
  }
}

// ------------------------------------------------------------------------------ review (step 3)

class _Review extends ConsumerWidget {
  final DateTime week;
  final bool confirming;
  final VoidCallback onConfirm;
  const _Review({required this.week, required this.confirming, required this.onConfirm});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(swipeControllerProvider);
    final ctl = ref.read(swipeControllerProvider.notifier);
    final ctx = s.ctx!;
    final dishById = {for (final d in ctx.dishes) d.id: d};
    final days = [for (var i = 0; i < 7; i++) addDays(week, i)];
    final now = ref.watch(clockProvider);

    // the week as the planner will see it: kept entries + the picks
    final entries = <PlanEntry>[
      ...s.locked,
      for (final e in s.dinners.entries) _virtual(e.key, 'dinner', e.value, s.carbDays.contains(e.key), now),
      for (final e in s.breakfasts.entries) _virtual(e.key, 'breakfast', e.value, false, now),
      for (final e in s.snacks.entries) _virtual(e.key, 'snack', e.value, false, now),
    ];
    final swim = ctx.input.swimDays;
    final issues = [...checkWeek(entries, ctx.dishes, swimDays: swim), ...proteinIssues(entries, dishById, ctx.people, today: planClock())]..sort(compareIssues);
    final rhythm = weekRhythm(entries, ctx.dishes);
    final worst = issues.isEmpty ? null : issues.first.severity;
    final color = worst == null ? AppColors.herb : severityColor(worst);

    return SafeArea(
      top: false,
      child: Column(children: [
        Material(
          color: color.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(worst == null ? Icons.check_circle : severityIcon(worst), color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.isArabic ? '${rhythm.summaryAr} · ${rhythm.carbDays} يوم نشويات' : '${rhythm.summary} · ${rhythm.carbDays} carb day${rhythm.carbDays == 1 ? '' : 's'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            children: [
              for (final i in issues.where((i) => i.severity != Severity.info)) _issueTile(context, ref, i, entries, s),
              _BreakfastNote(deck: s.deck!, count: s.breakfasts.values.toSet().length, onAdd: () {
                ctl.addBreakfastSlot();
                ctl.backToCards();
              }),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(context.tr('Long-press a dinner and drag it onto another day to swap, or use the swap button.', 'اضغط مطولا على العشا واسحبه على يوم تاني للتبديل، أو استخدم زر التبديل.'),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
              for (final d in days)
                _ReviewDay(
                  day: d,
                  state: s,
                  dishById: dishById,
                  entries: entries.where((e) => e.day == d).toList(),
                  onSwap: (other) => ctl.swapDinners(d, other),
                  onReplace: (id) => ctl.replaceDinner(d, id),
                  onCarb: () {
                    if (!ctl.toggleCarb(d)) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Already 3 carb days this week. Remove one first.', 'فيه 3 أيام نشويات الأسبوع ده. شيل واحد الأول.'))));
                    }
                  },
                ),
            ],
          ),
        ),
        if (prepDayStarted(now, week))
          Material(
            color: AppColors.saffron.withValues(alpha: 0.22),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                const Icon(Icons.info_outline, color: AppColors.saffron, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('Prep day has started: tasks from the past session move to a catch-up', 'يوم التحضير بدأ: مهام الجلسة اللي عدّت هتتنقل لجلسة تعويض'),
                    key: const ValueKey('prep-day-started'),
                  ),
                ),
              ]),
            ),
          ),
        Material(
          elevation: 6,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
            child: Row(children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
                onPressed: confirming ? null : ctl.backToCards,
                icon: const Icon(Icons.arrow_back),
                label: Text(context.tr('Back', 'رجوع')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: confirming ? null : onConfirm,
                    icon: confirming ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_circle_outline),
                    label: Text(context.tr('Confirm week', 'أكد الأسبوع')),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// A protein shortfall tile with a one-tap fix: add the best protein snack, else swap the dinner.
  Widget _issueTile(BuildContext context, WidgetRef ref, RuleIssue i, List<PlanEntry> entries, SwipeState s) {
    if (i.code != 'protein_short' || i.day == null || i.personId == null) return IssueTile(i);
    final ctx = s.ctx!;
    final ing = ref.read(ingredientMapProvider);
    final comps = ref.read(componentMapProvider);
    final fix = clearingProteinFix(
      avoid: ctx.input.lastWeekIds,
      day: i.day!,
      personId: i.personId!,
      weekEntries: entries,
      dishes: ctx.dishes,
      people: ctx.people,
      allowed: (d) => !hasBlock(checkDish(d, people: ctx.people, ingredients: ing, components: comps)) && fridgeLifeOk(d, i.day!),
    );
    if (fix == null) return IssueTile(i, note: noFixLeftText(context));
    final ctl = ref.read(swipeControllerProvider.notifier);
    final prevSnack = s.snacks[fix.day];
    return IssueTile(
      i,
      fixLabel: fixButtonLabel(context, fix),
      onFix: () => runFix(
        context,
        fix,
        apply: () async {
          if (fix.isSnack) {
            ctl.setSnack(fix.day, fix.snack!.id);
          } else {
            ctl.replaceDinner(fix.day, fix.swapTo!.id);
          }
        },
        undo: () async {
          if (fix.isSnack) {
            prevSnack == null ? ctl.clearSnack(fix.day) : ctl.setSnack(fix.day, prevSnack);
          } else {
            ctl.replaceDinner(fix.day, fix.swapFrom!.id);
          }
        },
      ),
    );
  }

  static PlanEntry _virtual(DateTime day, String slot, String dishId, bool carb, DateTime now) =>
      PlanEntry(id: 'v-$slot-$day', updatedAt: now, deleted: false, day: day, slot: slot, dishId: dishId, carbDay: carb, status: 'planned');
}

class _ReviewDay extends StatelessWidget {
  final DateTime day;
  final SwipeState state;
  final Map<String, Dish> dishById;
  final List<PlanEntry> entries;
  final void Function(DateTime other) onSwap;
  final void Function(String dishId) onReplace;
  final VoidCallback onCarb;
  const _ReviewDay({required this.day, required this.state, required this.dishById, required this.entries, required this.onSwap, required this.onReplace, required this.onCarb});

  PlanEntry? _e(String slot) => entries.where((e) => e.slot == slot).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final dinnerE = _e('dinner');
    final bfE = _e('breakfast');
    final dinner = dinnerE?.dishId == null ? null : dishById[dinnerE!.dishId];
    final bf = bfE?.dishId == null ? null : dishById[bfE!.dishId];
    final isPast = day.isBefore(planClock());
    final isLocked = isPast || (dinnerE != null && dinnerE.status != 'planned');
    final carb = state.carbDays.contains(day) || (dinnerE?.carbDay ?? false);
    final himPerson = state.ctx!.people.where((x) => x.id == 'him').firstOrNull;
    final herPerson = state.ctx!.people.where((x) => x.id == 'her').firstOrNull;
    final him = himPerson == null ? const PlateNumbers(0, 0) : dayTotals(entries, dishById, himPerson);
    final her = herPerson == null ? const PlateNumbers(0, 0) : dayTotals(entries, dishById, herPerson);
    final herUnder = herPerson == null ? null : kcalUnder(entries, dishById, herPerson);
    final himJ = himPerson == null ? null : judgedProtein(entries, dishById, himPerson);
    final herJ = herPerson == null ? null : judgedProtein(entries, dishById, herPerson);
    final snackSfx = ((himJ?.reserveSnack ?? false) || (herJ?.reserveSnack ?? false)) ? context.tr(' (with a snack)', ' (مع سناك)') : '';
    final himK = him.kcal, himP = himJ?.proteinG ?? 0.0, herK = her.kcal, herP = herJ?.proteinG ?? 0.0;
    final label = fmtDate(context, 'EEEE d MMM', day);

    Widget dinnerTile() => Row(children: [
          if (dinner != null) DishPhoto(dishId: dinner.id, proteinType: dinner.proteinType, size: 56),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(dinner == null ? context.tr('No dinner', 'مفيش عشا') : dishTitle(context, dinner), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (dinner != null)
                Text(
                  [
                    if (dinner.proteinType != null) tlabel(context, dinner.proteinType!),
                    if (dinner.activeMin != null) context.tr('${dinner.activeMin} min', '${dinner.activeMin} دقيقة'),
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ]),
          ),
          if (isLocked)
            Icon(Icons.lock_outline, color: Theme.of(context).colorScheme.outline)
          else if (dinner != null) ...[
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: context.tr('Swap with another day', 'بدّل مع يوم تاني'),
              icon: const Icon(Icons.swap_vert),
              onPressed: () => _pickSwap(context),
            ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: context.tr('Replace this dinner', 'غيّر العشا ده'),
              icon: const Icon(Icons.find_replace),
              onPressed: () => _pickReplacement(context, dinner),
            ),
          ],
        ]);

    final tile = isLocked || dinner == null
        ? dinnerTile()
        : DragTarget<DateTime>(
            onWillAcceptWithDetails: (d) => d.data != day,
            onAcceptWithDetails: (d) => onSwap(d.data),
            builder: (context, cand, _) => Container(
              decoration: cand.isEmpty ? null : BoxDecoration(border: Border.all(color: AppColors.herb, width: 2), borderRadius: BorderRadius.circular(8)),
              child: LongPressDraggable<DateTime>(
                data: day,
                feedback: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(padding: const EdgeInsets.all(12), child: Text(dishTitle(context, dinner), style: const TextStyle(fontWeight: FontWeight.w700))),
                ),
                childWhenDragging: Opacity(opacity: 0.35, child: dinnerTile()),
                child: dinnerTile(),
              ),
            ),
          );

    final card = Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
            if (isPast) Chip(visualDensity: VisualDensity.compact, label: Text(context.tr('Past', 'عدّى'))),
            if (!isLocked && dinner != null)
              FilterChip(
                label: Text(context.tr('Carb day', 'يوم نشويات')),
                selected: carb,
                onSelected: (_) => onCarb(),
              )
            else if (carb)
              Chip(label: Text(context.tr('Carb day', 'يوم نشويات'))),
          ]),
          if (bf != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(context.tr('Breakfast: ${dishTitle(context, bf)}', 'الفطار: ${dishTitle(context, bf)}'), style: Theme.of(context).textTheme.bodySmall),
            ),
          if (_e('snack')?.dishId != null && dishById[_e('snack')!.dishId] != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(context.tr('Snack: ${dishTitle(context, dishById[_e('snack')!.dishId]!)}', 'سناك: ${dishTitle(context, dishById[_e('snack')!.dishId]!)}'), style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 4),
          tile,
          if (himK > 0 || herK > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 12, children: [
                Text(context.tr('${personLabelById(context, 'him')} ${fmtInt(context, himK)} kcal · ${fmtInt(context, himP)} g$snackSfx', '${personLabelById(context, 'him')} ${fmtInt(context, himK)} سعرة · ${fmtInt(context, himP)} جم$snackSfx'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.him)),
                Text(context.tr('${personLabelById(context, 'her')} ${fmtInt(context, herK)} kcal · ${fmtInt(context, herP)} g$snackSfx', '${personLabelById(context, 'her')} ${fmtInt(context, herK)} سعرة · ${fmtInt(context, herP)} جم$snackSfx'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.her)),
              ]),
            ),
          if (herUnder != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                context.tr(
                  '${personLabelById(context, 'her')} is about ${fmtInt(context, herUnder)} kcal under ${fmtInt(context, herPerson?.kcalMin ?? defaultHerKcalMin)}: add a snack or her carb side',
                  '${personLabelById(context, 'her')} ناقصها حوالي ${fmtInt(context, herUnder)} سعرة عن ${fmtInt(context, herPerson?.kcalMin ?? defaultHerKcalMin)}: زوّدي سناك أو النشويات بتاعتها',
                ),
                key: const ValueKey('her-kcal-hint'),
                style: const TextStyle(fontSize: 12, color: AppColors.saffron),
              ),
            ),
        ]),
      ),
    );
    return isPast ? Opacity(opacity: 0.5, child: card) : card;
  }

  Future<void> _pickSwap(BuildContext context) async {
    final others = [for (final e in state.dinners.entries) if (e.key != day) e];
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final e in others)
            ListTile(
              minTileHeight: 56,
              title: Text(fmtDate(c, 'EEEE d MMM', e.key)),
              subtitle: Text(dishById[e.value] == null ? '' : dishTitle(context, dishById[e.value]!)),
              onTap: () => popOnce(c, e.key),
            ),
        ]),
      ),
    );
    if (picked != null) onSwap(picked);
  }

  Future<void> _pickReplacement(BuildContext context, Dish current) async {
    final inUse = state.dinners.values.toSet();
    final same = state.deck!.alternativesFor(current.id, inUse: inUse);
    final any = state.deck!.alternativesFor(current.id, inUse: inUse, anyProtein: true);
    final picked = await showReplaceDinnerSheet(
      context,
      candidates: any,
      suggested: {for (final d in same) d.id},
      currentName: dishTitle(context, current),
    );
    if (picked != null) onReplace(picked);
  }
}

/// "2 breakfasts, alternating": tells the user the repeat is on purpose and offers a third one.
class _BreakfastNote extends StatelessWidget {
  final SwipeDeck deck;
  final int count;
  final VoidCallback onAdd;
  const _BreakfastNote({required this.deck, required this.count, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    final text = count == 1
        ? context.tr('1 breakfast all week. Simple on purpose: prep one batch.', 'فطار واحد طول الأسبوع. بسيط بقصد: تحضير دفعة واحدة.')
        : context.tr('$count breakfasts, alternating. Simple on purpose: fewer batches to prep.', '$count فطارات بالتبادل. بسيط بقصد: دفعات أقل في التحضير.');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          const Icon(Icons.free_breakfast_outlined),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
          if (deck.canAddBreakfastSlot)
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: onAdd,
              child: Text(context.tr('Add a 3rd', 'ضيف تالت')),
            ),
        ]),
      ),
    );
  }
}


