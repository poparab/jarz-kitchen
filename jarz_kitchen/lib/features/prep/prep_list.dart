// Weekly mise en place: which component batches (sauces, pickles, rubs, bases...) to make,
// in which prep session, and what each costs in time. Pure Dart (no Flutter, no database).
// Contract: app/CONTRACT_mise.md section 4.
//
// Day indexes count from the prep-week Friday: Fri 0, Sat 1, Sun 2, Mon 3, Tue 4, Wed 5, Thu 6.
import '../../core/providers.dart' show addDays;
import 'dart:convert';
import 'dart:math' as math;

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import 'at_thaw.dart' show pastWindow;
import 'prep_constants.dart' as pc;
import 'scheduler.dart';

export 'prep_constants.dart' show sessionWindowMin;

/// Safety margin on every batch (contract: 1.15).
const batchBuffer = 1.15;


/// Default mid-week session day: Tuesday = index 4.
const defaultMidweekIndex = 4;

const sessionKinds = ['friday', 'saturday', 'midweek'];

/// Settings key holding the mid-week session weekday (DateTime.monday..sunday, default Tuesday).
const midweekDaySettingKey = 'prep.midweekDay';

/// Weekday number (DateTime.monday..sunday) -> day index from the prep-week Friday.
int dayIndexOfWeekday(int weekday) => (weekday - DateTime.friday) % 7;

/// Inverse of [dayIndexOfWeekday]: day index from the prep-week Friday -> DateTime weekday.
int weekdayOfDayIndex(int index) => (index + DateTime.friday - 1) % 7 + 1;

/// Weekdays the mid-week session can be moved to (Sunday..Wednesday). Friday and Saturday are the
/// big prep days and fall back to Tuesday in [midweekIndexFromWeekday].
const midweekPickableWeekdays = [DateTime.sunday, DateTime.monday, DateTime.tuesday, DateTime.wednesday];

/// Mid-week session index from the stored weekday; Friday/Saturday/invalid fall back to Tuesday.
int midweekIndexFromWeekday(int? weekday) {
  if (weekday == null || weekday < 1 || weekday > 7) return defaultMidweekIndex;
  final i = dayIndexOfWeekday(weekday);
  return i < 2 ? defaultMidweekIndex : i;
}

/// Whole days from [weekStart] to [d], ignoring clock time and daylight saving.
int dayIndex(DateTime weekStart, DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(weekStart.year, weekStart.month, weekStart.day)).inDays;

DateTime _dayAt(DateTime weekStart, int i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i);

/// A component with everything the engine needs, decoded from a [Component] row.
class MiseComponent {
  final String id;
  final String name;
  final String? nameAr;
  final String role;
  final List<IngredientLine> lines;
  final List<BiText> steps;
  final int? keepsDays;
  final bool freezable;
  final int? freezerDays;
  final double? yieldQty;
  final String? yieldUnit;
  final List<IngredientLine> finish;
  final ComponentPrep prep;
  const MiseComponent({
    required this.id,
    required this.name,
    this.nameAr,
    this.role = 'sauce',
    this.lines = const [],
    this.steps = const [],
    this.keepsDays,
    this.freezable = false,
    this.freezerDays,
    this.yieldQty,
    this.yieldUnit,
    this.finish = const [],
    this.prep = const ComponentPrep(),
  });

  factory MiseComponent.fromRow(Component c) => MiseComponent(
        id: c.id,
        name: c.name,
        nameAr: c.nameAr,
        role: c.role,
        lines: decodeList(c.ingredientsJson, IngredientLine.fromJson),
        steps: decodeBiTexts(c.stepsJson),
        keepsDays: c.keepsDays,
        freezable: c.freezable,
        freezerDays: c.freezerDays,
        yieldQty: c.yieldQty,
        yieldUnit: c.yieldUnit,
        finish: decodeList(c.finishJson, IngredientLine.fromJson),
        prep: ComponentPrep.parse(c.prepJson),
      );

  /// Fridge days of the base (a safe default when the seed has none).
  int get fridgeDays => keepsDays ?? 3;
  int get freezerShelfDays => freezerDays ?? pc.freezerShelfDays;
  String get unit => yieldUnit ?? 'g';
  String nameFor(bool arabic) => arabic && (nameAr ?? '').isNotEmpty ? nameAr! : name;
}

/// An amount of a component one dinner needs.
class MiseNeed {
  final String componentId;
  final DateTime day;
  final double qty;
  final String? unit;
  final String dishId;
  final String dishName;

  /// The dish's Friday "marinate (fridge, up to N h)" step runs out before this dinner, so a
  /// non-freezable marinade is mixed on the cook day instead of in a prep session.
  final bool windowPassed;
  const MiseNeed({required this.componentId, required this.day, required this.qty, this.unit, this.dishId = '', this.dishName = '', this.windowPassed = false});
}

/// Active stock of a component (from [PrepBatch] rows).
class StockBatch {
  final String id;
  final String componentId;
  final double qtyLeft;
  final DateTime useBy;
  final String location;
  const StockBatch({required this.id, required this.componentId, required this.qtyLeft, required this.useBy, this.location = 'fridge'});
  factory StockBatch.fromRow(PrepBatch b) =>
      StockBatch(id: b.id, componentId: b.componentId, qtyLeft: b.qtyLeft, useBy: b.useBy, location: b.location);
}

/// Key suffix of a top-up batch.
const topUpSuffix = '+top';

/// One batch to make in a session.
class PlannedBatch {
  /// `<componentId>@<session>` (+ `~frozen` for the freezer fallback). Unique within a week.
  final String key;
  final String componentId;
  final String name;
  final String? nameAr;
  final String role;

  /// friday | saturday | midweek
  final String session;
  final bool frozen;

  /// Sum of the needs this batch covers (before the buffer).
  final double needQty;

  /// Batch amount = needQty x 1.15.
  final double qty;
  final String unit;

  /// Recipe multiplier (qty / yield).
  final double scale;
  final List<IngredientLine> lines;
  final List<BiText> steps;
  final int activeMin;
  final int passiveMin;

  /// Minutes of soaking done the night before the session (0 = none); see [ComponentPrep.soakBefore].
  final int soakMin;

  /// hands | burner | oven | passive
  final String resource;

  /// him | her | either
  final String who;
  final String? container;
  final String? containerAr;

  /// Last day (inclusive) the fridge / freezer batch is good for.
  final DateTime useBy;

