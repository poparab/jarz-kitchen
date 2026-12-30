// Household rules engine (pure Dart). Product spec = the Diet CLAUDE.md rules.
//
//   checkDish(dish, people:, ingredients:, components:) -> List<RuleIssue>
//   checkWeek(entries, dishes, swimDays:, people: ...)   -> List<RuleIssue>
//   weekRhythm(entries, dishes)                          -> WeekRhythm (counts for banners)
import '../../../core/db/database.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart' show daysBetweenDates, prepWeekStart;
import '../../cook/doneness.dart';
import '../../prep/prep_constants.dart' show weeknightMaxActiveMin, weeknightPreferredActiveMin;
import 'fridge_life.dart';

/// Eating-day target: a weeknight dinner that is 5-10 min on the stove (auto-plan bonus; 15 stays the soft limit, 30 the hard one).
const weeknightTargetActiveMin = 10;

enum Severity { block, warn, info }

class RuleIssue {
  final Severity severity;
  final String code;
  final String message;

  /// Arabic wording of [message] (null: fall back to English).
  final String? messageAr;

  /// 'him' | 'her' | null (whole table).
  final String? personId;
  final String? dishId;
  final DateTime? day;
  const RuleIssue(this.severity, this.code, this.message, {this.messageAr, this.personId, this.dishId, this.day});

  bool get isBlock => severity == Severity.block;
  @override
  String toString() => '${severity.name}:$code $message';
}

/// Highest severity first, then by code.
int compareIssues(RuleIssue a, RuleIssue b) {
  final c = a.severity.index.compareTo(b.severity.index);
  return c != 0 ? c : a.code.compareTo(b.code);
}

bool hasBlock(Iterable<RuleIssue> issues) => issues.any((i) => i.isBlock);

// ---------------------------------------------------------------------------
// Keyword tables
// ---------------------------------------------------------------------------

