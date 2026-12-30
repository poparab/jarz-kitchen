// Swipe deck: pure logic behind "swipe to plan the week" (no Flutter imports).
//
// The deck shows one dinner at a time, interleaving the weekly protein rhythm
// (3 chicken / 2 red / 1 fish / 1 shrimp minus what locked dinners already cover), then
// breakfasts. Every state is DERIVED from the action history, so `undo()` is just "pop".
// The candidate pools, scores and caps all come from auto_plan.dart (`DraftInput`,
// `dinnerScore`, `needOfDish`...); `assignWeek()` hands ONLY the accepted dishes to
// `chooseWeek`, so the existing day rules decide which dish goes on which day.
import '../rules/calorie_mode.dart';
import 'dart:math';

import '../../../core/db/database.dart';
import '../../prep/prep_constants.dart' show weeknightMaxActiveMin, weeknightPreferredActiveMin;
import '../../prep/prep_list.dart' show isAssembly;
import '../rules/auto_plan.dart';
import '../rules/breakfast_rules.dart';

enum DeckPhase { dinners, breakfasts, done }

enum DeckActionKind { yes, no, never, relax, extra }

class DeckAction {
  final DeckActionKind kind;
  final DeckPhase phase;
  final String? dishId;

  /// Rhythm slot a `relax` or `extra` action belongs to.
  final ProteinNeed? need;
  const DeckAction(this.kind, this.phase, {this.dishId, this.need});
}

class NeedProgress {
  final ProteinNeed need;
  final int filled;
  final int target;
  const NeedProgress(this.need, this.filled, this.target);
  bool get full => filled >= target;
}

class SwipeDeck {
  final DraftInput input;

  /// Dishes cooked or rated before. A dinner is "new" when its status is `want_to_try` and it is
  /// not in this set; established dishes (active/keep/tweak) are never new.
  final Set<String> triedDishIds;
  final int newDinnerBudget;
  final int seed;

  /// Breakfasts to pick (2 by default, 3 after `addBreakfastSlot`). Never-tried ones are limited
  /// by the existing novelty budget, but at least enough to reach the target (as in `chooseWeek`).
  int _breakfastTarget;

  late final Map<String, Dish> _dinnerById;
  late final int _openDinnerDays;
  late final Map<ProteinNeed, int> _targets;
  late final Map<ProteinNeed, List<Dish>> _ranked;
  late final Map<ProteinNeed, int> _assemblyCount;
  late final Map<String, double> _score;
  late final List<Dish> _bfRanked;
  late final int _openBreakfastDays;
  late final int _limitedLocked;
  late final int _wantLocked;

  final List<DeckAction> _history = [];

  SwipeDeck(
    this.input, {
    this.triedDishIds = const {},
    this.seed = 0,
    this.newDinnerBudget = 2,
    int breakfastTarget = 2,
  }) : _breakfastTarget = breakfastTarget {
    final rng = Random(seed);
    _dinnerById = {for (final d in input.dinners) d.id: d};
    _openDinnerDays = 7 - input.lockedDinnerDish.length;
    _openBreakfastDays = 7 - input.lockedBreakfastDays.length;

    // rhythm minus what locked dinners already cover (same bookkeeping as chooseWeek)
    final need = [...rhythmNeeds];
    var limited = 0, want = 0;
    for (final id in input.lockedDinnerDish.values) {
      final d = _dinnerById[id];
      if (d == null) continue;
      need.remove(needOfDish(d));
      if (isLimitedFish(d)) limited++;
      if (d.status == 'want_to_try') want++;
    }
    // fewer open days than rhythm slots (past days of the week, locked days): shrink the rhythm
    final fit = trimNeeds(need, _openDinnerDays);
    need
      ..clear()
      ..addAll(fit);
    _limitedLocked = limited;
    _wantLocked = want;
    _targets = {for (final n in _rhythmKinds) n: need.where((x) => x == n).length};

    final lockedIds = input.lockedDinnerDish.values.toSet();
    final sorted = [...input.dinners]..sort((a, b) => a.id.compareTo(b.id));
    _score = {for (final d in sorted) d.id: dinnerScore(input, d) + rng.nextDouble() * 0.6};
    _ranked = {
      for (final n in _rhythmKinds)
        n: [
          for (final d in sorted)
            if (needMatches(d, n) && !lockedIds.contains(d.id)) d
        ]..sort((a, b) {
            final r = (input.recentIds.contains(a.id) ? 1 : 0).compareTo(input.recentIds.contains(b.id) ? 1 : 0);
            if (r != 0) return r;
            // unclaimed commissary stock first (the planner scores it +0.8; the deck must not bury it under noise)
            final st = (stockOf(b.id) > 0 ? 1 : 0).compareTo(stockOf(a.id) > 0 ? 1 : 0);
            return st != 0 ? st : _score[b.id]!.compareTo(_score[a.id]!);
          }),
    };
    _assemblyCount = {for (final n in _rhythmKinds) n: _ranked[n]!.where(isAssembly).length};
    _relaxed = {for (final n in _rhythmKinds) n: false};

    // breakfasts: new-style ones when any exist (chooseWeek only uses those), else everything
    final v2 = input.breakfasts.where(isBreakfastV2).toList();
    final pool = [...(v2.isNotEmpty ? v2 : input.breakfasts)]..sort((a, b) => a.id.compareTo(b.id));
    double bscore(Dish d) {
      var s = switch (d.status) { 'keep' => 1.0, 'tweak' => -0.3, _ => 0.0 };
      final avg = input.avgStars[d.id];
      if (avg != null) s += (avg - 3) * 0.4;
      s += (input.verdictScore[d.id] ?? 0) * 0.15;
      return s + rng.nextDouble() * 0.6;
    }

    final bs = {for (final d in pool) d.id: bscore(d)};
    _bfRanked = pool..sort((a, b) => bs[b.id]!.compareTo(bs[a.id]!));
  }