  /// Day indexes of the first and last need it serves.
  final int firstNeedDay;
  final int lastNeedDay;
  final List<String> forDishes;

  /// Why this is a second (later) batch of the same component in the week: the first batch's shelf
  /// life does not reach this batch's dinners. Null for the first batch.
  final String? why;
  final String? whyAr;

  /// An acid marinade that is mixed on the cook day when the chicken is taken out (not a prep-session
  /// job): it needs no task in any session, but its ingredients are still shopped for.
  final bool atThaw;

  /// Acid lines (lemon, lime, vinegar, juice...) kept out of a freezable marinade: they are added when
  /// the bag thaws, never frozen with the meat (house rule). Scaled to this batch.
  final List<IngredientLine> atThawLines;

  /// Shelf life in days, fixed when the batch is planned: ticking the jar uses made-on + this, so
  /// moving the session day afterwards never shortens it.
  final int? storedShelfDays;
  const PlannedBatch({
    required this.key,
    required this.componentId,
    required this.name,
    this.nameAr,
    this.role = 'sauce',
    required this.session,
    this.frozen = false,
    required this.needQty,
    required this.qty,
    required this.unit,
    required this.scale,
    this.lines = const [],
    this.steps = const [],
    required this.activeMin,
    this.passiveMin = 0,
    this.soakMin = 0,
    this.resource = 'hands',
    this.who = 'either',
    this.container,
    this.containerAr,
    required this.useBy,
    required this.firstNeedDay,
    required this.lastNeedDay,
    this.forDishes = const [],
    this.why,
    this.whyAr,
    this.atThaw = false,
    this.atThawLines = const [],
    this.storedShelfDays,
  });

  int get totalMin => activeMin + passiveMin;

  /// R7-U3: the minutes the batch's row shows in a session (the scheduled task's own length). The one source for the row,
  /// the "Biggest jobs" line and the "drop one" advice: a hands job is its hands-on minutes; a burner, oven or passive job
  /// is its whole time.
  int get rowMinutes => (resource == 'burner' || resource == 'oven' || resource == 'passive') ? math.max(1, totalMin) : activeMin;

  /// The same batch with a few fields changed (re-sessioned catch-up work, merged split-freeze task).
  PlannedBatch copyWith({String? session, double? qty, double? needQty, double? scale, List<IngredientLine>? lines, List<IngredientLine>? atThawLines, int? activeMin, int? passiveMin, bool? atThaw}) => PlannedBatch(
        key: key,
        componentId: componentId,
        name: name,
        nameAr: nameAr,
        role: role,
        session: session ?? this.session,
        frozen: frozen,
        needQty: needQty ?? this.needQty,
        qty: qty ?? this.qty,
        unit: unit,
        scale: scale ?? this.scale,
        lines: lines ?? this.lines,
        steps: steps,
        activeMin: activeMin ?? this.activeMin,
        passiveMin: passiveMin ?? this.passiveMin,
        soakMin: soakMin,
        resource: resource,
        who: who,
        container: container,
        containerAr: containerAr,
        useBy: useBy,
        firstNeedDay: firstNeedDay,
        lastNeedDay: lastNeedDay,
        forDishes: forDishes,
        why: why,
        whyAr: whyAr,
        atThaw: atThaw ?? this.atThaw,
        atThawLines: atThawLines ?? this.atThawLines,
        storedShelfDays: storedShelfDays,
      );
  String get location => frozen ? 'freezer' : 'fridge';

  /// A top-up batch (the plan grew after this component was made): its key ends with [topUpSuffix].
  bool get isTopUp => key.endsWith(topUpSuffix);

  /// The extra batch that makes up [diff] of this component for [session] (the same jar, scaled down to
  /// the shortfall; its shelf life is the original's, counted from [shelf]).
  PlannedBatch topUp(double diff, {required String session, required int shelf}) {
    final f = qty <= 0 ? 1.0 : diff / qty;
    return PlannedBatch(
      key: '${key.endsWith(topUpSuffix) ? key : '$key$topUpSuffix'}',
      componentId: componentId,
      name: name,
      nameAr: nameAr,
      role: role,
      session: session,
      frozen: frozen,
      needQty: diff,
      qty: diff,
      unit: unit,
      scale: scale * f,
      lines: [for (final l in lines) IngredientLine(ingredientId: l.ingredientId, name: l.name, nameAr: l.nameAr, qty: l.qty == null ? null : l.qty! * f, unit: l.unit, note: l.note, group: l.group, finisher: l.finisher)],
      steps: steps,
      activeMin: activeMin,
      passiveMin: passiveMin,
      soakMin: soakMin,
      resource: resource,
      who: who,
      container: container,
      containerAr: containerAr,
      useBy: useBy,
      firstNeedDay: firstNeedDay,
      lastNeedDay: lastNeedDay,
      forDishes: forDishes,
      why: why,
      whyAr: whyAr,
      atThaw: false,
      atThawLines: atThawLines,
      storedShelfDays: storedShelfDays ?? shelf,
    );
  }

  /// Shelf life in days (fridge keepsDays, or freezer days when frozen) for a batch made in the
  /// session held on [sessionDay].
  int shelfDays(DateTime sessionDay) {
    if (storedShelfDays != null) return storedShelfDays!;
    final n = dayIndex(sessionDay, useBy);
    return n < 0 ? 0 : n;
  }

  /// The one use-by formula: made on + shelf days (fridge keepsDays, freezer -> freezerDays).
  /// Used by the batch sheet, the label, the stock row and the Prep fridge.
  DateTime useByWhenMadeOn(DateTime madeOn, DateTime sessionDay) {
    final m = DateTime(madeOn.year, madeOn.month, madeOn.day);
    return DateTime(m.year, m.month, m.day + shelfDays(sessionDay));
  }
  String get taskId => 'cmp-$key';
  String get taskKey => 'component:$taskId';