String _allergenEn(String k) {
  final t = k.trim().replaceAll('_', ' ');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

String _allergenAr(String k) => switch (k.trim().replaceAll('_', ' ').toLowerCase()) {
      'oats' => 'شوفان',
      'quinoa' => 'كينوا',
      'wheat bran' => 'نخالة القمح',
      'bulgur' => 'برغل',
      final o => o,
    };

String _norm(String s) => s.toLowerCase().replaceAll('_', ' ').trim();

RegExp _words(List<String> w) =>
    RegExp(r'(?<![a-z])(' + w.map(RegExp.escape).join('|') + r')(?![a-z])', caseSensitive: false);

final _cabbage = RegExp(r'(?<![a-z])cabbage|coleslaw|\bslaw\b|sauerkraut|kimchi|كرنب|ملفوف', caseSensitive: false);
final _pork = _words(['pork', 'bacon', 'ham', 'lard', 'prosciutto', 'pancetta', 'chorizo', 'pepperoni', 'خنزير']);
final _alcohol = _words(['wine', 'beer', 'vodka', 'rum', 'brandy', 'whisky', 'whiskey', 'mirin', 'sake', 'bourbon', 'liqueur', 'ale']);
final _allergens = <String, RegExp>{
  'oats': _words(['oat', 'oats', 'oatmeal', 'rolled oats', 'شوفان']),
  'quinoa': _words(['quinoa', 'كينوا']),
  // Arabic as whole words only (with و/ب/ال prefixes): ردة sits inside مسطردة (mustard) and
  // باردة (cold), which used to block dozens of dishes.
  'wheat bran': RegExp(r'(?<![a-z])bran(?![a-z])|(?<![\u0600-\u06FF])[وب]?(?:ال)?(?:ردة|ردّة|نخالة)(?![\u0600-\u06FF])', caseSensitive: false),
  'bulgur': _words(['bulgur', 'bulghur', 'burghul', 'برغل']),
};
final _salmon = _words(['salmon', 'سلمون']);
final _mincedChicken = RegExp(
    r'(minced|ground|mince)\s+chicken|chicken\s+(mince|kofta|burger|patt(y|ies)|meatball)|فراخ مفرومة|دجاج مفروم',
    caseSensitive: false);
final _okra = _words(['okra', 'bamia', 'bamya', 'بامية']);
final _molokhia = _words(['molokhia', 'mulukhiyah', 'jute', 'ملوخية']);
final _mushroom = _words(['mushroom', 'mushrooms', 'عيش الغراب', 'مشروم']);
final _liver = _words(['liver', 'كبدة']);
final _rawFish = RegExp(r'ceviche|tataki|sashimi|carpaccio|tartare|poke|raw (fish|tuna|salmon|shrimp)|smoked salmon|cured fish|gravlax|سيفيتشي',
    caseSensitive: false);
final _highMercury = RegExp(
    r'swordfish|shark|king mackerel|spanish mackerel|bluefin|tilefish|أبو سيف|ابو سيف|قرش|دراك|(?<![a-z])tuna steak',
    caseSensitive: false);
final _limitedFish = RegExp(r'grouper|emperor|hamour|وقار|شعور', caseSensitive: false);
final _cheese = RegExp(r'cheese|feta|halloumi|mozzarella|parmesan|ricotta|cheddar|جبن|حلومي|فيتا', caseSensitive: false);
// "ground" only with a meat: "Cumin (ground)" in a stew is not mince.
final _mince = RegExp(r'kofta|mince|ground (?:beef|lamb|meat|veal)|(?:beef|lamb|meat|veal)[ ,(]+ground|kebab|burger|meatball|كفتة|مفروم', caseSensitive: false);
// Minced MEAT in an ingredient line (not "garlic, minced"): decides for a dish that was never marked whole cut or not.
final _mincedMeat = RegExp(r'(?:beef|lamb|meat|veal) minced?\b|\bminced? (?:beef|lamb|meat|veal)|ground (?:beef|lamb|meat|veal)|(?:beef|lamb|meat|veal)[ ,(]+ground|لحم\S* مفروم', caseSensitive: false);

/// All text of a dish that exclusion/safety checks look at (lowercased).
class _Text {
  final String name;
  final List<String> ingredientTexts;
  final Set<String> flags;
  _Text(this.name, this.ingredientTexts, this.flags);
  String get all => '$name ${ingredientTexts.join(' ')}';
}

const redMeatTypes = {'beef', 'lamb'};
const seafoodTypes = {'fish', 'shrimp', 'seafood'};

List<IngredientLine> _allLines(Dish dish, Map<String, Component> components) {
  final lines = <IngredientLine>[...decodeList(dish.ingredientsJson, IngredientLine.fromJson)];
  for (final ref in decodeList(dish.componentsJson, DishComponentRef.fromJson)) {
    final c = components[ref.componentId];
    if (c != null) lines.addAll(decodeList(c.ingredientsJson, IngredientLine.fromJson));
  }
  return lines;
}

_Text _textOf(Dish dish, Map<String, Ingredient> ingredients, Map<String, Component> components) {
  final texts = <String>[];
  final flags = <String>{};
  for (final l in _allLines(dish, components)) {
    final ing = l.ingredientId == null ? null : ingredients[l.ingredientId];
    texts.add([l.name, ing?.nameEn, ing?.nameAr].whereType<String>().join(' '));
    if (ing != null) flags.addAll(decodeStrings(ing.flagsJson).map(_norm));
  }
  return _Text(dish.name, texts, flags);
}

// ---------------------------------------------------------------------------
// checkDish
// ---------------------------------------------------------------------------

/// Exclusion hits + TTC food-safety notes for one dish.
/// [people] decides who is checked (exclusions, ttcSafety). [ingredients] maps
/// id -> Ingredient (flags like `allergen:oats`, `her_excluded`, `no_cabbage`).
List<RuleIssue> checkDish(
  Dish dish, {
  required List<Person> people,
  required Map<String, Ingredient> ingredients,
  Map<String, Component> components = const {},
}) {
  final issues = <RuleIssue>[];
  final seen = <String>{};
  void add(RuleIssue i) {
    if (seen.add('${i.code}|${i.personId}|${i.message}')) issues.add(i);
  }

  final t = _textOf(dish, ingredients, components);
  final all = '${t.all} ${decodeStrings(dish.tagsJson).join(' ')}';
  final ids = people.map((p) => p.id).toSet();
  final hasHer = ids.contains('her') || people.isEmpty;
  final hasHim = ids.contains('him') || people.isEmpty;

  // --- ingredient flags -----------------------------------------------------
  for (final f in t.flags) {
    if (f.startsWith('allergen:') || f.startsWith('allergen ')) {
      add(RuleIssue(Severity.block, 'allergen', 'Allergen in this dish: ${_allergenEn(f.substring(9))} (allergy)', messageAr: 'فيه مادة مسببة للحساسية: ${_allergenAr(f.substring(9))} (حساسية)', dishId: dish.id));
    } else if (f == 'her excluded' && hasHer) {
      add(RuleIssue(Severity.block, 'her_excluded', 'Contains an ingredient she does not eat', messageAr: 'فيه مكوّن هي مبتاكلوش', personId: 'her', dishId: dish.id));
    } else if (f == 'him excluded' && hasHim) {
      add(RuleIssue(Severity.block, 'him_excluded', 'Contains an ingredient he does not eat', messageAr: 'فيه مكوّن هو مبياكلوش', personId: 'him', dishId: dish.id));
    } else if (f == 'no cabbage') {
      add(RuleIssue(Severity.block, 'no_cabbage', 'Contains cabbage (neither of you eats it)', messageAr: 'فيه كرنب (ولا واحد فيكم بياكله)', dishId: dish.id));
    } else if (f == 'no pork') {
      add(RuleIssue(Severity.block, 'pork', 'Contains pork', messageAr: 'فيه لحم خنزير', dishId: dish.id));
    } else if (f == 'no alcohol') {
      add(RuleIssue(Severity.block, 'alcohol', 'Contains alcohol', messageAr: 'فيه كحول', dishId: dish.id));
    } else if (f == 'raw fish' && people.any((p) => p.ttcSafety)) {
      add(RuleIssue(Severity.block, 'ttc_raw_fish', 'Raw or cured fish: not safe for her while trying to conceive', messageAr: 'سمك نيّ أو مملّح: مش آمن ليها وهي بتحاول تحمل', personId: 'her', dishId: dish.id));
    } else if (f == 'high mercury' && people.any((p) => p.ttcSafety)) {
      add(RuleIssue(Severity.block, 'ttc_mercury', 'High-mercury fish: avoid while trying to conceive', messageAr: 'سمك عالي الزئبق: يتجنب وهي بتحاول تحمل', personId: 'her', dishId: dish.id));
    } else if (f == 'unpasteurized' && people.any((p) => p.ttcSafety)) {
      add(RuleIssue(Severity.block, 'ttc_unpasteurized', 'Unpasteurized dairy: not safe for her', messageAr: 'ألبان غير مبسترة: مش آمنة ليها', personId: 'her', dishId: dish.id));
    }
  }

  // --- keyword fallbacks (hard household rules, even without flags) --------
  if (_cabbage.hasMatch(all)) {
    add(RuleIssue(Severity.block, 'no_cabbage', 'Contains cabbage (neither of you eats it)', messageAr: 'فيه كرنب (ولا واحد فيكم بياكله)', dishId: dish.id));
  }
  if (_pork.hasMatch(all)) add(RuleIssue(Severity.block, 'pork', 'Contains pork', messageAr: 'فيه لحم خنزير', dishId: dish.id));
  if (_alcohol.hasMatch(all)) {
    add(RuleIssue(Severity.block, 'alcohol', 'Contains alcohol (mirin: use rice vinegar + a little honey)', messageAr: 'فيه كحول (الميرين: استعمل خل الأرز مع شوية عسل)', dishId: dish.id));
  }
  _allergens.forEach((name, re) {
    if (re.hasMatch(all)) add(RuleIssue(Severity.block, 'allergen', 'Allergen in this dish: ${_allergenEn(name)} (allergy)', messageAr: 'فيه مادة مسببة للحساسية: ${_allergenAr(name)} (حساسية)', dishId: dish.id));
  });
  if (hasHim) {
    if (_salmon.hasMatch(all)) add(RuleIssue(Severity.block, 'him_excluded', 'Salmon is off his list', messageAr: 'السلمون مش على قايمته', personId: 'him', dishId: dish.id));
    if (_mincedChicken.hasMatch(all)) {
      add(RuleIssue(Severity.block, 'him_excluded', 'He does not eat minced chicken', messageAr: 'هو مبياكلش فراخ مفرومة', personId: 'him', dishId: dish.id));
    }
  }
  if (hasHer) {
    for (final e in [(_okra, 'okra'), (_molokhia, 'molokhia'), (_mushroom, 'mushrooms')]) {
      if (e.$1.hasMatch(all)) add(RuleIssue(Severity.block, 'her_excluded', 'She does not eat ${e.$2}', messageAr: 'هي مبتاكلش ${const {'okra': 'بامية', 'molokhia': 'ملوخية', 'mushrooms': 'مشروم'}[e.$2]}', personId: 'her', dishId: dish.id));
    }
  }

  // --- personal exclusion strings ------------------------------------------
  final haystack = _norm(all);
  for (final p in people) {
    for (final ex in decodeStrings(p.exclusionsJson)) {
      final needle = _norm(ex);
      if (needle.isEmpty) continue;
      final re = RegExp('(?<![a-z])${RegExp.escape(needle)}s?(?![a-z])', caseSensitive: false);
      if (re.hasMatch(haystack) || t.flags.contains(needle)) {
        add(RuleIssue(Severity.block, 'excluded', '${_label(p)} excludes "$ex"', messageAr: '${_labelAr(p)} مبياكلش "$ex"', personId: p.id, dishId: dish.id));
      }
    }
  }

  // --- TTC food safety (her portions) ---------------------------------------
  final ttc = people.any((p) => p.ttcSafety);
  if (ttc) {
    final type = dish.proteinType ?? '';
    final safety = SafetyInfo.parse(dish.safetyJson);
    // A whole cut (chops, steak, tenderloin) is never mince: "ground cumin" in its marinade must not trigger 71 C.
    final texts = t.ingredientTexts.join(' ');
    final isMince = (safety.wholeCut == null && _mincedMeat.hasMatch(texts)) ||
        !isWholeRedMeatCut(dish) && (_mince.hasMatch(dish.name) || _mince.hasMatch(texts));
    int? needed;
    String? why;
    String? whyAr;
    if (type == 'chicken') {
      needed = 74;
      why = 'Chicken to 74 C for her';
      whyAr = 'الفراخ لحد 74 درجة لها';
    } else if (isMince && (redMeatTypes.contains(type))) {
      needed = 71;
      why = 'Mince to 71 C for her';
      whyAr = 'اللحمة المفرومة لحد 71 درجة لها';
    } else if (redMeatTypes.contains(type) && !isWholeRedMeatCut(dish) && (safety.herTargetTempC ?? 0) >= 74) {
      // a braise or stew: cooked through long ago, the only temperature that matters is the reheat
      needed = 74;
      why = 'Cooked stew: reheat steaming hot, 74 C, for both';
      whyAr = 'أكل مطبوخ: يتسخّن لحد ما يطلع بخار، 74 درجة، للاتنين';
    } else if (redMeatTypes.contains(type)) {
      needed = 63;
      why = 'Beef/lamb to at least 63 C + 3 min rest for her (pull hers later than his)';
      whyAr = 'اللحمة/الضاني على الأقل 63 درجة + 3 دقايق راحة لها (طبقها يتسحب بعد طبقه)';
    } else if (type == 'fish') {
      needed = 63;
      why = 'Fish to 63 C / fully opaque for her';
      whyAr = 'السمك لحد 63 درجة / معتم تماما لها';
    } else if (type == 'shrimp' || type == 'seafood') {
      why = 'Shrimp and seafood fully opaque for her';
      whyAr = 'الجمبري والمأكولات البحرية تبقى معتمة تماما لها';
    } else if (type == 'eggs') {
      why = 'Eggs fully set for her';
      whyAr = 'البيض يتسوّى تماما لها';
    }
    if (why != null) add(RuleIssue(Severity.info, 'ttc_temp', why, messageAr: whyAr, personId: 'her', dishId: dish.id));
    if (needed != null && safety.herTargetTempC != null && safety.herTargetTempC! < needed) {
      add(RuleIssue(Severity.warn, 'ttc_temp_low', 'Her target temp ${safety.herTargetTempC} C is below the safe $needed C',
          messageAr: 'درجة حرارتها المستهدفة ${safety.herTargetTempC} أقل من الآمن $needed',
          personId: 'her', dishId: dish.id));
    }
    if (needed != null && safety.herTargetTempC == null && (type == 'chicken' || redMeatTypes.contains(type) || type == 'fish')) {
      add(RuleIssue(Severity.info, 'ttc_temp_missing', 'No target temp saved for her ($needed C is the rule)', messageAr: 'مفيش درجة حرارة محفوظة ليها (القاعدة $needed درجة)', personId: 'her', dishId: dish.id));
    }
    if (_rawFish.hasMatch(all)) {
      add(RuleIssue(Severity.block, 'ttc_raw_fish', 'Raw or cured fish: not safe for her while trying to conceive', messageAr: 'سمك نيّ أو مملّح: مش آمن ليها وهي بتحاول تحمل', personId: 'her', dishId: dish.id));
    }
    if (_highMercury.hasMatch(all)) {
      add(RuleIssue(Severity.block, 'ttc_mercury', 'High-mercury fish: avoid while trying to conceive', messageAr: 'سمك عالي الزئبق: يتجنب وهي بتحاول تحمل', personId: 'her', dishId: dish.id));
    }
    if (_limitedFish.hasMatch(all)) {
      add(RuleIssue(Severity.info, 'ttc_limited_fish', 'Grouper / emperor: at most once a week', messageAr: 'وقار / شعور: مرة واحدة في الأسبوع بالكتير', personId: 'her', dishId: dish.id));
    }
    if (_liver.hasMatch(all)) {
      add(RuleIssue(Severity.block, 'ttc_liver', 'Liver: avoid while trying to conceive', messageAr: 'الكبدة: تتجنب وهي بتحاول تحمل', personId: 'her', dishId: dish.id));
    }
    if (_cheese.hasMatch(all)) {
      add(RuleIssue(Severity.info, 'ttc_cheese', 'Pasteurized cheese only', messageAr: 'جبنة مبسترة بس', personId: 'her', dishId: dish.id));
    }
    final tags = decodeStrings(dish.tagsJson).map(_norm).toSet();
    final coldUse = dish.mealType == 'breakfast' ||
        dish.mealType == 'snack' ||
        tags.any((x) => const {'cold', 'office', 'box', 'meal prep', 'salad'}.contains(x));
    if (type == 'chicken' && coldUse) {
      add(RuleIssue(Severity.info, 'ttc_cold_chicken', 'Cooked cold chicken: eat within 3 days, reheat anything else steaming hot',
          messageAr: 'الفراخ المطبوخة الباردة: تتاكل في خلال 3 أيام، وأي حاجة تانية تتسخن لحد ما تطلع بخار',
          personId: 'her', dishId: dish.id));
    }
  }

  issues.sort(compareIssues);
  return issues;
}

String _label(Person p) => p.id == 'him' ? 'He' : (p.id == 'her' ? 'She' : p.name);
String _labelAr(Person p) => p.id == 'him' ? 'هو' : (p.id == 'her' ? 'هي' : p.name);

// ---------------------------------------------------------------------------
// Week rules
// ---------------------------------------------------------------------------

class WeekRhythm {
  final int dinners; // dinners planned (not skipped)
  final int chicken;
  final int redMeat;
  final int seafood;
  final int fish;
  final int shrimpOrSeafood;
  final int limitedFish; // grouper / emperor dinners
  final int carbDays;
  const WeekRhythm({
    this.dinners = 0,
    this.chicken = 0,
    this.redMeat = 0,
    this.seafood = 0,
    this.fish = 0,
    this.shrimpOrSeafood = 0,
    this.limitedFish = 0,
    this.carbDays = 0,
  });

  /// "3/3 chicken · 2/2 red meat · 1/2 seafood"
  String get summary => '$chicken/3 chicken · $redMeat/2 red meat · $seafood/2 seafood';
  String get summaryAr => '$chicken/3 فراخ · $redMeat/2 لحمة · $seafood/2 مأكولات بحرية';
}

bool _isDinner(PlanEntry e) => e.slot == 'dinner' && !e.deleted && e.status != 'skipped';

WeekRhythm weekRhythm(List<PlanEntry> entries, List<Dish> dishes) {
  final byId = {for (final d in dishes) d.id: d};
  var n = 0, ch = 0, rm = 0, fi = 0, sh = 0, lim = 0, carb = 0;
  for (final e in entries.where(_isDinner)) {
    if (e.carbDay) carb++;
    final d = e.dishId == null ? null : byId[e.dishId];
    if (d == null) continue;
    n++;
    switch (d.proteinType) {
      case 'chicken':
        ch++;
      case 'beef' || 'lamb':
        rm++;
      case 'fish':
        fi++;
      case 'shrimp' || 'seafood':
        sh++;
    }
    if (_limitedFish.hasMatch(d.name) || _limitedFish.hasMatch(d.nameAr ?? '')) lim++;
  }
  return WeekRhythm(
      dinners: n, chicken: ch, redMeat: rm, seafood: fi + sh, fish: fi, shrimpOrSeafood: sh, limitedFish: lim, carbDays: carb);
}

/// Is [d] a dish that mostly cooks itself (oven / passive / one pan)?
bool cooksItself(Dish d) {
  final tags = decodeStrings(d.tagsJson).map(_norm).toSet();
  final eq = _norm(d.equipment ?? '');
  if (tags.any((t) => const {'oven', 'passive', 'cooks itself', 'one pan', 'sheet pan', 'slow cook', 'roast'}.contains(t))) return true;
  if (RegExp(r'oven|slow cooker|air ?fryer|tray').hasMatch(eq)) return true;
  final steps = decodeList(d.stepsJson, CookStep.fromJson);
  return steps.any((s) => RegExp(r'\boven\b|\broast', caseSensitive: false).hasMatch(s.text)) &&
      (d.activeMin ?? 99) <= 20;
}

const _dayEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _dayAr = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];
String _dayNameEn(int weekday) => _dayEn[weekday - 1];
String _dayNameAr(int weekday) => _dayAr[weekday - 1];

