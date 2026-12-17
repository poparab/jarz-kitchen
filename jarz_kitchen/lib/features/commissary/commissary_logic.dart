// Pure Tier 1 Monthly Commissary rules: wave filtering, marinade batching classification,
// multi-bag/batch shopping aggregation, at-thaw acid hold-back, and WhatsApp share formatting.
// No Flutter UI, no database queries.
import 'dart:math' as math;

import '../../core/db/database.dart' show Dish, Component, FreezerBag, Ingredient, PantryStock;
import '../../core/models/models.dart';
import '../../core/providers.dart' show addDays, dateOnly;
import '../freezer/freezer_logic.dart' show NewBag, atThawNote, bagLabelText, proteinLabel;
import '../prep/prep_constants.dart' show freezerShelfDays;
import '../prep/prep_list.dart' show isAcidLine, isAssembly, scaledActiveMin;
import '../shop/shop_format.dart' show formatQty, shopLabelsAr, shopLabelsEn;
import '../shop/shopping_generator.dart'
    show
        alwaysThereFlag,
        convertQty,
        expandDishLines,
        lineKey,
        normName,
        normUnit,
        roundNeed,
        shopKeys,
        toBuyingUnit;

/// Four rotating weekly waves across a monthly commissary cycle.
enum CommissaryWave {
  redMeat,
  braise,
  chicken,
  seafood,
  basesAndButters;

  String label(bool ar) => switch (this) {
        CommissaryWave.redMeat => ar ? 'اللحوم الحمراء' : 'Red Meat',
        CommissaryWave.braise => ar ? 'اليخنات والطواجن' : 'Braises',
        CommissaryWave.chicken => ar ? 'الفراخ' : 'Chicken',
        CommissaryWave.seafood => ar ? 'الأسماك والمأكولات البحرية' : 'Seafood',
        CommissaryWave.basesAndButters => ar ? 'الأساسيات والزبدة المنكّهة' : 'Bases & Butters',
      };

  String subtitle(bool ar) => switch (this) {
        CommissaryWave.redMeat => ar ? 'كفتة وستيك وريش · الأسبوع 1' : 'Kofta logs, steaks & chops · Week 1',
        CommissaryWave.braise => ar ? 'طواجن ويخنات مطبوخة · ابدأ بيها الأول' : 'Slow-cooked, cooled & frozen flat · start these first',
        CommissaryWave.chicken => ar ? 'صدور وأوراك وشيش متبل · الأسبوع 2' : 'Marinated breasts, thighs & skewers · Week 2',
        CommissaryWave.seafood => ar ? 'أسماك قليلة الزئبق وجمبري · الأسبوع 3' : 'Low-mercury fish & shrimp · Week 3',
        CommissaryWave.basesAndButters => ar ? 'مرقة وبهارات جافة وتتبيلات · الأسبوع 4' : 'Broths, dry rubs, marinades & butters · Week 4',
      };
}

/// True when [d] is a slow-cooked braise batch (tag `braise`).
bool isBraiseDish(Dish d) => decodeStrings(d.tagsJson).any((t) => t.trim().toLowerCase() == 'braise');

/// True when [d] belongs to [wave] (excludes deleted and `drop` dishes). Braises live only in
/// [CommissaryWave.braise]; the protein waves hold raw marinated bags.
bool dishMatchesWave(Dish d, CommissaryWave wave) {
  if (d.deleted || d.status == 'drop') return false;
  final p = (d.proteinType ?? '').trim().toLowerCase();
  final braise = isBraiseDish(d);
  switch (wave) {
    case CommissaryWave.braise:
      return braise;
    case CommissaryWave.redMeat:
      return !braise && (p == 'beef' || p == 'lamb');
    case CommissaryWave.chicken:
      return !braise && p == 'chicken';
    case CommissaryWave.seafood:
      return !braise && (p == 'fish' || p == 'shrimp' || p == 'seafood');
    case CommissaryWave.basesAndButters:
      return false;
  }
}

/// Components always offered in Bases & Butters: the shakshouka base and every butter coin.
bool isCommissaryStaple(Component c) {
  final id = c.id.toLowerCase();
  return id == 'cmp-shakshuka-base' || id.contains('shakshuka') || id.contains('butter-coins') || id.contains('-butter');
}

const _baseWaveRoles = {'base', 'rub', 'marinade', 'garnish', 'oil'};

/// True when [c] belongs to [wave] (used for `basesAndButters`, excludes deleted).
bool componentMatchesWave(Component c, CommissaryWave wave) {
  if (c.deleted) return false;
  if (wave != CommissaryWave.basesAndButters) return false;
  final role = c.role.trim().toLowerCase();
  return _baseWaveRoles.contains(role) || c.freezable || (c.keepsDays ?? 0) >= 30 || isCommissaryStaple(c);
}

/// How a marinade/rub/base component should be batched and stored.
enum MarinadeBatchMode {
  dryRubPantry,
  freezerBatch,
  beforeBuyingFridge,
  atThawAcid,
  freshAtBagging,
}

class MarinadeBatchingInfo {
  final MarinadeBatchMode mode;
  final String titleEn;
  final String titleAr;
  final String guidanceEn;
  final String guidanceAr;
  final int shelfDays;