  Map<String, dynamic> toJson() => {
        'key': key,
        'componentId': componentId,
        'name': name,
        if (nameAr != null) 'nameAr': nameAr,
        'role': role,
        'session': session,
        'frozen': frozen,
        'needQty': needQty,
        'qty': qty,
        'unit': unit,
        'scale': scale,
        'lines': lines.map((e) => e.toJson()).toList(),
        'steps': steps.map((e) => e.toJson()).toList(),
        'activeMin': activeMin,
        'passiveMin': passiveMin,
        if (soakMin > 0) 'soakMin': soakMin,
        'resource': resource,
        'who': who,
        if (container != null) 'container': container,
        if (containerAr != null) 'containerAr': containerAr,
        'useBy': useBy.toIso8601String(),
        'firstNeedDay': firstNeedDay,
        'lastNeedDay': lastNeedDay,
        'forDishes': forDishes,
        if (why != null) 'why': why,
        if (whyAr != null) 'whyAr': whyAr,
        if (atThaw) 'atThaw': true,
        if (atThawLines.isNotEmpty) 'atThawLines': atThawLines.map((e) => e.toJson()).toList(),
        if (storedShelfDays != null) 'shelfDays': storedShelfDays,
      };

  factory PlannedBatch.fromJson(Map<String, dynamic> j) => PlannedBatch(
        key: j['key'] as String? ?? '',
        componentId: j['componentId'] as String? ?? '',
        name: j['name'] as String? ?? '',
        nameAr: j['nameAr'] as String?,
        role: j['role'] as String? ?? 'sauce',
        session: j['session'] as String? ?? 'friday',
        frozen: j['frozen'] as bool? ?? false,
        needQty: (j['needQty'] as num?)?.toDouble() ?? 0,
        qty: (j['qty'] as num?)?.toDouble() ?? 0,
        unit: j['unit'] as String? ?? 'g',
        scale: (j['scale'] as num?)?.toDouble() ?? 1,
        lines: (j['lines'] as List?)?.whereType<Map>().map((m) => IngredientLine.fromJson(Map<String, dynamic>.from(m))).toList() ?? const [],
        steps: (j['steps'] as List?)?.whereType<Map>().map((m) => BiText.fromJson(Map<String, dynamic>.from(m))).toList() ?? const [],
        activeMin: (j['activeMin'] as num?)?.round() ?? 10,
        passiveMin: (j['passiveMin'] as num?)?.round() ?? 0,
        soakMin: (j['soakMin'] as num?)?.round() ?? 0,
        resource: j['resource'] as String? ?? 'hands',
        who: j['who'] as String? ?? 'either',
        container: j['container'] as String?,
        containerAr: j['containerAr'] as String?,
        useBy: DateTime.tryParse(j['useBy'] as String? ?? '') ?? DateTime.now(),
        firstNeedDay: (j['firstNeedDay'] as num?)?.round() ?? 0,
        lastNeedDay: (j['lastNeedDay'] as num?)?.round() ?? 0,
        forDishes: (j['forDishes'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        why: j['why'] as String?,
        whyAr: j['whyAr'] as String?,
        atThaw: j['atThaw'] == true,
        atThawLines: (j['atThawLines'] as List?)?.whereType<Map>().map((m) => IngredientLine.fromJson(Map<String, dynamic>.from(m))).toList() ?? const [],
        storedShelfDays: (j['shelfDays'] as num?)?.round(),
      );
}

/// A need the engine could not plan.
class PrepFlag {
  final String componentId;
  final String name;
  final String? nameAr;
  final String dishName;
  final DateTime day;
  const PrepFlag({required this.componentId, required this.name, this.nameAr, required this.dishName, required this.day});

  Map<String, dynamic> toJson() => {
        'componentId': componentId,
        'name': name,
        if (nameAr != null) 'nameAr': nameAr,
        'dishName': dishName,
        'day': day.toIso8601String(),
      };
  factory PrepFlag.fromJson(Map<String, dynamic> j) => PrepFlag(
        componentId: j['componentId'] as String? ?? '',
        name: j['name'] as String? ?? '',
        nameAr: j['nameAr'] as String?,
        dishName: j['dishName'] as String? ?? '',
        day: DateTime.tryParse(j['day'] as String? ?? '') ?? DateTime.now(),
      );
}

/// A batch the fitter moved to another session, or a big job named in an overrun hint.
class FitNote {
  final String name;
  final String? nameAr;
  final String from;
  final String to;
  final int minutes;
  const FitNote({required this.name, this.nameAr, this.from = '', this.to = '', this.minutes = 0});
  Map<String, dynamic> toJson() => {'name': name, if (nameAr != null) 'nameAr': nameAr, 'from': from, 'to': to, 'minutes': minutes};
  factory FitNote.fromJson(Map<String, dynamic> j) => FitNote(
        name: j['name'] as String? ?? '',
        nameAr: j['nameAr'] as String?,
        from: j['from'] as String? ?? '',
        to: j['to'] as String? ?? '',
        minutes: (j['minutes'] as num?)?.round() ?? 0,
      );
}

class PrepList {
  final List<PlannedBatch> batches;
  final List<PrepFlag> flags;

  /// Batches moved between sessions to make the sessions fit their windows (see session_fit.dart).
  final List<FitNote> moved;

  /// Per session: the biggest component jobs, named when the session still overruns after fitting.
  final Map<String, List<FitNote>> hints;
  const PrepList(this.batches, this.flags, {this.moved = const [], this.hints = const {}});

  /// The batches made in [session] (at-thaw marinades are not prep-session work, see [atThawFor]).
  List<PlannedBatch> forSession(String session) => [for (final b in batches) if (b.session == session && !b.atThaw) b];

  /// Marinades mixed on the cook day when the protein is taken out, planned against [session].
  List<PlannedBatch> atThawFor(String session) => [for (final b in batches) if (b.session == session && b.atThaw) b];
  bool get isEmpty => batches.isEmpty;

}

/// R8-U2: the list without the batches whose every dinner is over (their last need is before [todayIdx], the number of days
/// since the week's Friday). The split into sessions is fitted over the WHOLE week, so Friday, Saturday and mid-week keep
/// agreeing on who makes what; only what no dinner ahead needs any more is dropped, afterwards.
PrepList withoutPastBatches(PrepList list, int todayIdx) => PrepList(
      [for (final b in list.batches) if (b.lastNeedDay >= todayIdx) b],
      list.flags,
      moved: list.moved,
      hints: list.hints,
    );

/// Active minutes after sub-linear scaling: x(1 + 0.3 (scale - 1)), at least 1.
int scaledActiveMin(int baseMin, double scale) {
  final f = 1 + 0.3 * (scale - 1);
  return math.max(1, (baseMin * (f < 0.5 ? 0.5 : f)).ceil());
}

List<IngredientLine> scaleLines(List<IngredientLine> lines, double factor) => [
      for (final l in lines)
        IngredientLine(
          ingredientId: l.ingredientId,
          name: l.name,
          nameAr: l.nameAr,
          qty: l.qty == null ? null : double.parse((l.qty! * factor).toStringAsFixed(2)),
          unit: l.unit,
          note: l.note,
          group: l.group,
          finisher: l.finisher,
        ),
    ];

class _Acc {
  final String session;
  final bool frozen;
  double qty = 0;
  int first = 99;
  int last = -1;
  final dishes = <String>[];
  _Acc(this.session, this.frozen);
  void add(MiseNeed n, int day, double q) {
    qty += q;
    if (day < first) first = day;
    if (day > last) last = day;
    if (n.dishName.isNotEmpty && !dishes.contains(n.dishName)) dishes.add(n.dishName);
  }
}

const _dayNames = ['Friday', 'Saturday', 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday'];
const _dayNamesAr = ['الجمعة', 'السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'];
String _dayName(int i) => _dayNames[i.clamp(0, 6)];
String _dayNameAr(int i) => _dayNamesAr[i.clamp(0, 6)];

String _sessionLabel(String s) => switch (s) { 'friday' => 'Friday', 'saturday' => 'Saturday', _ => 'mid-week' };
String _sessionLabelAr(String s) => switch (s) { 'friday' => 'الجمعة', 'saturday' => 'السبت', _ => 'منتصف الأسبوع' };

final _acidWord = RegExp(r'lemon|lime|vinegar|orange|pomegranate|citrus|tamarind', caseSensitive: false);
final _notAcid = RegExp(r'lemongrass|lemon grass|leaf|leaves|zest|peel|rind|kaffir', caseSensitive: false);

/// An acid ingredient (lemon, lime, vinegar, orange or pomegranate juice or molasses, tamarind).
/// Lemongrass, lime leaves and zest are not acids. Acid never freezes with the meat.
bool isAcidLine(IngredientLine l) => _acidWord.hasMatch(l.name) && !_notAcid.hasMatch(l.name);

/// The one rule for "this marinade need is mixed on the cook day": a marinade that cannot be frozen
/// and whose fridge life (or whose dish's marinate window) ends before the dinner. [dayIdx] counts
/// from the prep-week Friday. Used by the prep list, the cook-day note, the bag label and Today.
bool needIsAtThaw(MiseComponent c, int dayIdx, {bool windowPassed = false}) =>
    c.role == 'marinade' && !c.freezable && dayIdx > 0 && (windowPassed || dayIdx > c.fridgeDays);

final _rawName = RegExp(r'\braw\b|kofta|kebab|mince|minced');

/// Raw, freezable marinade / minced-meat components (contract section 5): fridge 2 d at most, so they
/// are made ONCE on Friday and frozen when any dinner uses them after day 2.
bool isRawComponent(MiseComponent c) {
  if (!c.freezable) return false;
  if (c.role == 'marinade') return true;
  return _rawName.hasMatch('${c.id} ${c.name}'.toLowerCase());
}

final _proteinWord = RegExp(r'beef|chicken|lamb|steak|tenderloin|thigh|meat|fish|shrimp|prawn');
final _freezeOnly = RegExp(r'^(then )?(bag and )?freeze(s)? (it )?flat$');
final _proteinAction = RegExp(r'\b(coat|coats|rub|rubs|marinate|marinates|goes on|freeze flat|freezes flat|bag the|add the (cubed|sliced|diced))\b');

/// Component steps without the clauses that handle the protein (those belong to the dish's own
/// "portion / marinate / freeze" task, not to the sauce or marinade batch).
List<BiText> componentOnlySteps(String role, List<BiText> steps) {
  if (role != 'marinade' && role != 'rub') return steps;
  final out = <BiText>[];
  for (final st in steps) {
    final clauses = [for (final c in st.text.split(RegExp(r'[;.]\s*'))) if (c.trim().isNotEmpty) c.trim()];
    final kept = [
      for (final c in clauses)
        if (!(_proteinWord.hasMatch(c.toLowerCase()) && _proteinAction.hasMatch(c.toLowerCase())) && !_freezeOnly.hasMatch(c.toLowerCase())) c,
    ];
    if (kept.isEmpty) continue;
    out.add(kept.length == clauses.length ? st : BiText('${kept.join('. ')}.'));
  }
  return out;
}

/// Plans the week's component batches.
///
/// For every component the needs are walked by day. Stock on hand (FIFO, still good on the need
/// day) is used first. A batch made in session S covers a need on day D when 0 <= D - S <=
/// fridge days; Friday is preferred, then Saturday, then mid-week. A need no session can cover is
/// made on Friday and frozen when the component is freezable, otherwise it is flagged.
PrepList buildPrepList({
  required DateTime weekStart,
  required List<MiseNeed> needs,
  required Map<String, MiseComponent> components,
  List<StockBatch> stock = const [],
  int midweekIndex = defaultMidweekIndex,
  double buffer = batchBuffer,

  /// `<componentId>@<session>` pairs the planner should skip when another session can cover the
  /// need (used by the window fitter to move a batch later).
  Set<String> avoid = const {},

  /// componentId -> the latest session (0 Friday, 1 Saturday, 2 mid-week) a batch of it may be made in: a dish
  /// task that coats with it runs in that session (R3-U1).
  Map<String, int> maxSession = const {},
}) {
  const sessionOrder = {'friday': 0, 'saturday': 1, 'midweek': 2};
  final sessionIdx = <String, int>{'friday': 0, 'saturday': 1, 'midweek': midweekIndex < 2 ? defaultMidweekIndex : midweekIndex};
  final byComp = <String, List<MiseNeed>>{};
  for (final n in needs) {
    if (n.qty <= 0 || !components.containsKey(n.componentId)) continue;
    byComp.putIfAbsent(n.componentId, () => []).add(n);
  }
  final left = <String, double>{for (final s in stock) s.id: s.qtyLeft};
  final stockBy = <String, List<StockBatch>>{};
  for (final s in stock) {
    stockBy.putIfAbsent(s.componentId, () => []).add(s);
  }
  for (final l in stockBy.values) {
    l.sort((a, b) => a.useBy.compareTo(b.useBy));
  }

  final batches = <PlannedBatch>[];
  final flags = <PrepFlag>[];
  final ids = byComp.keys.toList()..sort();
  for (final cid in ids) {
    final c = components[cid]!;
    final list = byComp[cid]!..sort((a, b) => a.day.compareTo(b.day));
    final accs = <String, _Acc>{};
    final raw = isRawComponent(c);
    final rawLimit = math.min(c.fridgeDays, pc.fridgeDinnerDays);
    final rawLeft = <(MiseNeed, int, double)>[];
    final open = <(MiseNeed, int, double)>[];
    final atThawNeeds = <(MiseNeed, int, double)>[];
    for (final n in list) {
      final d = dayIndex(weekStart, n.day);
      var qty = n.qty;
      // 1. stock on hand
      for (final s in stockBy[cid] ?? const <StockBatch>[]) {
        if (qty <= 1e-9) break;
        final avail = left[s.id] ?? 0;
        if (avail <= 1e-9) continue;
        if (dayIndex(weekStart, s.useBy) < d) continue; // gone bad before this dinner
        final take = math.min(avail, qty);
        left[s.id] = avail - take;
        qty -= take;
      }
      if (qty <= 1e-9) continue;
      if (needIsAtThaw(c, d, windowPassed: n.windowPassed)) {
        atThawNeeds.add((n, d, qty));
        continue;
      }
      if (raw) {
        rawLeft.add((n, d, qty));
        continue;
      }
      open.add((n, d, qty));
    }
    // A freezable component needed both inside and beyond what the Friday fridge batch reaches is
    // cooked ONCE on Friday: the needs within reach come from the fridge portion, the later ones
    // from a frozen portion made in the same Friday session (thaw as needed). It is not re-made on
    // Saturday or mid-week.
    final splitFreeze = c.freezable &&
        !avoid.contains('$cid@friday') &&
        open.any((e) => e.$2 <= c.fridgeDays) &&
        open.any((e) => e.$2 > c.fridgeDays && e.$2 <= c.freezerShelfDays);
    if (splitFreeze) {
      final acc = accs.putIfAbsent('friday~frozen', () => _Acc('friday', true));
      for (final e in open.where((e) => e.$2 > c.fridgeDays && e.$2 <= c.freezerShelfDays).toList()) {
        acc.add(e.$1, e.$2, e.$3);
        open.remove(e);
      }
    }
    for (final (n, d, qty) in open) {
      // 2. fridge session (Friday, then mid-week, then Saturday: the short Saturday is the last
      // resort, the Tuesday session is where fresh second batches belong)
      String? chosen;
      // A component is prepped once per week: a batch of it already planned in some session wins
      // whenever it still keeps until this need (a second batch only when it would not).
      for (final s in const ['friday', 'midweek', 'saturday']) {
        final si = sessionIdx[s]!;
        if ((maxSession[cid] ?? 9) < sessionOrder[s]!) continue;
        if (accs.containsKey(s) && si <= d && d - si <= c.fridgeDays) {
          chosen = s;
          break;
        }
      }
      for (final respectAvoid in avoid.isEmpty ? const [false] : const [true, false]) {
        if (chosen != null) break;
        for (final s in const ['friday', 'midweek', 'saturday']) {
          final si = sessionIdx[s]!;
          if (respectAvoid && avoid.contains('$cid@$s')) continue;
          if ((maxSession[cid] ?? 9) < sessionOrder[s]!) continue;
          if (si <= d && d - si <= c.fridgeDays) {
            chosen = s;
            break;
          }
        }
      }
      final pick = chosen;
      if (pick != null) {
        accs.putIfAbsent(pick, () => _Acc(pick, false)).add(n, d, qty);
      } else if (c.freezable && d <= c.freezerShelfDays) {
        accs.putIfAbsent('friday~frozen', () => _Acc('friday', true)).add(n, d, qty);
      } else if (maxSession.containsKey(cid) && const ['friday', 'midweek', 'saturday'].any((x) => sessionIdx[x]! <= d && d - sessionIdx[x]! <= c.fridgeDays)) {
        // the early session cannot keep it until this dinner (the dinner is already past its own fridge life): a later session still makes it, never leave the dish without it
        final later = const ['friday', 'midweek', 'saturday'].firstWhere((x) => sessionIdx[x]! <= d && d - sessionIdx[x]! <= c.fridgeDays);
        accs.putIfAbsent(later, () => _Acc(later, false)).add(n, d, qty);
      } else {
        flags.add(PrepFlag(componentId: cid, name: c.name, nameAr: c.nameAr, dishName: n.dishName, day: n.day));
      }
    }
    if (rawLeft.isNotEmpty) {
      // Made once on Friday: fridge when every dinner is within 2 days, else ONE frozen batch.
      final frozen = rawLeft.any((e) => e.$2 > rawLimit);
      final acc = accs.putIfAbsent(frozen ? 'friday~frozen' : 'friday', () => _Acc('friday', frozen));
      for (final e in rawLeft) {
        acc.add(e.$1, e.$2, e.$3);
      }
    }
    final ordered = accs.values.toList()..sort((a, b) => sessionIdx[a.session]!.compareTo(sessionIdx[b.session]!));
    PlannedBatch make(_Acc a, {_Acc? first, bool atThaw = false}) {
      final need = a.qty;
      final qty = need * buffer;
      final y = c.yieldQty;
      final scale = (y != null && y > 0) ? qty / y : 1.0;
      final p = c.prep;
      final shelf = a.frozen ? c.freezerShelfDays : c.fridgeDays;
      final useBy = _dayAt(weekStart, sessionIdx[a.session]! + shelf);
      final resource = const ['hands', 'burner', 'oven', 'passive'].contains(p.resource) ? p.resource : 'hands';
      // House rule: acid never goes into a freezable marinade (it would freeze with the meat). Any
      // acid line is held back and added at thaw, even when the seed forgot to move it to `finish`.
      final holdBack = c.role == 'marinade' && c.freezable;
      final scaled = scaleLines(c.lines, scale);
      final lines = holdBack ? [for (final l in scaled) if (!isAcidLine(l)) l] : scaled;
      final atThawLines = holdBack
          ? [
              for (final l in scaled)
                if (isAcidLine(l)) l,
              ...scaleLines(c.finish, scale),
            ]
          : const <IngredientLine>[];
      return PlannedBatch(
        key: '$cid@${a.session}${a.frozen ? '~frozen' : ''}${atThaw ? '~atthaw' : ''}',
        componentId: cid,
        name: c.name,
        nameAr: c.nameAr,
        role: c.role,
        session: a.session,
        frozen: a.frozen,
        needQty: need,
        qty: qty,
        unit: c.unit,
        scale: scale,
        lines: lines,
        steps: componentOnlySteps(c.role, c.steps),
        activeMin: scaledActiveMin(p.activeMin, scale),
        passiveMin: p.soakBefore ? 0 : p.passiveMin,
        soakMin: p.soakBefore ? p.passiveMin : 0,
        resource: resource,
        who: (resource == 'burner' || resource == 'oven') ? 'him' : p.who,
        container: p.container,
        containerAr: p.containerAr,
        useBy: useBy,
        firstNeedDay: a.first,
        lastNeedDay: a.last,
        forDishes: a.dishes,
        why: first == null
            ? null
            : 'Fresh batch: ${_sessionLabel(first.session)} jar lasts ${c.fridgeDays} days, not until ${_dayName(a.first)}.',
        whyAr: first == null
            ? null
            : 'دفعة طازجة: دفعة ${_sessionLabelAr(first.session)} بتعيش ${c.fridgeDays} أيام، مش لحد ${_dayNameAr(a.first)}.',
        // A marinade that cannot be made in advance (the fridge life or the dish's marinate window ends
        // before the dinner) is mixed on the cook day: no task in any session, shopping still counts.
        // A batch the window fitter moved to another session stays a real task.
        atThaw: atThaw,
        atThawLines: atThawLines,
        storedShelfDays: shelf,
      );
    }

    for (var ai = 0; ai < ordered.length; ai++) {
      final a = ordered[ai];
      final first = ai == 0 || ordered.first.session == a.session ? null : ordered.first;
      batches.add(make(a, first: first));
    }
    if (atThawNeeds.isNotEmpty) {
      final f = atThawNeeds.first;
      final session = f.$1.windowPassed && f.$2 <= c.fridgeDays
          ? 'friday'
          : (sessionIdx['midweek']! <= f.$2 ? 'midweek' : 'friday');
      final acc = _Acc(session, false);
      for (final e in atThawNeeds) {
        acc.add(e.$1, e.$2, e.$3);
      }
      batches.add(make(acc, atThaw: true));
    }
  }
  batches.sort((a, b) {
    final s = sessionIdx[a.session]!.compareTo(sessionIdx[b.session]!);
    return s != 0 ? s : a.key.compareTo(b.key);
  });
  return PrepList(batches, flags);
}

/// Kitchen order rank (smaller = earlier): long jobs first, then sauces, proteins, pickles, veg,
/// labels. Dish-specific tasks keep the default rank 2 (protein work).
int kitchenRank(PlannedBatch b) {
  final n = b.name.toLowerCase();
  final long = b.resource == 'oven' ||
      b.totalMin >= 45 ||
      b.role == 'base' ||
      RegExp(r'broth|stock|soup|lentil|chickpea|bean|legume|\bful\b|عدس|حمص|فول|شوربة').hasMatch(n);
  if (long) return 0;
  switch (b.role) {
    case 'sauce':
    case 'dressing':
    case 'oil':
    case 'marinade':
      return 1;
    case 'protein':
    case 'rub':
      return 2;
    case 'pickle':
      return 3;
    default:
      return 4;
  }
}

/// [prepQtyText] / [prepQtyTextAr]: the one wording of a batch quantity, used by the task title and the batch sheet.
String prepQtyText(double q, String unit) => _qtyText(q, unit);
String prepQtyTextAr(double q, String unit) => _qtyTextAr(q, unit);

/// A quantity for a prep task: whole pieces ("16 pc", never 16.1), grams and ml to the whole number
/// (the nearest 5 from 100 up, one decimal only under 10).
String _qtyText(double q, String unit) {
  final u = unit.trim().toLowerCase();
  final String v;
  if (u == 'pc' || u == 'piece' || u == 'pcs') {
    v = math.max(1, q.round()).toString();
  } else if (q >= 100) {
    v = ((q / 5).round() * 5).toString();
  } else if (q >= 10) {
    v = q.round().toString();
  } else {
    v = q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(1);
  }
  return '$v $unit';
}

const _arUnits = {'g': 'ج', 'kg': 'كجم', 'ml': 'مل', 'l': 'لتر', 'pc': 'حبة', 'tsp': 'معلقة صغيرة', 'tbsp': 'معلقة كبيرة'};

/// [_qtyText] for Arabic text: the Arabic unit word, number and unit kept in order by left-to-right marks.
String _qtyTextAr(double q, String unit) {
  final v = _qtyText(q, '').trim();
  final u = unit.trim();
  return '\u200E$v ${_arUnits[u.toLowerCase()] ?? u}\u200E'.trim();
}

/// A component cooked once and split into a fridge part and a freezer part is ONE task with two outputs.
/// This is the one place that adds the two parts up: the task title ("Make X - 569 g") and the batch sheet
/// ("Makes 569 g") both use it, so the numbers cannot disagree (R2-U9). [sameSession] holds every batch of
/// the session. Returns the batch to show (the fridge part, with the total quantity, needs, scale and
/// ingredient lines) and the freezer part it absorbed, or null when there is none. For a lone freezer part
/// that has a fridge sibling, [batch] is null: the fridge part carries the task.
({PlannedBatch? batch, PlannedBatch? freezerPart}) mergeSplitFreeze(PlannedBatch b0, Iterable<PlannedBatch> sameSession) {
  bool sibling(PlannedBatch o) => o.componentId == b0.componentId && o.isTopUp == b0.isTopUp && o.session == b0.session;
  if (b0.frozen) {
    return sameSession.any((o) => !o.frozen && sibling(o)) ? (batch: null, freezerPart: null) : (batch: b0, freezerPart: null);
  }
  final fz = sameSession.where((o) => o.frozen && sibling(o)).firstOrNull;
  if (fz == null) return (batch: b0, freezerPart: null);
  final total = b0.qty + fz.qty;
  final f = b0.qty > 0 ? total / b0.qty : 1.0;
  return (
    batch: b0.copyWith(
      qty: total,
      needQty: b0.needQty + fz.needQty,
      scale: b0.scale * f,
      lines: scaleLines(b0.lines, f),
      atThawLines: scaleLines(b0.atThawLines, f),
      activeMin: math.max(b0.activeMin, fz.activeMin),
      passiveMin: math.max(b0.passiveMin, fz.passiveMin),
    ),
    freezerPart: fz,
  );
}

/// R7-U3: the minutes the rows of a session show for component [componentId] (a fridge part and its freezer part are one row).
int sessionRowMinutes(List<PlannedBatch> inSession, String componentId) {
  var n = 0;
  for (final b0 in inSession) {
    if (b0.componentId != componentId) continue;
    n += mergeSplitFreeze(b0, inSession).batch?.rowMinutes ?? 0;
  }
  return n;
}

/// The session's component tasks for the scheduler (plus one labelling task at the end).
List<SessionTask> miseSessionTasks(PrepList list, String session) {
  final out = <SessionTask>[];
  final terminals = <String>[];
  final inSession = list.forSession(session);
  for (final b0 in inSession) {
    final merged = mergeSplitFreeze(b0, inSession);
    final b = merged.batch;
    if (b == null) continue;
    final rank = kitchenRank(b);
    final part = merged.freezerPart != null;
    final title = '${b.isTopUp ? 'Top up' : 'Make'} ${b.name}${b.frozen ? ' (freeze)' : (part ? ' (part to freeze)' : '')} - ${_qtyText(b.qty, b.unit)}';
    final titleAr = '${b.isTopUp ? 'كمّل' : 'حضّر'} ${b.nameAr ?? b.name}${b.frozen ? ' (للفريزر)' : (part ? ' (جزء للفريزر)' : '')} - ${_qtyTextAr(b.qty, b.unit)}';
    switch (b.resource) {
      case 'burner':
      case 'oven':
        out.add(SessionTask(
          'component',
          PrepTask(id: b.taskId, title: title, titleAr: titleAr, who: 'him', kind: b.resource, minutes: b.rowMinutes),
          rank: rank,
        ));
        terminals.add(b.taskId);
      case 'passive':
        out.add(SessionTask(
          'component',
          PrepTask(id: b.taskId, title: title, titleAr: titleAr, who: b.who == 'him' ? 'him' : 'her', kind: 'passive', minutes: b.rowMinutes),
          rank: rank,
        ));
        // A long wait (brine, pickle) continues after the session: labelling does not wait for it.
      default:
        out.add(SessionTask(
          'component',
          PrepTask(id: b.taskId, title: title, titleAr: titleAr, who: b.who, kind: 'hands', minutes: b.rowMinutes),
          rank: rank,
        ));
        if (b.passiveMin > 0) {
          final rest = '${b.taskId}~rest';
          out.add(SessionTask(
            'component',
            PrepTask(
              id: rest,
              title: 'Rest / set: ${b.name}',
              titleAr: 'استنى: ${b.nameAr ?? b.name}',
              who: 'her',
              kind: 'passive',
              minutes: b.passiveMin,
              dependsOn: [b.taskId],
            ),
            rank: rank,
          ));
          // The rest runs on after the session; the jars are labelled once the hands work is done.
          terminals.add(b.taskId);
        } else {
          terminals.add(b.taskId);
        }
    }
  }
  if (out.isNotEmpty) {
    out.add(SessionTask(
      'component',
      PrepTask(
        id: 'cmp-labels',
        title: 'Label and store the jars',
        titleAr: 'اكتب الملصقات وخزّن الأوعية',
        who: 'her',
        kind: 'hands',
        minutes: math.min(15, 4 + terminals.length * 2),
        dependsOn: terminals,
      ),
      rank: 5,
    ));
  }
  return out;
}

/// Tasks whose key starts with `component:cmp-` are component batches; returns the batch key
/// (`<componentId>@<session>[~frozen]`) or null.
String? batchKeyOfTask(String taskKey) {
  const p = 'component:cmp-';
  if (!taskKey.startsWith(p)) return null;
  final k = taskKey.substring(p.length);
  if (k == 'labels' || k.endsWith('~rest')) return null;
  return k;
}

/// True when the mid-week hands-on load exceeds the 45 min cap.
bool midweekOverCap(int handsMin) => handsMin > pc.midweekHandsCapMin;

/// What the prep screen needs to know about one session's component batches (stored in Settings).
class MiseSnapshot {
  final List<PlannedBatch> batches;
  final List<PrepFlag> flags;

  /// Batches the fitter moved into or out of this session.
  final List<FitNote> moved;

  /// The biggest component jobs of this session (named in the overrun warning).
  final List<FitNote> hints;

  /// Marinades mixed on the cook day (listed on the session they were planned against, no task).
  final List<PlannedBatch> atThaw;
  /// The mid-week hands-on cap this session was built with (45 min minus that night's dinner).
  final int? capMin;

  /// The session was built for a week that runs on commissary stock (shorter freshness windows).
  final bool freshness;

  /// Soak jobs of the night before this session ("Thursday night: soak 400 g dried fava beans").
  final List<FitNote> nightBefore;

  /// Work that fitted in no session ("too much for Tuesday"), with its minutes.
  final List<FitNote> tooMuch;
  const MiseSnapshot(this.batches, this.flags, {this.moved = const [], this.hints = const [], this.atThaw = const [], this.capMin, this.tooMuch = const [], this.nightBefore = const [], this.freshness = false});
  static const empty = MiseSnapshot([], []);

  Map<String, PlannedBatch> get byTaskKey => {for (final b in batches) b.taskKey: b};

  /// What the batch sheet shows for a task: the batch with its split-freeze part added in (same numbers as the
  /// task title), and that freezer part. Null when the key is not a batch of this session.
  ({PlannedBatch batch, PlannedBatch? freezerPart})? displayFor(String taskKey) {
    final b0 = byTaskKey[taskKey];
    if (b0 == null) return null;
    final m = mergeSplitFreeze(b0, batches.where((o) => o.session == b0.session));
    return (batch: m.batch ?? b0, freezerPart: m.freezerPart);
  }

  String encode() => jsonEncode({
        'batches': batches.map((e) => e.toJson()).toList(),
        'flags': flags.map((e) => e.toJson()).toList(),
        if (moved.isNotEmpty) 'moved': moved.map((e) => e.toJson()).toList(),
        if (hints.isNotEmpty) 'hints': hints.map((e) => e.toJson()).toList(),
        if (atThaw.isNotEmpty) 'atThaw': atThaw.map((e) => e.toJson()).toList(),
        if (capMin != null) 'capMin': capMin,
        if (freshness) 'freshness': true,
        if (tooMuch.isNotEmpty) 'tooMuch': tooMuch.map((e) => e.toJson()).toList(),
        if (nightBefore.isNotEmpty) 'nightBefore': nightBefore.map((e) => e.toJson()).toList(),
      });

  static List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) f) =>
      [for (final m in (raw as List? ?? const [])) if (m is Map) f(Map<String, dynamic>.from(m))];

  static MiseSnapshot decode(String? json) {
    if (json == null || json.isEmpty) return empty;
    try {
      final raw = jsonDecode(json);
      if (raw is! Map) return empty;
      return MiseSnapshot(
        _list(raw['batches'], PlannedBatch.fromJson),
        _list(raw['flags'], PrepFlag.fromJson),
        moved: _list(raw['moved'], FitNote.fromJson),
        hints: _list(raw['hints'], FitNote.fromJson),
        atThaw: _list(raw['atThaw'], PlannedBatch.fromJson),
        capMin: (raw['capMin'] as num?)?.round(),
        freshness: raw['freshness'] == true,
        tooMuch: _list(raw['tooMuch'], FitNote.fromJson),
        nightBefore: _list(raw['nightBefore'], FitNote.fromJson),
      );
    } catch (_) {
      return empty;
    }
  }
}

// ------------------------------------------------------------------ plan -> needs

/// Plan-entry note that marks a "cook once, eat twice" lunch entry.
const reheatNote = 'reheat';

/// Share of a dinner's quantities one extra reheat lunch adds (4/3 in total, 1 + 1/3).
const reheatShare = 1 / 3;

bool isReheatEntry(PlanEntry e) => e.note == reheatNote;

/// Component needs of the week's plan. Only dishes tagged `assembly` bring needs. Cooked,
/// skipped and eaten-out entries bring none. A reheat entry adds 1/3 on the previous day (the day
/// the dish is cooked).
List<MiseNeed> needsFromPlan({
  required DateTime weekStart,
  required List<PlanEntry> entries,
  required Map<String, Dish> dishes,
  required Map<String, MiseComponent> components,
  Set<String> stockedDishIds = const {},
}) {
  final out = <MiseNeed>[];
  final from = DateTime(weekStart.year, weekStart.month, weekStart.day);
  final to = addDays(from, 7);
  for (final e in entries) {
    if (e.deleted || e.dishId == null) continue;
    if (const {'skipped', 'eaten_out', 'cooked'}.contains(e.status)) continue;
    final d = dishes[e.dishId];
    if (d == null || !isAssembly(d)) continue;
    final reheat = isReheatEntry(e);
    final cookDay = reheat ? addDays(e.day, -1) : e.day;
    final cd = DateTime(cookDay.year, cookDay.month, cookDay.day);
    if (cd.isBefore(from) || !cd.isBefore(to)) continue;
    // A dinner that is already a commissary bag has its marinade or rub in the bag (and a cooked braise its broth):
    // nothing of those is made again for it.
    final stocked = stockedDishIds.contains(d.id);
    final cookedBraise = stocked && decodeStrings(d.tagsJson).any((t) => t.trim().toLowerCase() == 'braise');
    for (final ref in decodeList(d.componentsJson, DishComponentRef.fromJson)) {
      final c = components[ref.componentId];
      if (c == null) continue;
      if (stocked && (ref.role == 'marinade' || ref.role == 'rub' || c.role == 'marinade' || c.role == 'rub')) continue;
      if (cookedBraise && ref.role == 'base') continue;
      final base = ref.qty ?? c.yieldQty ?? 0;
      final q = reheat ? base * reheatShare : base;
      if (q <= 0) continue;
      final passed = c.role == 'marinade' && decodeList(d.prepTasksJson, PrepTask.fromJson).any((t) => pastWindow(t, cd, from));
      out.add(MiseNeed(componentId: c.id, day: cd, qty: q, unit: ref.unit ?? c.yieldUnit, dishId: d.id, dishName: d.name, windowPassed: passed));
    }
  }
  return out;
}

bool isAssembly(Dish d) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).contains('assembly');
bool isReheatOk(Dish d) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).contains('reheat_ok');