  /// Unclaimed frozen commissary bags of [dishId] (shown on its card, ranks it first).
  int stockOf(String dishId) => input.stockedBags[dishId] ?? 0;

  static const _rhythmKinds = [ProteinNeed.chicken, ProteinNeed.red, ProteinNeed.fish, ProteinNeed.shrimp];
  late final Map<ProteinNeed, bool> _relaxed;

  // ---- derived state ------------------------------------------------------------------------

  Iterable<DeckAction> _of(DeckPhase p, DeckActionKind k) => _history.where((a) => a.phase == p && a.kind == k);

  List<String> get acceptedDinnerIds => [
        for (final a in _history)
          if (a.phase == DeckPhase.dinners && (a.kind == DeckActionKind.yes || a.kind == DeckActionKind.extra)) a.dishId!
      ];
  List<String> get acceptedBreakfastIds => [for (final a in _of(DeckPhase.breakfasts, DeckActionKind.yes)) a.dishId!];

  /// Dishes the user said "never" to (all phases). The caller marks them as dropped on confirm.
  Set<String> get neverIds => {for (final a in _history) if (a.kind == DeckActionKind.never) a.dishId!};
  Set<String> get _actedDinners => {
        for (final a in _history)
          if (a.phase == DeckPhase.dinners && a.dishId != null) a.dishId!
      };
  Set<String> get _actedBreakfasts => {
        for (final a in _history)
          if (a.phase == DeckPhase.breakfasts && a.dishId != null) a.dishId!
      };

  bool isNewDinner(Dish d) => d.status == 'want_to_try' && !triedDishIds.contains(d.id);
  bool isNewBreakfast(Dish d) => !input.triedBreakfastIds.contains(d.id);

  List<Dish> get acceptedDinners => [for (final id in acceptedDinnerIds) _dinnerById[id]!];
  List<Dish> get acceptedBreakfasts {
    final byId = {for (final d in input.breakfasts) d.id: d};
    return [for (final id in acceptedBreakfastIds) byId[id]!];
  }

  int _waived(ProteinNeed n) => _history.where((a) => a.kind == DeckActionKind.extra && a.need == n).length;
  int _count(ProteinNeed n) => acceptedDinners.where((d) => needOfDish(d) == n).length;
  int filled(ProteinNeed n) => _count(n) + _waived(n);
  int remaining(ProteinNeed n) => max(0, (_targets[n] ?? 0) - filled(n));

  /// Chicken 2/3 · Red 1/2 · Fish 0/1 · Shrimp 0/1 (needs with a target of 0 are left out).
  List<NeedProgress> get progress => [
        for (final n in _rhythmKinds)
          if ((_targets[n] ?? 0) > 0) NeedProgress(n, min(filled(n), _targets[n]!), _targets[n]!)
      ];

  int get dinnersToPick => _openDinnerDays;
  bool get isDinnerDone => acceptedDinnerIds.length >= _openDinnerDays || _rhythmKinds.every((n) => remaining(n) == 0);