  /// `'pantry' | 'freezer' | 'fridge'`
  final String location;

  const MarinadeBatchingInfo({
    required this.mode,
    required this.titleEn,
    required this.titleAr,
    required this.guidanceEn,
    required this.guidanceAr,
    required this.shelfDays,
    required this.location,
  });
}

final _garlicOrOilWord = RegExp(r'\b(garlic|oil)\b|ثوم|زيت', caseSensitive: false);

/// Classifies how a [Component] should be prepped and stored for monthly commissary.
MarinadeBatchingInfo classifyMarinadeBatching(Component c) {
  final role = c.role.trim().toLowerCase();
  final lines = decodeList(c.ingredientsJson, IngredientLine.fromJson);

  if (role == 'rub') {
    final days = (c.keepsDays != null && c.keepsDays! > 0) ? c.keepsDays! : 60;
    return MarinadeBatchingInfo(
      mode: MarinadeBatchMode.dryRubPantry,
      titleEn: 'Dry rub · Pantry jar',
      titleAr: 'خلطة توابل جافة · برطمان في الدولاب',
      guidanceEn: 'Mix in bulk and store airtight in a cool, dark pantry for up to $days days. Dust onto protein when bagging.',
      guidanceAr: 'اخلطها بكمية كبيرة واحفظها في برطمان محكم في الدولاب لحد $days يوم. رشها على البروتين وقت التعبئة.',
      shelfDays: days,
      location: 'pantry',
    );
  }

  if (role == 'marinade' && c.freezable) {
    final days = c.freezerDays ?? 90;
    return MarinadeBatchingInfo(
      mode: MarinadeBatchMode.freezerBatch,
      titleEn: 'Freezable marinade · Flat bag / cubes',
      titleAr: 'تتبيلة تتجمد · أكياس مسطحة أو مكعبات',
      guidanceEn:
          'Batch and freeze in flat bags or ice-cube trays for 60–90 days ($days d). Hold back lemon/vinegar and add only at thaw.',
      guidanceAr:
          'جهزها وجمّدها في أكياس مسطحة أو قوالب ثلج من 60 لـ 90 يوم ($days يوم). سيب الليمون والخل لوقت الفك بس.',
      shelfDays: days,
      location: 'freezer',
    );
  }

  if (role == 'marinade' && !c.freezable && lines.any(isAcidLine)) {
    final days = c.keepsDays ?? 1;
    return MarinadeBatchingInfo(
      mode: MarinadeBatchMode.atThawAcid,
      titleEn: 'Acid marinade · Mix at thaw',
      titleAr: 'تتبيلة حمضية · تتخلط وقت الفك',
      guidanceEn:
          'Contains citrus or vinegar and is not freezable. Freeze the protein plain and add this marinade when thawing ($days d fridge max).',
      guidanceAr:
          'فيها حمضيات أو خل ومينفعش تتجمد. جمّد البروتين سادة وضيف التتبيلة وقت الفك (بحد أقصى $days يوم في التلاجة).',
      shelfDays: days,
      location: 'fridge',
    );
  }

  final rawDays = c.keepsDays ?? 3;
  final hasGarlicOrOil = lines.any((l) => _garlicOrOilWord.hasMatch(l.name));
  final shelfDays = hasGarlicOrOil ? math.min(rawDays, 4) : rawDays;
  return MarinadeBatchingInfo(
    mode: MarinadeBatchMode.beforeBuyingFridge,
    titleEn: 'Fridge batch · Make 1–2 d before buying',
    titleAr: 'دفعة تلاجة · تتعمل قبل الشراء بـ 1–2 يوم',
    guidanceEn: hasGarlicOrOil
        ? 'Make 1–2 days before buying day. Keep in fridge ≤4 °C for up to $shelfDays days (max 4 days when garlic/oil is present).'
        : 'Make 1–2 days before buying day and keep in fridge ≤4 °C for up to $shelfDays days.',
    guidanceAr: hasGarlicOrOil
        ? 'جهّزها قبل يوم الشراء بـ 1–2 يوم واحفظها في التلاجة ≤4 °م لحد $shelfDays أيام (أقصى مدة 4 أيام لو فيها ثوم أو زيت).'
        : 'جهّزها قبل يوم الشراء بـ 1–2 يوم واحفظها في التلاجة ≤4 °م لحد $shelfDays أيام.',
    shelfDays: shelfDays,
    location: 'fridge',
  );
}

/// Static guidance card data for vegetable, herb, garlic, ginger, and citrus prep.
class StorageGuideEntry {
  final String titleEn;
  final String titleAr;
  final String detailEn;
  final String detailAr;
  const StorageGuideEntry({
    required this.titleEn,
    required this.titleAr,
    required this.detailEn,
    required this.detailAr,
  });
}