// ------------------------------------------------------------------ night-before soak (R3-U6)

/// Minutes of the "soak the beans" job the night before a session.
const soakTaskMin = 5;

const _weekdayEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _weekdayAr = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];

/// The night-before soak jobs of [session] ("Thursday night: soak 400 g dried fava beans (8 h)"): one per component
/// whose batch soaks before the session ([PlannedBatch.soakMin] > 0), quantity from its soaked ingredient line
/// (scaled to the batch, split-freeze parts and top-ups added). The note's [FitNote.minutes] is the hands time
/// ([soakTaskMin]); [FitNote.from] is the session.
List<FitNote> nightBeforeSoaks(PrepList list, String session, DateTime sessionDay, {Map<String, String> namesAr = const {}}) {
  final night = DateTime(sessionDay.year, sessionDay.month, sessionDay.day - 1);
  final out = <FitNote>[];
  final byComp = <String, List<PlannedBatch>>{};
  for (final b in list.batches) {
    if (b.session == session && !b.atThaw && b.soakMin > 0) (byComp[b.componentId] ??= []).add(b);
  }
  for (final e in byComp.entries) {
    final bs = e.value;
    final soak = <String, (IngredientLine, double)>{};
    for (final b in bs) {
      for (final l in b.lines) {
        if (l.qty == null || l.unit != 'g' || !RegExp('soak', caseSensitive: false).hasMatch(l.note ?? '')) continue;
        final k = l.ingredientId ?? l.name;
        soak[k] = (l, (soak[k]?.$2 ?? 0) + l.qty!);
      }
    }
    if (soak.isEmpty) continue;
    final hours = (bs.first.soakMin / 60).round();
    final parts = <String>[], partsAr = <String>[];
    for (final s in soak.values) {
      final l = s.$1;
      final q = s.$2.round();
      final dry = RegExp(r'\bdry\b|dried', caseSensitive: false).hasMatch(l.name);
      var n = l.name.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim().toLowerCase();
      if (dry && !n.contains('dried')) n = 'dried $n';
      parts.add('$q g $n');
      final ar = l.nameIn(true, namesAr);
      partsAr.add('$q جم $ar');
    }
    final day = _weekdayEn[night.weekday - 1];
    final dayAr = _weekdayAr[night.weekday - 1];
    out.add(FitNote(
      name: '$day night: soak ${parts.join(' and ')} (about $hours h)',
      nameAr: 'ليلة $dayAr: انقع ${partsAr.join(' و')} (حوالي $hours ساعات)',
      from: session,
      minutes: soakTaskMin,
    ));
  }
  return out;
}
