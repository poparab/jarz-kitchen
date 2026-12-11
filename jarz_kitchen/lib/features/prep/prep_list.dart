// Weekly mise en place: which component batches (sauces, pickles, rubs, bases...) to make,
// in which prep session, and what each costs in time. Pure Dart (no Flutter, no database).
// Contract: app/CONTRACT_mise.md section 4.
//
// Day indexes count from the prep-week Friday: Fri 0, Sat 1, Sun 2, Mon 3, Tue 4, Wed 5, Thu 6.
import 'dart:convert';
import 'dart:math' as math;

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import 'scheduler.dart';

/// Safety margin on every batch (contract: 1.15).
const batchBuffer = 1.15;

/// Mid-week session is capped at two hours.
const midweekCapMin = 120;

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
  int get freezerShelfDays => freezerDays ?? 90;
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
  const MiseNeed({required this.componentId, required this.day, required this.qty, this.unit, this.dishId = '', this.dishName = ''});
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
    this.resource = 'hands',
    this.who = 'either',
    this.container,
    this.containerAr,
    required this.useBy,
    required this.firstNeedDay,
    required this.lastNeedDay,
    this.forDishes = const [],
  });

  int get totalMin => activeMin + passiveMin;
  String get location => frozen ? 'freezer' : 'fridge';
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
        'resource': resource,
        'who': who,
        if (container != null) 'container': container,
        if (containerAr != null) 'containerAr': containerAr,
        'useBy': useBy.toIso8601String(),
        'firstNeedDay': firstNeedDay,
        'lastNeedDay': lastNeedDay,
        'forDishes': forDishes,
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
        resource: j['resource'] as String? ?? 'hands',
        who: j['who'] as String? ?? 'either',
        container: j['container'] as String?,
        containerAr: j['containerAr'] as String?,
        useBy: DateTime.tryParse(j['useBy'] as String? ?? '') ?? DateTime.now(),
        firstNeedDay: (j['firstNeedDay'] as num?)?.round() ?? 0,
        lastNeedDay: (j['lastNeedDay'] as num?)?.round() ?? 0,
        forDishes: (j['forDishes'] as List?)?.map((e) => e.toString()).toList() ?? const [],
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

class PrepList {
  final List<PlannedBatch> batches;
  final List<PrepFlag> flags;
  const PrepList(this.batches, this.flags);

  List<PlannedBatch> forSession(String session) => [for (final b in batches) if (b.session == session) b];
  bool get isEmpty => batches.isEmpty;