const List<StorageGuideEntry> commissaryVegStorageGuide = [
  StorageGuideEntry(
    titleEn: 'Garlic & Ginger',
    titleAr: 'الثوم والجنزبيل',
    detailEn: 'Garlic in oil keeps max 4 days in fridge ≤4 °C (botulism rule). For monthly stock, mince/grate and freeze flat or in ice-cube trays (90 days).',
    detailAr: 'الثوم في الزيت يعيش 4 أيام بحد أقصى في التلاجة ≤4 °م. للتخزين الشهري: افرمه وجمّده مسطح أو في مكعبات (90 يوم).',
  ),
  StorageGuideEntry(
    titleEn: 'Fresh Herbs (Parsley, Coriander, Dill, Mint)',
    titleAr: 'الأعشاب الطازجة (بقدونس، كزبرة، شبت، نعناع)',
    detailEn: 'Wash, spin bone-dry, wrap in paper towel inside a vented box (5–7 days fridge), or chop with olive oil in ice-cube trays (90 days freezer).',
    detailAr: 'اغسل ونشّف كويس جداً، لفها في ورق مطبخ جوه علبة (5–7 أيام في التلاجة)، أو افرمها مع زيت زيتون في قوالب ثلج (90 يوم في الفريزر).',
  ),
  StorageGuideEntry(
    titleEn: 'Citrus (Lemon & Lime)',
    titleAr: 'الليمون واللايم',
    detailEn: 'Keep whole in crisper (2–3 weeks) or freeze juice in ice-cube trays (90 days). Never freeze citrus juice onto raw meat — add at thaw.',
    detailAr: 'احفظه سليم في درج التلاجة (2–3 أسابيع) أو جمّد العصير في مكعبات (90 يوم). متجمّدش عصير الليمون على اللحوم النية — بيتحط وقت الفك.',
  ),
  StorageGuideEntry(
    titleEn: 'Onions & Bell Peppers',
    titleAr: 'البصل والفلفل الألوان',
    detailEn: 'Keep whole onions in a cool dark pantry. Pre-sliced peppers and onions for tray bakes freeze flat up to 90 days.',
    detailAr: 'البصل السليم في مكان بارد ومظلم. شرايح الفلفل والبصل للصواني تتجمّد مسطحة لحد 90 يوم.',
  ),
  StorageGuideEntry(
    titleEn: 'Salad Crunch (No Cabbage)',
    titleAr: 'قرمشة السلطة (بدون كرنب)',
    detailEn: 'House rule: no cabbage in any form. Prep fresh romaine, cucumber, and tomato at service (salata baladi / fattoush / pico).',
    detailAr: 'قاعدة البيت: ممنوع الكرنب بأي شكل. جهّز الخس الروماني والخيار والطماطم طازة وقت التقديم.',
  ),
];

class CommissaryNeed {
  final String key;
  final String? ingredientId;
  final String name;
  final String? nameAr;
  final double? qty;
  final String unit;
  final String shop;

  const CommissaryNeed({
    required this.key,
    this.ingredientId,
    required this.name,
    this.nameAr,
    this.qty,
    required this.unit,
    required this.shop,
  });

  String nameFor(bool arabic) => arabic && (nameAr ?? '').isNotEmpty ? nameAr! : name;
}

class CommissaryPrepItem {
  final String id;
  final bool isComponent;
  final String name;
  final String? nameAr;
  final int count;
  final NewBag? bagSpec;
  final double? batchQty;
  final String? batchUnit;
  final String storageLocation;
  final int shelfDays;
  final MarinadeBatchingInfo? batchingInfo;
  final int activeMin;
  final int passiveMin;
  final String? splitNote;
  final String? atThawNoteText;

  /// True for slow-cooked braise batches (their [passiveMin] overlaps other work).
  final bool braise;

  const CommissaryPrepItem({
    required this.id,
    required this.isComponent,
    required this.name,
    this.nameAr,
    required this.count,
    this.bagSpec,
    this.batchQty,
    this.batchUnit,
    required this.storageLocation,
    required this.shelfDays,
    this.batchingInfo,
    required this.activeMin,
    required this.passiveMin,
    this.splitNote,
    this.atThawNoteText,
    this.braise = false,
  });

  String nameFor(bool arabic) => arabic && (nameAr ?? '').isNotEmpty ? nameAr! : name;
}

class CommissaryPlan {
  final CommissaryWave wave;
  final List<CommissaryNeed> needs;
  final List<CommissaryPrepItem> prepItems;
  final List<IngredientLine> atThawChecklist;
  final int totalBags;
  final int totalComponentBatches;
  final int totalActiveMin;
  final int totalPassiveMin;

  const CommissaryPlan({
    required this.wave,
    required this.needs,
    required this.prepItems,
    required this.atThawChecklist,
    required this.totalBags,
    required this.totalComponentBatches,
    required this.totalActiveMin,
    required this.totalPassiveMin,
  });

  Map<String, List<CommissaryNeed>> get byShop {
    final out = <String, List<CommissaryNeed>>{};
    for (final s in shopKeys) {
      final list = [for (final n in needs) if (n.shop == s) n];
      if (list.isNotEmpty) out[s] = list;
    }
    return out;
  }
}

class _CommAcc {
  final String key;
  final String? id;
  final String name;
  final String? nameAr;
  final String unit;
  final Ingredient? ing;
  double qty = 0;
  bool hasQty = false;
  bool hasUnknown = false;