  int get breakfastTarget => _openBreakfastDays == 0 ? 0 : _breakfastTarget;
  bool get isBreakfastDone => acceptedBreakfastIds.length >= breakfastTarget || breakfastQueue.isEmpty;

  /// The user wants a third breakfast in the rotation.
  void addBreakfastSlot() => _breakfastTarget = max(_breakfastTarget, 3);
  bool get canAddBreakfastSlot => _breakfastTarget < 3 && _bfQueue(3).isNotEmpty;

  DeckPhase get phase => !isDinnerDone
      ? DeckPhase.dinners
      : (!isBreakfastDone ? DeckPhase.breakfasts : DeckPhase.done);

  int get _limitedUsed => _limitedLocked + acceptedDinners.where(isLimitedFish).length;
  int get _wantUsed => _wantLocked + acceptedDinners.where((d) => d.status == 'want_to_try').length;

  /// Cards still to show for [n], best first. Level 0 prefers `assembly` dishes (non-assembly only
  /// when fewer than 3 exist), pushes recent ones to the end and caps never-cooked dishes;
  /// after `relax(n)` every dish of that protein is allowed.
  List<Dish> queueFor(ProteinNeed n) {
    final acted = _actedDinners;
    final relaxed = _relaxed[n] ?? false;
    final acceptedD = acceptedDinners;
    // Only ACCEPTED new dishes use the budget: swiping a new dish away must not stop the others.
    final newActed = acceptedD.where(isNewDinner).length;
    final limitedUsed = _limitedUsed, wantUsed = _wantUsed;
    final asmOnly = !relaxed && (_assemblyCount[n] ?? 0) >= 3;
    final out = <Dish>[];
    final variants = _usedVariants(acceptedD);
    for (final d in _ranked[n] ?? const <Dish>[]) {
      if (acted.contains(d.id)) continue;
      if (variantOf(d) case final v? when variants.contains(v)) continue;
      if (isLimitedFish(d) && limitedUsed >= 1) continue;
      if (!relaxed) {
        if (d.status == 'want_to_try' && wantUsed >= newDinnerBudget) continue;
        if (asmOnly && !isAssembly(d)) continue;
        if (isNewDinner(d) && newActed >= newDinnerBudget) continue;
      }
      out.add(d);
    }
    if (!relaxed && !asmOnly) {
      // fallback mode: assembly dishes first, the rest after (stable)
      final stocked = out.where((d) => stockOf(d.id) > 0).toList();
      final rest = out.where((d) => stockOf(d.id) == 0).toList();
      return [...stocked, ...rest.where(isAssembly), ...rest.where((d) => !isAssembly(d))];
    }
    return out;
  }

  /// Variant groups already in the week (accepted or locked dinners): a second dish of the same
  /// group is never offered.
  Set<String> _usedVariants(Iterable<Dish> accepted) => {
        for (final d in accepted) ?variantOf(d),
        for (final id in input.lockedDinnerDish.values) ?(_dinnerById[id] == null ? null : variantOf(_dinnerById[id]!)),
      };

  ProteinNeed? get _lastNeed {
    for (final a in _history.reversed) {
      if (a.phase == DeckPhase.dinners && a.dishId != null && a.kind != DeckActionKind.extra) {
        return needOfDish(_dinnerById[a.dishId]!);
      }
    }
    return null;
  }

  /// Needs that still have open slots, the one with the most open slots first (a tie goes to the
  /// need that was not just shown, so the cards interleave).
  List<ProteinNeed> get openNeeds {
    final last = _lastNeed;
    final open = [for (final n in _rhythmKinds) if (remaining(n) > 0) n];
    open.sort((a, b) {
      final c = remaining(b).compareTo(remaining(a));
      if (c != 0) return c;
      final l = (a == last ? 1 : 0).compareTo(b == last ? 1 : 0);
      return l != 0 ? l : _rhythmKinds.indexOf(a).compareTo(_rhythmKinds.indexOf(b));
    });
    return open;
  }

  /// The dinner card to show now; null when done or when the open needs have no cards left.
  Dish? get currentDinner {
    if (isDinnerDone) return null;
    for (final n in openNeeds) {
      final q = queueFor(n);
      if (q.isNotEmpty) return q.first;
    }
    return null;
  }

  /// Open needs that ran out of cards (the UI offers "show more" / "let the app choose").
  List<ProteinNeed> get exhaustedNeeds => isDinnerDone ? const [] : [for (final n in openNeeds) if (queueFor(n).isEmpty) n];

  List<Dish> get breakfastQueue => _bfQueue(_breakfastTarget);