/// Week-level rhythm and day rules. [entries] = the Fri..Thu plan entries.
/// [swimDays] = weekday ints (Mon=1..Sun=7) from Settings `train.schedule`.
List<RuleIssue> checkWeek(
  List<PlanEntry> entries,
  List<Dish> dishes, {
  List<int> swimDays = const [],
}) {
  final issues = <RuleIssue>[];
  final byId = {for (final d in dishes) d.id: d};
  final dinners = entries.where(_isDinner).toList()..sort((a, b) => a.day.compareTo(b.day));
  final r = weekRhythm(entries, dishes);
  final full = r.dinners >= 7;

  if (r.dinners < 7) {
    issues.add(RuleIssue(Severity.info, 'week_incomplete', '${r.dinners}/7 dinners planned', messageAr: '${r.dinners}/7 عشا مخطط'));
  }
  if (r.chicken > 3 || (full && r.chicken < 3)) {
    issues.add(RuleIssue(Severity.warn, 'rhythm_chicken', 'Chicken dinners ${r.chicken}/3 this week', messageAr: 'عشا الفراخ ${r.chicken}/3 الأسبوع ده'));
  }
  if (r.redMeat > 4 || (full && r.redMeat < 1)) {
    issues.add(RuleIssue(Severity.warn, 'rhythm_red_meat', 'Red meat dinners ${r.redMeat} (aim for 2, flexible 1-4)', messageAr: 'عشا اللحمة ${r.redMeat} (المستهدف 2، ومرن من 1 لـ 4)'));
  } else if (full && r.redMeat != 2) {
    issues.add(RuleIssue(Severity.info, 'rhythm_red_meat', 'Red meat dinners ${r.redMeat} (target 2)', messageAr: 'عشا اللحمة ${r.redMeat} (المستهدف 2)'));
  }
  if (r.seafood < 2 && full || r.seafood > 3) {
    issues.add(RuleIssue(Severity.warn, 'rhythm_seafood', 'Seafood dinners ${r.seafood}/2 this week (low-mercury only)', messageAr: 'عشا المأكولات البحرية ${r.seafood}/2 الأسبوع ده (قليل الزئبق بس)'));
  } else if (full && (r.fish < 1 || r.shrimpOrSeafood < 1)) {
    issues.add(RuleIssue(Severity.warn, 'rhythm_seafood_mix', 'Seafood should be 1 fish + 1 shrimp or seafood soup', messageAr: 'المأكولات البحرية تبقى سمكة + جمبري أو شوربة مأكولات بحرية'));
  }
  if (r.limitedFish > 1) {
    issues.add(RuleIssue(Severity.warn, 'limited_fish', 'Grouper / emperor ${r.limitedFish}x: at most 1x a week', messageAr: 'وقار / شعور ${r.limitedFish} مرات: مرة واحدة في الأسبوع بالكتير'));
  }

  for (final e in dinners) {
    final d = e.dishId == null ? null : byId[e.dishId];
    if (d == null) continue;
    final wd = e.day.weekday;
    final life = fridgeOnlyDays(d);
    if (life != null && !fridgeLifeOk(d, e.day)) {
      final n = daysBetweenDates(prepWeekStart(e.day), e.day);
      issues.add(RuleIssue(Severity.warn, 'fridge_life',
          '${d.name} is not for the freezer and keeps $life ${life == 1 ? 'day' : 'days'} in the fridge: too old by ${_dayNameEn(wd)} (cook day +$n). Move it earlier in the week.',
          messageAr: '${d.nameAr ?? d.name} مش للفريزر وبتتحفظ $life ${life == 1 ? 'يوم' : 'أيام'} في التلاجة: هتبقى قديمة بحلول ${_dayNameAr(wd)}. قدّمها في الأسبوع.',
          dishId: d.id, day: e.day));
    }
    if (wd == DateTime.saturday) continue; // chef's night: anything goes
    if (wd == DateTime.friday) {
      if (!cooksItself(d)) {
        issues.add(RuleIssue(Severity.warn, 'friday_passive', 'Friday dinner should cook itself (oven / passive): ${d.name}',
            messageAr: 'عشا الجمعة يفضل يستوي لوحده (فرن / من غير مجهود): ${d.nameAr ?? d.name}',
            dishId: d.id, day: e.day));
      }
      continue;
    }
    final active = d.activeMin;
    if (d.difficulty != 'easy' || (active != null && active > weeknightMaxActiveMin)) {
      issues.add(RuleIssue(Severity.warn, 'weeknight_hard',
          'Weeknight dinner should be easy, $weeknightMaxActiveMin min active or less (passive oven/air-fryer/pressure-cooker time is fine): ${d.name}${active != null ? ' ($active min)' : ''}',
          messageAr: 'عشا أيام الأسبوع يبقى سهل و$weeknightMaxActiveMin دقيقة شغل فعلي أو أقل (وقت الفرن أو القلاية الهوائية أو حلة الضغط مش محسوب): ${d.nameAr ?? d.name}${active != null ? ' ($active دقيقة)' : ''}',
          dishId: d.id, day: e.day));
    } else if (active != null && active > weeknightPreferredActiveMin) {
      issues.add(RuleIssue(Severity.info, 'weeknight_long_active',
          'Weeknight active time is $active min (preferred: $weeknightPreferredActiveMin min or less; passive cook time is fine): ${d.name}',
          messageAr: 'الشغل الفعلي في عشا يوم الأسبوع $active دقيقة (المفضل: $weeknightPreferredActiveMin دقيقة أو أقل؛ وقت السوى السلبي عادي): ${d.nameAr ?? d.name}',
          dishId: d.id, day: e.day));
    }
  }

  // repeats
  final counts = <String, int>{};
  for (final e in dinners) {
    if (e.dishId != null) counts[e.dishId!] = (counts[e.dishId!] ?? 0) + 1;
  }
  counts.forEach((id, n) {
    if (n > 1) issues.add(RuleIssue(Severity.warn, 'repeat', '${byId[id]?.name ?? id} is planned $n times this week',
        messageAr: '${byId[id]?.nameAr ?? byId[id]?.name ?? id} مخطط $n مرات الأسبوع ده', dishId: id));
  });

  // carb days
  if (r.carbDays > 3 || (full && r.carbDays < 2)) {
    // Without a swim schedule the carb days are the user's call: only nudge.
    final soft = swimDays.isEmpty && r.carbDays < 2;
    issues.add(RuleIssue(soft ? Severity.info : Severity.warn, 'carb_days', 'Measured-carb dinners ${r.carbDays} (aim for 2-3 a week)', messageAr: 'عشا النشويات المحسوبة ${r.carbDays} (المستهدف 2-3 في الأسبوع)'));
  }
  if (swimDays.isNotEmpty) {
    for (final e in dinners.where((e) => e.carbDay)) {
      final wd = e.day.weekday;
      final prev = wd == 1 ? 7 : wd - 1;
      if (!swimDays.contains(wd) && !swimDays.contains(prev)) {
        issues.add(RuleIssue(Severity.info, 'carb_not_swim', 'Carb dinner is not on or after a swim day', messageAr: 'عشا النشويات مش في يوم السباحة أو بعده', day: e.day));
      }
    }
  }
  issues.sort(compareIssues);
  return issues;
}