  _CommAcc({
    required this.key,
    this.id,
    required this.name,
    this.nameAr,
    required this.unit,
    this.ing,
  });
}

class _AtThawAcc {
  final String? ingredientId;
  final String name;
  final String? nameAr;
  final String unit;
  double qty = 0;
  bool hasQty = false;

  _AtThawAcc({
    this.ingredientId,
    required this.name,
    this.nameAr,
    required this.unit,
  });
}


/// Hands-on minutes for one braise batch when its prep tasks list only the pot time (sear + assemble + pack).
const braiseHandsOnMin = 20;

/// Fallback hands-on minutes per bag (trim, portion, marinate, pack) when a dish has no prep tasks data.
const bagHandsOnFallbackMin = 4;

/// Month session time budget: green up to [sessionBudgetMaxMin], amber above.
const sessionBudgetMinMin = 180;
const sessionBudgetMaxMin = 240;

const _commissaryPrepWhen = {'friday', 'saturday'};

/// Session minutes for [count] bags of [d]: `(handsOn, passive)`.
///
/// Built from the dish's prep tasks (trim/marinate/pack work done in the commissary session), NOT the
/// eat-day cook time. Braises (tag `braise`) get at least [braiseHandsOnMin] hands-on minutes for the
/// sear/assemble and their pot time as passive. Dishes with no prep tasks fall back to the legacy
/// `activeMin` estimate.
(int, int) dishSessionMinutes(Dish d, int count) {
  final tasks = [
    for (final t in decodeList(d.prepTasksJson, PrepTask.fromJson))
      if (_commissaryPrepWhen.contains(t.when)) t,
  ];
  final braise = isBraiseDish(d);
  if (tasks.isEmpty && !braise) {
    final baseActive = d.activeMin ?? 15;
    var passive = 0;
    if (d.totalMin != null && d.totalMin! > baseActive) passive = d.totalMin! - baseActive;
    return (scaledActiveMin(baseActive, count.toDouble()), passive);
  }
  var hands = 0;
  var passive = 0;
  for (final t in tasks) {
    if (t.kind == 'hands') {
      hands += t.minutes;
    } else {
      passive += t.minutes;
    }
  }
  if (braise) {
    if (hands < braiseHandsOnMin) hands = braiseHandsOnMin;
    if (passive == 0 && d.totalMin != null && d.totalMin! > hands) passive = d.totalMin! - hands;
  } else if (hands == 0) {
    hands = bagHandsOnFallbackMin;
  }
  return (scaledActiveMin(hands, count.toDouble()), passive);
}

/// Total session timing across several wave plans.
class SessionBudget {
  /// Hands-on minutes summed over every wave (after [batchSavedMin]).
  final int activeMin;

  /// Minutes saved by working a wave as one batch: one board, one marinade bowl, one cleanup per wave.
  final int batchSavedMin;

  /// Passive minutes summed (braise pots, resting).
  final int passiveMin;

  /// Estimated wall-clock minutes with braises started first and everything else done while they cook.
  final int wallMin;

  /// Suggested order: wave -> hands-on minutes, only waves that have work.
  final List<(CommissaryWave, int)> order;

  const SessionBudget({
    required this.activeMin,
    this.batchSavedMin = 0,
    required this.passiveMin,
    required this.wallMin,
    required this.order,
  });

  bool get withinTarget => wallMin <= sessionBudgetMaxMin;
  bool get isEmpty => activeMin == 0;
}

/// Wave order for the session: braises first, then red meat, chicken, seafood, bases & butters last.
const sessionWaveOrder = [
  CommissaryWave.braise,
  CommissaryWave.redMeat,
  CommissaryWave.chicken,
  CommissaryWave.seafood,
  CommissaryWave.basesAndButters,
];

/// Share of hands-on time saved on every dish after the biggest one of a wave (shared setup and cleanup).
const waveBatchSaving = 0.15;

SessionBudget buildSessionBudget(Iterable<CommissaryPlan> plans) {
  var saved = 0;
  var active = 0;
  var passive = 0;
  var braiseHands = 0;
  var longestBraisePassive = 0;
  final byWave = <CommissaryWave, int>{};
  for (final p in plans) {
    final bagItems = [for (final i in p.prepItems) if (!i.braise && !i.isComponent) i.activeMin]..sort();
    final waveSaved = bagItems.length < 2
        ? 0
        : (bagItems.sublist(0, bagItems.length - 1).fold(0, (a, b) => a + b) * waveBatchSaving).floor();
    saved += waveSaved;
    active += p.totalActiveMin - waveSaved;
    passive += p.totalPassiveMin;
    if (p.totalActiveMin > 0) byWave[p.wave] = (byWave[p.wave] ?? 0) + p.totalActiveMin - waveSaved;
    for (final i in p.prepItems) {
      if (!i.braise) continue;
      braiseHands += i.activeMin;
      longestBraisePassive = math.max(longestBraisePassive, i.passiveMin);
    }
  }
  final wall = math.max(active, braiseHands + longestBraisePassive);
  return SessionBudget(
    activeMin: active,
    batchSavedMin: saved,
    passiveMin: passive,
    wallMin: wall,
    order: [for (final w in sessionWaveOrder) if (byWave.containsKey(w)) (w, byWave[w]!)],
  );
}