  List<Dish> _bfQueue(int target) {
    final acted = _actedBreakfasts;
    final tried = _bfRanked.where((d) => !isNewBreakfast(d)).length;
    final budget = max(input.newBreakfastBudget, target - tried);
    final newActed = _bfRanked.where((d) => acted.contains(d.id) && isNewBreakfast(d)).length;
    return [
      for (final d in _bfRanked)
        if (!acted.contains(d.id) && (!isNewBreakfast(d) || newActed < budget)) d
    ];
  }

  Dish? get currentBreakfast => phase == DeckPhase.breakfasts ? breakfastQueue.firstOrNull : null;

  /// The card of the current phase.
  Dish? get currentCard => switch (phase) {
        DeckPhase.dinners => currentDinner,
        DeckPhase.breakfasts => currentBreakfast,
        DeckPhase.done => null,
      };

  bool get canUndo => _history.isNotEmpty;

  // ---- actions ------------------------------------------------------------------------------

  void yes(String dishId) => _record(DeckActionKind.yes, dishId);
  void no(String dishId) => _record(DeckActionKind.no, dishId);

  /// Like `no`, and the dish is reported in [neverIds] so the caller can drop it from the library.
  void never(String dishId) => _record(DeckActionKind.never, dishId);

  void _record(DeckActionKind k, String dishId, {DeckPhase? phase}) {
    final p = phase ?? this.phase;
    if (p == DeckPhase.done) return;
    _history.add(DeckAction(k, p, dishId: dishId));
  }

  /// Reverts the last action (including `never` and `relax`). Returns it, or null when empty.
  DeckAction? undo() {
    if (_history.isEmpty) return null;
    final a = _history.removeLast();
    if (a.kind == DeckActionKind.relax) _relaxed[a.need!] = false;
    return a;
  }

  /// A need ran out of cards: re-admit dishes skipped for the assembly / never-cooked limits.
  /// Returns whether that produced new cards.
  bool isRelaxed(ProteinNeed n) => _relaxed[n] ?? true;

  bool relax(ProteinNeed n) {
    if (_relaxed[n] ?? true) return false;
    _relaxed[n] = true;
    _history.add(DeckAction(DeckActionKind.relax, DeckPhase.dinners, need: n));
    return queueFor(n).isNotEmpty;
  }

  /// "Let the app choose": fills the rest of the dinners (relaxing where needed, then any dish),
  /// and the breakfasts. Each pick is an ordinary action, so `undo()` takes them back one by one.
  void autoFill() {
    for (final n in [...openNeeds]) {
      autoFillNeed(n);
    }
    // anything still open (a protein with no dishes at all): best remaining dish of any protein
    while (!isDinnerDone) {
      final d = _bestAny();
      if (d == null) break;
      final open = openNeeds;
      _history.add(DeckAction(DeckActionKind.extra, DeckPhase.dinners, dishId: d.id, need: open.isEmpty ? null : open.first));
    }
    while (!isBreakfastDone) {
      final d = breakfastQueue.firstOrNull;
      if (d == null) break;
      _record(DeckActionKind.yes, d.id, phase: DeckPhase.breakfasts);
    }
  }

  /// Fills the open slots of one protein with the best cards, relaxing the limits when it runs
  /// dry. If it still lacks dishes, the best dish of any other protein takes the slot.
  void autoFillNeed(ProteinNeed n) {
    while (remaining(n) > 0 && !isDinnerDone) {
      var q = queueFor(n);
      if (q.isEmpty && relax(n)) q = queueFor(n);
      if (q.isEmpty) {
        final d = _bestAny();
        if (d == null) return;
        _history.add(DeckAction(DeckActionKind.extra, DeckPhase.dinners, dishId: d.id, need: n));
        continue;
      }
      _record(DeckActionKind.yes, q.firstWhere((d) => !_overRich(d), orElse: () => q.first).id, phase: DeckPhase.dinners);
    }
  }

  /// Auto-fill only: [d] would be one rich dinner more than the week allows.
  bool _overRich(Dish d) {
    final most = input.maxRichDinners;
    if (most == null || !isRichDinner(d)) return false;
    final locked = [for (final id in input.lockedDinnerDish.values) ?_dinnerById[id]];
    return [...locked, ...acceptedDinners].where(isRichDinner).length >= most;
  }

