// Riverpod state of the swipe flow. It lives outside the screen, so rotating the phone or
// sending the app to the background keeps the picks; leaving mid-way asks "Discard picks?".
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/providers.dart';
import '../../shop/shop_repository.dart' show shopUiProvider;
import '../rules/auto_plan.dart';
import 'swipe_deck.dart';
import 'swipe_repository.dart';

class SwipeState {
  final DateTime? week;
  final bool loading;
  final DraftContext? ctx;
  final SwipeDeck? deck;

  /// Non-planned entries (cooked, skipped, eaten out) of the week: they stay as they are.
  final List<PlanEntry> locked;

  /// True once the user opened the review (step 3); it holds the editable assignment.
  final bool reviewing;
  final Map<DateTime, String> dinners;
  final Map<DateTime, String> breakfasts;
  final Set<DateTime> carbDays;

  /// Bumped on every change so listeners rebuild (the deck object is mutable).
  final int version;
  const SwipeState({
    this.week,
    this.loading = false,
    this.ctx,
    this.deck,
    this.locked = const [],
    this.reviewing = false,
    this.dinners = const {},
    this.breakfasts = const {},
    this.carbDays = const {},
    this.version = 0,
  });

  bool get isReady => deck != null && !loading;

  /// 0 dinners, 1 breakfasts, 2 review.
  int get step => reviewing ? 2 : (deck == null ? 0 : (deck!.phase == DeckPhase.dinners ? 0 : 1));

  /// Anything picked that would be lost.
  bool get hasPicks => deck != null && (deck!.canUndo || reviewing);

  SwipeState copy({
    bool? loading,
    bool? reviewing,
    Map<DateTime, String>? dinners,
    Map<DateTime, String>? breakfasts,
    Set<DateTime>? carbDays,
  }) =>
      SwipeState(
        week: week,
        loading: loading ?? this.loading,
        ctx: ctx,
        deck: deck,
        locked: locked,
        reviewing: reviewing ?? this.reviewing,
        dinners: dinners ?? this.dinners,
        breakfasts: breakfasts ?? this.breakfasts,
        carbDays: carbDays ?? this.carbDays,
        version: version + 1,
      );
}

class SwipeController extends Notifier<SwipeState> {
  @override
  SwipeState build() => const SwipeState();

  /// Starts (or resumes) the deck of [week]. A deck already running for that week is kept.
  Future<void> open(DateTime week, {int? seed}) async {
    final w = dateOnly(week);
    if (state.week == w && (state.loading || state.hasPicks)) return;
    state = SwipeState(week: w, loading: true, version: state.version + 1);
    final db = ref.read(dbProvider);
    final repo = SwipeRepository(db);
    final entries = await repo.weekEntries(w);
    final locked = entries.where((e) => e.status != 'planned').toList();
    final ctx = await loadDraftContext(db, w, lockedIds: {for (final e in locked) e.id}, persistHouseSet: false);
    if (state.week != w) return; // discarded or switched while loading
    final deck = SwipeDeck(ctx.input, triedDishIds: ctx.triedDishIds, newDinnerBudget: ctx.newDinnerBudget, seed: seed ?? DateTime.now().millisecondsSinceEpoch & 0xffff);
    state = SwipeState(week: w, ctx: ctx, deck: deck, locked: locked, version: state.version + 1);
  }

  void discard() => state = SwipeState(version: state.version + 1);

  void _bump() => state = state.copy();

  void yes(String id) {
    state.deck!.yes(id);
    _bump();
  }

  void no(String id) {
    state.deck!.no(id);
    _bump();
  }

  void never(String id) {
    state.deck!.never(id);
    _bump();
  }

  void undo() {
    if (state.reviewing) {
      state = state.copy(reviewing: false);
      return;
    }
    state.deck!.undo();
    _bump();
  }

  void relax(ProteinNeed n) {
    state.deck!.relax(n);
    _bump();
  }

  void addBreakfastSlot() {
    state.deck!.addBreakfastSlot();
    _bump();
  }

  /// "Let the app choose" for everything left; then straight to the review.
  void autoFillAll() {
    state.deck!.autoFill();
    toReview();
  }

  void autoFillNeed(ProteinNeed n) {
    state.deck!.autoFillNeed(n);
    _bump();
  }

  void toReview() {
    final r = state.deck!.assignWeek();
    state = state.copy(reviewing: true, dinners: r.dinners, breakfasts: r.breakfasts, carbDays: r.carbDays);
  }

  void backToCards() => state = state.copy(reviewing: false);

  /// Swap the dinners of two days (carb flags stay with the day).
  void swapDinners(DateTime a, DateTime b) {
    final m = {...state.dinners};
    final x = m[a], y = m[b];
    if (x == null || y == null) return;
    m[a] = y;
    m[b] = x;
    state = state.copy(dinners: m);
  }

  void replaceDinner(DateTime day, String dishId) {
    state = state.copy(dinners: {...state.dinners, day: dishId});
  }

  void toggleCarb(DateTime day) {
    final c = {...state.carbDays};
    if (!c.remove(day)) c.add(day);
    state = state.copy(carbDays: c);
  }

  Future<ConfirmResult> confirm() async {
    final s = state;
    final res = await ref.read(swipeRepositoryProvider).confirm(
          s.week!,
          dinners: s.dinners,
          breakfasts: s.breakfasts,
          carbDays: s.carbDays,
          neverIds: s.deck!.neverIds,
          includeBuffer: ref.read(shopUiProvider).buffer,
        );
    discard();
    return res;
  }
}

final swipeControllerProvider = NotifierProvider<SwipeController, SwipeState>(SwipeController.new);

/// Used by the planner screen to open the swipe flow on the viewed week.
String swipeRoute(DateTime week) {
  final w = dateOnly(week);
  return '/plan/swipe?week=${w.year.toString().padLeft(4, '0')}-${w.month.toString().padLeft(2, '0')}-${w.day.toString().padLeft(2, '0')}';
}
