// Pure Tier 1 Monthly Commissary rules: wave filtering, marinade batching classification,
// multi-bag/batch shopping aggregation, at-thaw acid hold-back, and WhatsApp share formatting.
// No Flutter UI, no database queries.
import 'dart:math' as math;

import '../../core/db/database.dart' show Dish, Component, Ingredient, PantryStock;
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
  chicken,
  seafood,
  basesAndButters;

  String label(bool ar) => switch (this) {
        CommissaryWave.redMeat => ar ? 'اللحوم الحمراء' : 'Red Meat',
        CommissaryWave.chicken => ar ? 'الفراخ' : 'Chicken',
        CommissaryWave.seafood => ar ? 'الأسماك والمأكولات البحرية' : 'Seafood',
        CommissaryWave.basesAndButters => ar ? 'الأساسيات والزبدة المنكّهة' : 'Bases & Butters',
      };

  String subtitle(bool ar) => switch (this) {
        CommissaryWave.redMeat => ar ? 'كفتة وستيك وريش · الأسبوع 1' : 'Kofta logs, steaks & chops · Week 1',
        CommissaryWave.chicken => ar ? 'صدور وأوراك وشيش متبل · الأسبوع 2' : 'Marinated breasts, thighs & skewers · Week 2',
        CommissaryWave.seafood => ar ? 'أسماك قليلة الزئبق وجمبري · الأسبوع 3' : 'Low-mercury fish & shrimp · Week 3',
        CommissaryWave.basesAndButters => ar ? 'مرقة وبهارات جافة وتتبيلات · الأسبوع 4' : 'Broths, dry rubs, marinades & butters · Week 4',
      };
}

/// True when [d] belongs to [wave] (excludes deleted and `drop` dishes).
bool dishMatchesWave(Dish d, CommissaryWave wave) {
  if (d.deleted || d.status == 'drop') return false;
  final p = (d.proteinType ?? '').trim().toLowerCase();
  switch (wave) {
    case CommissaryWave.redMeat:
      return p == 'beef' || p == 'lamb';
    case CommissaryWave.chicken:
      return p == 'chicken';
    case CommissaryWave.seafood:
      return p == 'fish' || p == 'shrimp' || p == 'seafood';
    case CommissaryWave.basesAndButters:
      return false;
  }
}

const _baseWaveRoles = {'base', 'rub', 'marinade', 'garnish', 'oil'};

/// True when [c] belongs to [wave] (used for `basesAndButters`, excludes deleted).
bool componentMatchesWave(Component c, CommissaryWave wave) {
  if (c.deleted) return false;
  if (wave != CommissaryWave.basesAndButters) return false;
  final role = c.role.trim().toLowerCase();
  return _baseWaveRoles.contains(role) || c.freezable || (c.keepsDays ?? 0) >= 30;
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

    final baseActive = d.activeMin ?? 15;
    final activeMin = scaledActiveMin(baseActive, count.toDouble());
    final tasks = decodeList(d.prepTasksJson, PrepTask.fromJson);
    var passiveMin = 0;
    for (final t in tasks) {
      if (t.kind == 'passive') passiveMin += t.minutes;
    }
    if (passiveMin == 0 && d.totalMin != null && d.totalMin! > baseActive) {
      passiveMin = d.totalMin! - baseActive;
    }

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