/// ~28 dinners a month from the weekly protein rhythm (3 chicken, 2 red meat, 2 seafood x 4 weeks).
enum MonthProtein {
  chicken(12),
  redMeat(8),
  fish(4),
  shrimp(4);

  final int quota;
  const MonthProtein(this.quota);

  /// Seafood can stay weekly-fresh from the fish shop (raw seafood thaws night-before only).
  bool get freshWeeklyOk => this == fish || this == shrimp;

  String label(bool ar) => switch (this) {
        MonthProtein.chicken => ar ? 'فراخ' : 'Chicken',
        MonthProtein.redMeat => ar ? 'لحوم حمراء' : 'Red meat',
        MonthProtein.fish => ar ? 'سمك' : 'Fish',
        MonthProtein.shrimp => ar ? 'جمبري / شوربة بحرية' : 'Shrimp / seafood soup',
      };
}

const monthDinnerQuota = 28;

MonthProtein? monthProteinOf(Dish d) {
  switch ((d.proteinType ?? '').trim().toLowerCase()) {
    case 'chicken':
      return MonthProtein.chicken;
    case 'beef':
    case 'lamb':
      return MonthProtein.redMeat;
    case 'fish':
      return MonthProtein.fish;
    case 'shrimp':
    case 'seafood':
      return MonthProtein.shrimp;
  }
  return null;
}

class MonthQuotaRow {
  final MonthProtein protein;
  final int stocked;
  final int planned;

  /// Of [stocked] + [planned], how many are braises.
  final int braises;

  const MonthQuotaRow({required this.protein, required this.stocked, required this.planned, required this.braises});

  int get quota => protein.quota;
  int get remaining => math.max(0, quota - stocked - planned);
  bool get covered => remaining == 0;
}

class MonthPlan {
  final List<MonthQuotaRow> rows;

  /// True when fish and shrimp/seafood-soup dinners are part of the frozen month plan.
  final bool includeSeafood;
  const MonthPlan(this.rows, {this.includeSeafood = true});

  /// Seafood dinners a month that are bought fresh weekly instead (fish shop; raw seafood thaws night-before anyway).
  int get seafoodWeeklyFresh => includeSeafood ? 0 : MonthProtein.fish.quota + MonthProtein.shrimp.quota;

  int get quota => rows.fold(0, (a, r) => a + r.quota);
  int get stocked => rows.fold(0, (a, r) => a + r.stocked);
  int get planned => rows.fold(0, (a, r) => a + r.planned);
  int get remaining => rows.fold(0, (a, r) => a + r.remaining);

  /// Frozen commissary dinners vs the monthly quota.
  double get coverage => quota == 0 ? 0 : math.min(1, (stocked + planned) / quota);
}

/// Month plan: quota per protein vs bags already frozen ([stockByDish]) and bags planned in this session
/// ([plannedByDish], merged across waves).
MonthPlan buildMonthPlan({
  required Map<String, Dish> dishes,
  required Map<String, int> stockByDish,
  required Map<String, int> plannedByDish,
  bool includeSeafood = true,
}) {
  final stocked = {for (final p in MonthProtein.values) p: 0};
  final planned = {for (final p in MonthProtein.values) p: 0};
  final braises = {for (final p in MonthProtein.values) p: 0};
  void add(Map<String, int> src, Map<MonthProtein, int> dst, {bool countBraise = true}) {
    for (final e in src.entries) {
      final d = dishes[e.key];
      if (d == null || d.deleted || e.value <= 0) continue;
      final p = monthProteinOf(d);
      if (p == null) continue;
      dst[p] = dst[p]! + e.value;
      if (countBraise && isBraiseDish(d)) braises[p] = braises[p]! + e.value;
    }
  }

  add(stockByDish, stocked);
  add(plannedByDish, planned);
  return MonthPlan([
    for (final p in MonthProtein.values)
      if (includeSeafood || !p.freshWeeklyOk)
        MonthQuotaRow(protein: p, stocked: stocked[p]!, planned: planned[p]!, braises: braises[p]!),
  ], includeSeafood: includeSeafood);
}

/// One sitting of a split session.
class Sitting {
  final List<CommissaryWave> waves;
  final SessionBudget budget;
  const Sitting(this.waves, this.budget);
}

/// When one session runs past about 4 h, offers (as an optional tip, not a warning) two sittings: braises + red meat first, then seafood,
/// chicken and bases & butters. Null when the session fits or one sitting would be empty.
List<Sitting>? proposeSessionSplit(Iterable<CommissaryPlan> plans) {
  final all = plans.toList();
  if (buildSessionBudget(all).withinTarget) return null;
  const first = {CommissaryWave.braise, CommissaryWave.redMeat};
  final a = [for (final p in all) if (first.contains(p.wave)) p];
  final b = [for (final p in all) if (!first.contains(p.wave)) p];
  if (a.every((p) => p.totalActiveMin == 0) || b.every((p) => p.totalActiveMin == 0)) return null;
  List<CommissaryWave> wavesOf(List<CommissaryPlan> l) =>
      [for (final w in sessionWaveOrder) if (l.any((p) => p.wave == w && p.totalActiveMin > 0)) w];
  return [Sitting(wavesOf(a), buildSessionBudget(a)), Sitting(wavesOf(b), buildSessionBudget(b))];
}