  Dish? _bestAny() {
    final acted = _actedDinners;
    final locked = input.lockedDinnerDish.values.toSet();
    final limitedUsed = _limitedUsed, wantUsed = _wantUsed;
    Dish? top, rich;
    var topScore = -1e9, richScore = -1e9;
    for (final d in input.dinners) {
      if (acted.contains(d.id) || locked.contains(d.id)) continue;
      if (isLimitedFish(d) && limitedUsed >= 1) continue;
      if (d.status == 'want_to_try' && wantUsed >= newDinnerBudget) continue;
      final s = _score[d.id] ?? 0;
      if (_overRich(d)) {
        if (s > richScore) {
          richScore = s;
          rich = d;
        }
        continue;
      }
      if (s > topScore) {
        topScore = s;
        top = d;
      }
    }
    return top ?? rich;
  }

  /// Dishes that could replace [dishId] in the review (same protein, not used, not refused),
  /// best first, the assembly and new-dish limits lifted. [inUse] = the dinners currently in the
  /// review (default: the accepted ones).
  List<Dish> alternativesFor(String dishId, {Set<String>? inUse, bool anyProtein = false}) {
    final cur = _dinnerById[dishId];
    if (cur == null) return const [];
    final n = needOfDish(cur);
    final taken = {...(inUse ?? acceptedDinnerIds), ...input.lockedDinnerDish.values};
    final refused = {for (final a in _history) if (a.phase == DeckPhase.dinners && (a.kind == DeckActionKind.no || a.kind == DeckActionKind.never)) a.dishId!};
    final others = [for (final id in taken) if (id != dishId && _dinnerById[id] != null) _dinnerById[id]!];
    final limitedUsed = others.where(isLimitedFish).length;
    final wantUsed = others.where((d) => d.status == 'want_to_try').length;
    final pool = anyProtein || n == ProteinNeed.any ? input.dinners : (_ranked[n] ?? const <Dish>[]);
    final variants = _usedVariants([for (final id in taken) if (id != dishId && _dinnerById[id] != null) _dinnerById[id]!]);
    return [
      for (final d in pool)
        if (!taken.contains(d.id) &&
            !(variantOf(d) != null && variants.contains(variantOf(d))) &&
            !refused.contains(d.id) &&
            !(isLimitedFish(d) && limitedUsed >= 1) &&
            !(d.status == 'want_to_try' && wantUsed >= 1))
          d
    ];
  }

  // ---- result -------------------------------------------------------------------------------

  /// Hands ONLY the accepted dishes to `chooseWeek` (so its day rules decide the days and the
  /// carb days) and makes sure every accepted dinner gets a day: dishes the rules left out go to
  /// the days that stayed empty.
  DraftResult assignWeek({int? seed}) {
    final dinners = acceptedDinners;
    final lockedIds = input.lockedDinnerDish.values.toSet();
    final pool = [...dinners, ...input.dinners.where((d) => lockedIds.contains(d.id))];
    final bfs = acceptedBreakfasts;
    final res = chooseWeek(
      input.withPools(
        dinners: pool,
        breakfasts: bfs,
        breakfastsPerWeek: max(1, bfs.length),
        newBreakfastBudget: bfs.length,
        maxWantToTry: max(1, dinners.where((d) => d.status == 'want_to_try').length),
        // what the user picked by hand is placed, however rich
        maxRichDinners: input.maxRichDinners == null ? null : max(input.maxRichDinners!, pool.where(isRichDinner).length),
      ),
      seed: seed ?? this.seed,
    );
    final days = [for (var i = 0; i < 7; i++) DateTime(input.friday.year, input.friday.month, input.friday.day + i)];
    final placed = {...res.dinners};
    final unplaced = [for (final d in dinners) if (!placed.values.contains(d.id)) d];
    final emptyDays = [for (final d in days) if (!input.lockedDinnerDish.containsKey(d) && !placed.containsKey(d)) d];
    // Weeknight fit: the preferred active time first, the hard maximum second (same constants as the rules).
    bool easyOk(Dish d, DateTime day, {int limit = weeknightMaxActiveMin}) =>
        day.weekday == DateTime.friday ||
        day.weekday == DateTime.saturday ||
        (d.difficulty == 'easy' && (d.activeMin ?? 0) <= limit);
    for (final day in emptyDays) {
      if (unplaced.isEmpty) break;
      final pick = unplaced.firstWhere((d) => easyOk(d, day, limit: weeknightPreferredActiveMin),
          orElse: () => unplaced.firstWhere((d) => easyOk(d, day), orElse: () => unplaced.first));
      unplaced.remove(pick);
      placed[day] = pick.id;
    }
    return DraftResult(placed, res.breakfasts, res.carbDays);
  }
}