  /// Sum of active + passive minutes of the session's batches (rough load, ignores parallel work).
  int minutesFor(String session) => forSession(session).fold(0, (m, b) => m + b.activeMin);
}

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
}) {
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
      // 2. fridge session (Friday, then Saturday, then mid-week)
      String? chosen;
      for (final s in sessionKinds) {
        final si = sessionIdx[s]!;
        if (si <= d && d - si <= c.fridgeDays) {
          chosen = s;
          break;
        }
      }
      final pick = chosen;
      if (pick != null) {
        accs.putIfAbsent(pick, () => _Acc(pick, false)).add(n, d, qty);
      } else if (c.freezable && d <= c.freezerShelfDays) {
        accs.putIfAbsent('friday~frozen', () => _Acc('friday', true)).add(n, d, qty);
      } else {
        flags.add(PrepFlag(componentId: cid, name: c.name, nameAr: c.nameAr, dishName: n.dishName, day: n.day));
      }
    }
    for (final a in accs.values) {
      final need = a.qty;
      final qty = need * buffer;
      final y = c.yieldQty;
      final scale = (y != null && y > 0) ? qty / y : 1.0;
      final p = c.prep;
      final useBy = _dayAt(weekStart, sessionIdx[a.session]! + (a.frozen ? c.freezerShelfDays : c.fridgeDays));
      final resource = const ['hands', 'burner', 'oven', 'passive'].contains(p.resource) ? p.resource : 'hands';
      batches.add(PlannedBatch(
        key: '$cid@${a.session}${a.frozen ? '~frozen' : ''}',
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
        lines: scaleLines(c.lines, scale),
        steps: c.steps,
        activeMin: scaledActiveMin(p.activeMin, scale),
        passiveMin: p.passiveMin,
        resource: resource,
        who: (resource == 'burner' || resource == 'oven') ? 'him' : p.who,
        container: p.container,
        containerAr: p.containerAr,
        useBy: useBy,
        firstNeedDay: a.first,
        lastNeedDay: a.last,
        forDishes: a.dishes,
      ));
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

String _qtyText(double q, String unit) {
  final v = q >= 100 ? q.round().toString() : (q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(1));
  return '$v $unit';
}

/// The session's component tasks for the scheduler (plus one labelling task at the end).
List<SessionTask> miseSessionTasks(PrepList list, String session) {
  final out = <SessionTask>[];
  final terminals = <String>[];
  for (final b in list.forSession(session)) {
    final rank = kitchenRank(b);
    final title = 'Make ${b.name}${b.frozen ? ' (freeze)' : ''} - ${_qtyText(b.qty, b.unit)}';
    final titleAr = 'حضّر ${b.nameAr ?? b.name}${b.frozen ? ' (للفريزر)' : ''} - ${_qtyText(b.qty, b.unit)}';
    switch (b.resource) {
      case 'burner':
      case 'oven':
        out.add(SessionTask(
          'component',
          PrepTask(id: b.taskId, title: title, titleAr: titleAr, who: 'him', kind: b.resource, minutes: math.max(1, b.totalMin)),
          rank: rank,
        ));
        terminals.add(b.taskId);
      case 'passive':
        out.add(SessionTask(
          'component',
          PrepTask(id: b.taskId, title: title, titleAr: titleAr, who: b.who == 'him' ? 'him' : 'her', kind: 'passive', minutes: math.max(1, b.totalMin)),
          rank: rank,
        ));
        terminals.add(b.taskId);
      default:
        out.add(SessionTask(
          'component',
          PrepTask(id: b.taskId, title: title, titleAr: titleAr, who: b.who, kind: 'hands', minutes: b.activeMin),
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
          terminals.add(rest);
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

/// True when the mid-week load exceeds the two-hour cap.
bool midweekOverCap(int makespanMin) => makespanMin > midweekCapMin;

/// What the prep screen needs to know about one session's component batches (stored in Settings).
class MiseSnapshot {
  final List<PlannedBatch> batches;
  final List<PrepFlag> flags;
  const MiseSnapshot(this.batches, this.flags);
  static const empty = MiseSnapshot([], []);

  Map<String, PlannedBatch> get byTaskKey => {for (final b in batches) b.taskKey: b};

  String encode() => jsonEncode({'batches': batches.map((e) => e.toJson()).toList(), 'flags': flags.map((e) => e.toJson()).toList()});

  static MiseSnapshot decode(String? json) {
    if (json == null || json.isEmpty) return empty;
    try {
      final raw = jsonDecode(json);
      if (raw is! Map) return empty;
      return MiseSnapshot(
        [for (final m in (raw['batches'] as List? ?? const [])) if (m is Map) PlannedBatch.fromJson(Map<String, dynamic>.from(m))],
        [for (final m in (raw['flags'] as List? ?? const [])) if (m is Map) PrepFlag.fromJson(Map<String, dynamic>.from(m))],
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
}) {
  final out = <MiseNeed>[];
  final from = DateTime(weekStart.year, weekStart.month, weekStart.day);
  final to = from.add(const Duration(days: 7));
  for (final e in entries) {
    if (e.deleted || e.dishId == null) continue;
    if (const {'skipped', 'eaten_out', 'cooked'}.contains(e.status)) continue;
    final d = dishes[e.dishId];
    if (d == null || !isAssembly(d)) continue;
    final reheat = isReheatEntry(e);
    final cookDay = reheat ? e.day.subtract(const Duration(days: 1)) : e.day;
    final cd = DateTime(cookDay.year, cookDay.month, cookDay.day);
    if (cd.isBefore(from) || !cd.isBefore(to)) continue;
    for (final ref in decodeList(d.componentsJson, DishComponentRef.fromJson)) {
      final c = components[ref.componentId];
      if (c == null) continue;
      final base = ref.qty ?? c.yieldQty ?? 0;
      final q = reheat ? base * reheatShare : base;
      if (q <= 0) continue;
      out.add(MiseNeed(componentId: c.id, day: cd, qty: q, unit: ref.unit ?? c.yieldUnit, dishId: d.id, dishName: d.name));
    }
  }
  return out;
}

bool isAssembly(Dish d) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).contains('assembly');
bool isReheatOk(Dish d) => decodeStrings(d.tagsJson).map((e) => e.toLowerCase()).contains('reheat_ok');