const _assemblyBagRoles = {'marinade', 'rub', 'base', 'protein'};

/// Builds a [CommissaryPlan] for one [wave] given selected dish bag counts and component batch counts.
CommissaryPlan buildCommissaryPlan({
  required CommissaryWave wave,
  required Map<String, int> dishBagCounts,
  required Map<String, int> componentBatchCounts,
  required Map<String, Dish> dishes,
  required Map<String, Component> components,
  required List<Ingredient> ingredients,
  List<PantryStock> pantry = const [],
  DateTime? packedOn,
}) {
  final packed = dateOnly(packedOn ?? DateTime.now());
  final byId = {for (final i in ingredients) i.id: i};
  final byName = <String, Ingredient>{};
  for (final i in ingredients) {
    byName.putIfAbsent(normName(i.nameEn), () => i);
  }

  final totals = <String, _CommAcc>{};
  final atThawTotals = <String, _AtThawAcc>{};
  final prepItems = <CommissaryPrepItem>[];
  var totalBags = 0;
  var totalComponentBatches = 0;
  var totalActiveMin = 0;
  var totalPassiveMin = 0;

  void addLine(IngredientLine l, double scale) {
    final (u0, f) = normUnit(l.unit);
    if (u0 == 'to_taste' || l.name.trim().isEmpty) return;
    final ing = (l.ingredientId != null ? byId[l.ingredientId] : null) ?? byName[normName(l.name)];
    var unit = u0;
    double? qty = l.qty == null ? null : l.qty! * f * scale;
    if (qty != null && ing != null) {
      final (iu, _) = normUnit(ing.unit);
      if ((iu == 'g' || iu == 'pc' || iu == 'ml') && unit != iu) {
        final c = (iu == 'pc' ? null : toBuyingUnit(qty, unit, iu, ing)) ?? convertQty(qty, unit, iu, ing);
        if (c != null) {
          qty = c;
          unit = iu;
        }
      }
    }
    final id = ing?.id ?? l.ingredientId;
    final key = '${id ?? 'n:${normName(l.name)}'}|$unit';
    final acc = totals.putIfAbsent(
      key,
      () => _CommAcc(
        key: key,
        id: id,
        name: ing?.nameEn ?? l.name,
        nameAr: ing?.nameAr ?? l.nameAr,
        unit: unit,
        ing: ing,
      ),
    );
    if (qty == null) {
      acc.hasUnknown = true;
    } else {
      acc.qty += qty;
      acc.hasQty = true;
    }
  }

  void addAtThawLine(IngredientLine l, double scale) {
    final (u0, f) = normUnit(l.unit);
    if (l.name.trim().isEmpty) return;
    final ing = (l.ingredientId != null ? byId[l.ingredientId] : null) ?? byName[normName(l.name)];
    final id = ing?.id ?? l.ingredientId;
    final unit = u0.isEmpty ? (l.unit ?? '') : u0;
    final key = '${id ?? 'n:${normName(l.name)}'}|$unit';
    final acc = atThawTotals.putIfAbsent(
      key,
      () => _AtThawAcc(
        ingredientId: id,
        name: ing?.nameEn ?? l.name,
        nameAr: ing?.nameAr ?? l.nameAr,
        unit: unit,
      ),
    );
    if (l.qty != null) {
      acc.qty += l.qty! * f * scale;
      acc.hasQty = true;
    }
  }

  // 1. Dish bags
  final dishIds = dishBagCounts.keys.toList()..sort();
  for (final dishId in dishIds) {
    final count = dishBagCounts[dishId] ?? 0;
    if (count <= 0) continue;
    final d = dishes[dishId];
    if (d == null || d.deleted) continue;

    final fz = FreezerInfo.parse(d.freezerJson);
    if (isAssembly(d)) {
      final own = decodeList(d.ingredientsJson, IngredientLine.fromJson);
      final ownKeys = own.map(lineKey).toSet();
      final ownNames = own.map((l) => normName(l.name)).toSet();

      for (final l in own) {
        if (isAcidLine(l) && (fz.acidAtThaw || (l.group ?? '').toLowerCase().contains('marinade'))) {
          addAtThawLine(l, count.toDouble());
        } else {
          addLine(l, count.toDouble());
        }
      }

      for (final ref in decodeList(d.componentsJson, DishComponentRef.fromJson)) {
        final c = components[ref.componentId];
        if (c == null || c.deleted) continue;
        final cRole = c.role.trim().toLowerCase();
        final rRole = ref.role.trim().toLowerCase();
        if (!_assemblyBagRoles.contains(cRole) && !_assemblyBagRoles.contains(rRole)) continue;

        final compScale = (ref.qty != null && c.yieldQty != null && c.yieldQty! > 0) ? (ref.qty! / c.yieldQty!) : 1.0;
        final totalScale = compScale * count;

        for (final l in decodeList(c.ingredientsJson, IngredientLine.fromJson)) {
          if (ownKeys.contains(lineKey(l)) || ownNames.contains(normName(l.name))) continue;
          if (cRole == 'marinade' && isAcidLine(l)) {
            addAtThawLine(l, totalScale);
          } else {
            addLine(l, totalScale);
          }
        }
        for (final l in decodeList(c.finishJson, IngredientLine.fromJson)) {
          if (cRole == 'marinade' && isAcidLine(l)) {
            addAtThawLine(l, totalScale);
          }
        }
      }
    } else {
      for (final l in expandDishLines(d, components)) {
        if (isAcidLine(l) && (fz.acidAtThaw || (l.group ?? '').toLowerCase().contains('marinade'))) {
          addAtThawLine(l, count.toDouble());
        } else {
          addLine(l, count.toDouble());
        }
      }
    }

    final protein = proteinLabel(d.proteinType);
    final atThaw = atThawNote(fz);
    final bag = NewBag(
      dishId: d.id,
      label: bagLabelText(
        protein: protein.isEmpty ? null : protein,
        treatment: d.name,
        split: d.splitNote,
        cookDay: null,
        packedOn: packed,
      ),
      protein: protein.isEmpty ? null : protein,
      treatment: d.name,
      split: d.splitNote,
      atThaw: atThaw,
      cookDay: null,
      packedOn: packed,
      useBy: addDays(packed, freezerShelfDays),
      location: 'freezer',
      status: 'frozen',
    );

    final braise = isBraiseDish(d);
    final (activeMin, passiveMin) = dishSessionMinutes(d, count);

    totalBags += count;
    totalActiveMin += activeMin;
    totalPassiveMin += passiveMin;

    prepItems.add(CommissaryPrepItem(
      id: d.id,
      isComponent: false,
      name: d.name,
      nameAr: d.nameAr,
      count: count,
      bagSpec: bag,
      storageLocation: 'freezer',
      shelfDays: freezerShelfDays,
      activeMin: activeMin,
      passiveMin: passiveMin,
      splitNote: d.splitNote,
      atThawNoteText: atThaw,
      braise: braise,
    ));
  }

  // 2. Component batches
  final compIds = componentBatchCounts.keys.toList()..sort();
  for (final compId in compIds) {
    final count = componentBatchCounts[compId] ?? 0;
    if (count <= 0) continue;
    final c = components[compId];
    if (c == null || c.deleted) continue;

    final info = classifyMarinadeBatching(c);
    final cRole = c.role.trim().toLowerCase();
    final holdBackAcid =
        cRole == 'marinade' && (c.freezable || info.mode == MarinadeBatchMode.atThawAcid);

    for (final l in decodeList(c.ingredientsJson, IngredientLine.fromJson)) {
      if (holdBackAcid && isAcidLine(l)) {
        addAtThawLine(l, count.toDouble());
      } else {
        addLine(l, count.toDouble());
      }
    }
    for (final l in decodeList(c.finishJson, IngredientLine.fromJson)) {
      if (holdBackAcid) {
        addAtThawLine(l, count.toDouble());
      }
    }

    final prep = ComponentPrep.parse(c.prepJson);
    final activeMin = scaledActiveMin(prep.activeMin, count.toDouble());
    final passiveMin = prep.passiveMin;
    final batchQty = (c.yieldQty ?? 100) * count;
    final batchUnit = c.yieldUnit ?? 'g';

    totalComponentBatches += count;
    totalActiveMin += activeMin;
    totalPassiveMin += passiveMin;

    prepItems.add(CommissaryPrepItem(
      id: c.id,
      isComponent: true,
      name: c.name,
      nameAr: c.nameAr,
      count: count,
      batchQty: batchQty,
      batchUnit: batchUnit,
      storageLocation: info.location,
      shelfDays: info.shelfDays,
      batchingInfo: info,
      activeMin: activeMin,
      passiveMin: passiveMin,
    ));
  }

  // 3. Exclude always_there, subtract pantry, round, sort
  final needs = <CommissaryNeed>[];
  for (final a in totals.values) {
    if (a.ing != null && decodeStrings(a.ing!.flagsJson).contains(alwaysThereFlag)) continue;
    final shop = shopKeys.contains(a.ing?.defaultShop) ? a.ing!.defaultShop : 'grocery';
    double? qty = a.hasQty ? a.qty : null;
    if (qty != null) {
      var have = 0.0;
      var covered = false;
      for (final s in pantry) {
        if (s.deleted) continue;
        final same = (a.id != null && s.ingredientId == a.id) || normName(s.name) == normName(a.name);
        if (!same) continue;
        if (s.qty == null) {
          covered = true;
          break;
        }
        final (su, sf) = normUnit(s.unit);
        final c = convertQty(s.qty! * sf, su, a.unit, a.ing) ??
            (a.ing == null ? null : toBuyingUnit(s.qty! * sf, su, a.unit, a.ing!));
        if (c != null) have += c;
      }
      if (covered) continue;
      qty -= have;
      if (qty <= 0) continue;
      qty = roundNeed(qty, a.unit, shop: shop, category: a.ing?.category);
    } else {
      final stocked = pantry.any(
        (s) => !s.deleted && ((a.id != null && s.ingredientId == a.id) || normName(s.name) == normName(a.name)),
      );
      if (stocked) continue;
    }
    needs.add(CommissaryNeed(
      key: a.key,
      ingredientId: a.id,
      name: a.name,
      nameAr: a.nameAr,
      qty: qty,
      unit: a.unit,
      shop: shop,
    ));
  }

  needs.sort((x, y) {
    final s = shopKeys.indexOf(x.shop).compareTo(shopKeys.indexOf(y.shop));
    return s != 0 ? s : x.name.toLowerCase().compareTo(y.name.toLowerCase());
  });

  final atThawChecklist = [
    for (final a in atThawTotals.values)
      IngredientLine(
        ingredientId: a.ingredientId,
        name: a.name,
        nameAr: a.nameAr,
        qty: a.hasQty ? double.parse(a.qty.toStringAsFixed(1)) : null,
        unit: a.unit.isEmpty ? null : a.unit,
      ),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  return CommissaryPlan(
    wave: wave,
    needs: needs,
    prepItems: prepItems,
    atThawChecklist: atThawChecklist,
    totalBags: totalBags,
    totalComponentBatches: totalComponentBatches,
    totalActiveMin: totalActiveMin,
    totalPassiveMin: totalPassiveMin,
  );
}

/// Formats a [CommissaryPlan] into a WhatsApp/clipboard-ready shopping list.
String formatCommissaryShopText(CommissaryPlan plan, {bool arabic = false}) {
  if (plan.needs.isEmpty && plan.atThawChecklist.isEmpty) return '';
  final b = StringBuffer();
  if (arabic) {
    b.writeln('\u200Fالتجهيز الشهري — ${plan.wave.label(true)} (${plan.totalBags} كيس، ${plan.totalComponentBatches} دفعة)');
  } else {
    b.writeln('Monthly Commissary — ${plan.wave.label(false)} (${plan.totalBags} bags, ${plan.totalComponentBatches} batches)');
  }

  for (final entry in plan.byShop.entries) {
    b.writeln();
    if (arabic) {
      b.writeln('\u200F${shopLabelsAr[entry.key] ?? entry.key}');
      for (final n in entry.value) {
        final q = formatQty(n.qty, n.unit, arabic: true);
        b.writeln('\u200F• ${n.nameFor(true)}${q.isEmpty ? '' : ' - $q'}');
      }
    } else {
      b.writeln(shopLabelsEn[entry.key] ?? entry.key);
      for (final n in entry.value) {
        final q = formatQty(n.qty, n.unit, arabic: false);
        b.writeln('- ${n.nameFor(false)}${q.isEmpty ? '' : ': $q'}');
      }
    }
  }

  if (plan.atThawChecklist.isNotEmpty) {
    b.writeln();
    if (arabic) {
      b.writeln('\u200Fيُضاف عند فك التجميد (لا يُجمّد):');
      for (final l in plan.atThawChecklist) {
        final q = formatQty(l.qty, l.unit, arabic: true);
        b.writeln('\u200F• ${l.nameIn(true)}${q.isEmpty ? '' : ' - $q'}');
      }
    } else {
      b.writeln('Add at thaw (do not freeze):');
      for (final l in plan.atThawChecklist) {
        final q = formatQty(l.qty, l.unit, arabic: false);
        b.writeln('- ${l.nameIn(false)}${q.isEmpty ? '' : ': $q'}');
      }
    }
  }

  return b.toString().trimRight();
}

/// ONE definition of "dinners stocked": frozen raw or braise dinner bags (a bag that belongs to a dish).
/// Bases, butters and sauce batches are jars, never dinners.
bool isDinnerBag(FreezerBag b) => !b.deleted && b.status == 'frozen' && b.location == 'freezer' && b.dishId != null;

/// How the Fridge & freezer total splits, so the hub and the freezer screen reconcile.
/// Freezer stock only: weekly fridge prep jars (sauces, kits, pickles) are not counted.
class StockTotals {
  final int dinnerBags; // frozen dinners (= "dinners stocked")
  final int thawing; // dinner bags moved to the fridge
  final int otherBags; // a frozen bag with no dish
  final int jars; // frozen bases & butters (commissary component batches)
  const StockTotals(this.dinnerBags, this.thawing, this.otherBags, this.jars);
  int get total => dinnerBags + thawing + otherBags + jars;
}

/// [frozenJars] = active component batches stored in the freezer (never the weekly fridge jars).
StockTotals stockTotals(Iterable<FreezerBag> bags, int frozenJars) {
  var dinners = 0, thawing = 0, other = 0;
  for (final b in bags) {
    if (b.deleted || (b.status != 'frozen' && b.status != 'thawing')) continue;
    if (isDinnerBag(b)) {
      dinners++;
    } else if (b.status == 'thawing') {
      thawing++;
    } else {
      other++;
    }
  }
  return StockTotals(dinners, thawing, other, frozenJars);
}
