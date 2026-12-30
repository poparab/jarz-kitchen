// SHARED CONTRACT — JSON shapes stored in the *Json columns of tables.dart and
// in assets/seed/*.json. Module workers must NOT edit this file; ask in your
// report for additions.
import 'dart:convert';

List<T> decodeList<T>(String? json, T Function(Map<String, dynamic>) f) {
  if (json == null || json.isEmpty) return <T>[];
  final raw = jsonDecode(json);
  if (raw is! List) return <T>[];
  return raw.whereType<Map>().map((m) => f(Map<String, dynamic>.from(m))).toList();
}

List<String> decodeStrings(String? json) {
  if (json == null || json.isEmpty) return const [];
  final raw = jsonDecode(json);
  // Steps may be plain strings or {text, textAr} objects (schema v2 seeds).
  return raw is List ? raw.map((e) => e is Map ? (e['text'] ?? '').toString() : e.toString()).toList() : const [];
}

/// A text with an optional Arabic version (component steps, finish lines...).
class BiText implements JsonModel {
  final String text;
  final String? textAr;

  /// A finish line that states a component's step with the real amount ("dress with the 40 g of dressing")
  /// carries the component's id, so Cook does not add the component's own generic finish step as well (R3-A2).
  final String? componentId;
  const BiText(this.text, [this.textAr, this.componentId]);
  factory BiText.fromJson(Map<String, dynamic> j) => BiText(j['text'] as String? ?? '', j['textAr'] as String?, j['componentId'] as String?);
  String of(bool arabic) => arabic && (textAr ?? '').isNotEmpty ? textAr! : text;
  @override
  Map<String, dynamic> toJson() => {if (componentId != null) 'componentId': componentId, 'text': text, if (textAr != null) 'textAr': textAr};
}

/// Decodes a steps column whose items are strings or `{text, textAr}` objects.
List<BiText> decodeBiTexts(String? json) {
  if (json == null || json.isEmpty) return const [];
  final raw = jsonDecode(json);
  if (raw is! List) return const [];
  return [
    for (final e in raw)
      if (e is Map) BiText.fromJson(Map<String, dynamic>.from(e)) else BiText(e.toString()),
  ];
}

String encodeList(List<Object> items) =>
    jsonEncode(items.map((e) => e is JsonModel ? e.toJson() : e).toList());

abstract class JsonModel {
  Map<String, dynamic> toJson();
}

double? _d(Object? v) => v == null ? null : (v as num).toDouble();
int? _i(Object? v) => v == null ? null : (v as num).round();

/// One ingredient line. Quantities are for the full table (3 portions).
class IngredientLine implements JsonModel {
  final String? ingredientId;
  final String name;
  final double? qty;
  final String? unit; // g | ml | pc | tbsp | tsp | to_taste
  final String? note;
  /// Arabic version of [note] (R5-U9); null = none.
  final String? noteAr;
  /// Optional group heading inside a dish, e.g. "Marinade", "Salad".
  final String? group;
  /// True for calorie-dense finishers (oil, nuts, cheese, tahini, butter, toum)
  /// that scale ~1.3x instead of 2x for his smart double.
  final bool finisher;
  /// Arabic name written on the line itself (the seed gives it to some lines); the ingredient's own
  /// Arabic name is looked up by [ingredientId] (see [nameIn]).
  final String? nameAr;
  const IngredientLine({this.ingredientId, required this.name, this.nameAr, this.qty, this.unit, this.note, this.noteAr, this.group, this.finisher = false});

  /// The name in the app language. In Arabic: the line's own Arabic name, else the ingredient's
  /// ([namesAr] by id), else the English name; never empty when [name] is not.
  String nameIn(bool arabic, [Map<String, String> namesAr = const {}]) {
    if (!arabic) return name;
    if ((nameAr ?? '').trim().isNotEmpty) return nameAr!;
    final byId = ingredientId == null ? null : namesAr[ingredientId];
    return (byId ?? '').trim().isNotEmpty ? byId! : name;
  }
  factory IngredientLine.fromJson(Map<String, dynamic> j) => IngredientLine(
        ingredientId: j['ingredientId'] as String?,
        name: j['name'] as String? ?? '',
        nameAr: j['nameAr'] as String?,
        qty: _d(j['qty']),
        unit: j['unit'] as String?,
        note: j['note'] as String?,
        noteAr: j['noteAr'] as String?,
        group: j['group'] as String?,
        finisher: j['finisher'] as bool? ?? false,
      );
  @override
  Map<String, dynamic> toJson() => {
        if (ingredientId != null) 'ingredientId': ingredientId,
        'name': name,
        if (nameAr != null) 'nameAr': nameAr,
        if (qty != null) 'qty': qty,
        if (unit != null) 'unit': unit,
        if (note != null) 'note': note,
        if (noteAr != null) 'noteAr': noteAr,
        if (group != null) 'group': group,
        if (finisher) 'finisher': true,
      };
}

class DishComponentRef implements JsonModel {
  final String role;
  final String componentId;
  /// Amount of the component used for this dinner, full table (3 portions). Optional.
  final double? qty;
  /// g | ml | pc (same unit as the component's yield).
  final String? unit;
  final String? note;
  final String? noteAr;

  /// Top-up on his plate only (e.g. boiled eggs); never on hers.
  final bool himOnly;

  /// Optional extra: still bought and prepped, excluded from nutrition.
  final bool optional;
  const DishComponentRef({required this.role, required this.componentId, this.qty, this.unit, this.note, this.noteAr, this.himOnly = false, this.optional = false});
  factory DishComponentRef.fromJson(Map<String, dynamic> j) => DishComponentRef(
        role: j['role'] as String? ?? 'side',
        componentId: j['componentId'] as String? ?? '',
        qty: _d(j['qty']),
        unit: j['unit'] as String?,
        note: j['note'] as String?,
        noteAr: j['noteAr'] as String?,
        himOnly: j['himOnly'] as bool? ?? false,
        optional: j['optional'] as bool? ?? false,
      );
  @override
  Map<String, dynamic> toJson() => {
        'role': role,
        if (himOnly) 'himOnly': true,
        if (optional) 'optional': true,
        'componentId': componentId,
        if (qty != null) 'qty': qty,
        if (unit != null) 'unit': unit,
        if (note != null) 'note': note,
        if (noteAr != null) 'noteAr': noteAr,
      };
}

/// One line of the Pull list on a service card.
class PullItem implements JsonModel {
  final String? componentId;
  final String text;
  final String? textAr;
  const PullItem({this.componentId, required this.text, this.textAr});
  factory PullItem.fromJson(Map<String, dynamic> j) =>
      PullItem(componentId: j['componentId'] as String?, text: j['text'] as String? ?? '', textAr: j['textAr'] as String?);
  @override
  Map<String, dynamic> toJson() => {
        if (componentId != null) 'componentId': componentId,
        'text': text,
        if (textAr != null) 'textAr': textAr,
      };
}

/// One step of the Fire timeline: [atMin] minutes after the start of service.
class FireStep implements JsonModel {
  final int atMin;
  final String text;
  final String? textAr;
  final int? minutes;
  final String? timerLabel;
  /// Optional Arabic version of [timerLabel].
  final String? timerLabelAr;
  final int? tempC;

  /// The component this step makes (e.g. air-fry the eggplant for the baba ghanoug). When a batch of
  /// that component is in stock, the step is replaced by "from the fridge" on the cook screens.
  final String? makesComponentId;
  const FireStep({this.atMin = 0, required this.text, this.textAr, this.minutes, this.timerLabel, this.timerLabelAr, this.tempC, this.makesComponentId});
  factory FireStep.fromJson(Map<String, dynamic> j) => FireStep(
        atMin: _i(j['atMin']) ?? 0,
        text: j['text'] as String? ?? '',
        textAr: j['textAr'] as String?,
        minutes: _i(j['minutes']),
        timerLabel: j['timerLabel'] as String?,
        timerLabelAr: j['timerLabelAr'] as String?,
        tempC: _i(j['tempC']),
        makesComponentId: j['makes'] as String?,
      );
  @override
  Map<String, dynamic> toJson() => {
        'atMin': atMin,
        'text': text,
        if (textAr != null) 'textAr': textAr,
        if (minutes != null) 'minutes': minutes,
        if (timerLabel != null) 'timerLabel': timerLabel,
        if (timerLabelAr != null) 'timerLabelAr': timerLabelAr,
        if (tempC != null) 'tempC': tempC,
        if (makesComponentId != null) 'makes': makesComponentId,
      };
}

/// His plate when it is not simply two portions (breakfasts: one portion + boiled eggs and a
/// second salad share). [extraKcal]/[extraProteinG] are on top of [portions] x the dish's
/// per-portion numbers.
class HimPlate implements JsonModel {
  final double portions;
  final double extraKcal;
  final double extraProteinG;
  final String? extra;
  final String? extraAr;
  const HimPlate({this.portions = 2, this.extraKcal = 0, this.extraProteinG = 0, this.extra, this.extraAr});
  factory HimPlate.fromJson(Map<String, dynamic> j) => HimPlate(
        portions: (j['portions'] as num?)?.toDouble() ?? 2,
        extraKcal: (j['extraKcal'] as num?)?.toDouble() ?? 0,
        extraProteinG: (j['extraProteinG'] as num?)?.toDouble() ?? 0,
        extra: j['extra'] as String?,
        extraAr: j['extraAr'] as String?,
      );
  @override
  Map<String, dynamic> toJson() => {
        'portions': portions,
        'extraKcal': extraKcal,
        'extraProteinG': extraProteinG,
        if (extra != null) 'extra': extra,
        if (extraAr != null) 'extraAr': extraAr,
      };
}

/// Service card of an assembly dish (column `serviceJson`): pull -> fire -> finish.
class ServiceCard implements JsonModel {
  final int? activeMin;
  final List<PullItem> pull;
  final List<FireStep> fire;
  final List<BiText> finish;
  final String? herNote;
  final String? herNoteAr;

  /// Arabic summary, split note and carb-side note of the dish (R5-U9): seed keys folded into the service JSON.
  final String? summaryAr;
  final String? splitNoteAr;
  final String? carbSideAr;

  /// Breakfast extras: grab | set_and_forget | fresh.
  final String? mode;

  /// none | microwave | oven | air_fryer | toaster | electric_grill | stove.
  final String? appliance;

  /// Hands-off minutes while the appliance works.
  final int? waitMin;

  /// Steps for the evening before ("Move 2 burritos from freezer to fridge").
  final List<BiText> nightBefore;

  /// His plate, when it differs from two portions (breakfasts). Null = two portions.
  final HimPlate? himPlate;
  const ServiceCard({
    this.activeMin,
    this.pull = const [],
    this.fire = const [],
    this.finish = const [],
    this.herNote,
    this.herNoteAr,
    this.summaryAr,
    this.splitNoteAr,
    this.carbSideAr,
    this.mode,
    this.appliance,
    this.waitMin,
    this.nightBefore = const [],
    this.himPlate,
  });
  bool get isEmpty =>
      pull.isEmpty && fire.isEmpty && finish.isEmpty && (herNote ?? '').isEmpty && nightBefore.isEmpty && (mode ?? '').isEmpty;
  factory ServiceCard.fromJson(Map<String, dynamic> j) => ServiceCard(
        activeMin: _i(j['activeMin']),
        pull: _list(j['pull'], PullItem.fromJson),
        fire: _list(j['fire'], FireStep.fromJson)..sort((a, b) => a.atMin.compareTo(b.atMin)),
        finish: _list(j['finish'], BiText.fromJson),
        herNote: j['herNote'] as String?,
        herNoteAr: j['herNoteAr'] as String?,
        summaryAr: j['summaryAr'] as String?,
        splitNoteAr: j['splitNoteAr'] as String?,
        carbSideAr: j['carbSideAr'] as String?,
        mode: j['mode'] as String?,
        appliance: j['appliance'] as String?,
        waitMin: _i(j['waitMin']),
        nightBefore: _list(j['nightBefore'], BiText.fromJson),
        himPlate: j['himPlate'] is Map ? HimPlate.fromJson(Map<String, dynamic>.from(j['himPlate'] as Map)) : null,
      );
  static ServiceCard parse(String? json) {
    if (json == null || json.isEmpty) return const ServiceCard();
    try {
      final raw = jsonDecode(json);
      return raw is Map ? ServiceCard.fromJson(Map<String, dynamic>.from(raw)) : const ServiceCard();
    } catch (_) {
      return const ServiceCard();
    }
  }
  @override
  Map<String, dynamic> toJson() => {
        if (activeMin != null) 'activeMin': activeMin,
        'pull': pull.map((e) => e.toJson()).toList(),
        'fire': fire.map((e) => e.toJson()).toList(),
        'finish': finish.map((e) => e.toJson()).toList(),
        if (herNote != null) 'herNote': herNote,
        if (herNoteAr != null) 'herNoteAr': herNoteAr,
        if (summaryAr != null) 'summaryAr': summaryAr,
        if (splitNoteAr != null) 'splitNoteAr': splitNoteAr,
        if (carbSideAr != null) 'carbSideAr': carbSideAr,
        if (mode != null) 'mode': mode,
        if (appliance != null) 'appliance': appliance,
        if (waitMin != null) 'waitMin': waitMin,
        if (nightBefore.isNotEmpty) 'nightBefore': nightBefore.map((e) => e.toJson()).toList(),
        if (himPlate != null) 'himPlate': himPlate!.toJson(),
      };
}

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) f) =>
    raw is List ? [for (final m in raw) if (m is Map) f(Map<String, dynamic>.from(m))] : <T>[];

/// Component prep info (column `prepJson`): minutes are for ONE recipe yield.
class ComponentPrep implements JsonModel {
  final int activeMin;
  final int passiveMin;
  /// hands | burner | oven | passive
  final String resource;
  /// him | her | either
  final String who;
  final List<BiText> finishSteps;
  final String? container;
  final String? containerAr;
  /// Which prep session this component belongs to: friday | saturday | midweek, or null (the
  /// engine decides). Seed writes it, the prep engine reads it.
  final String? session;

  /// True when [passiveMin] is a soak done BEFORE the session (dried beans overnight): the batch has no rest
  /// row after the hands work, and the soak is a "night before" task of the session instead (R3-U6).
  final bool soakBefore;
  const ComponentPrep({
    this.soakBefore = false,
    this.activeMin = 10,
    this.passiveMin = 0,
    this.resource = 'hands',
    this.who = 'either',
    this.finishSteps = const [],
    this.container,
    this.containerAr,
    this.session,
  });
  factory ComponentPrep.fromJson(Map<String, dynamic> j) => ComponentPrep(
        activeMin: _i(j['activeMin']) ?? 10,
        passiveMin: _i(j['passiveMin']) ?? 0,
        resource: j['resource'] as String? ?? 'hands',
        who: j['who'] as String? ?? 'either',
        finishSteps: _list(j['finishSteps'], BiText.fromJson),
        container: j['container'] as String?,
        containerAr: j['containerAr'] as String?,
        session: j['session'] as String?,
        soakBefore: j['soakBefore'] == true,
      );
  static ComponentPrep parse(String? json) {
    if (json == null || json.isEmpty) return const ComponentPrep();
    try {
      final raw = jsonDecode(json);
      return raw is Map ? ComponentPrep.fromJson(Map<String, dynamic>.from(raw)) : const ComponentPrep();
    } catch (_) {
      return const ComponentPrep();
    }
  }
  @override
  Map<String, dynamic> toJson() => {
        'activeMin': activeMin,
        'passiveMin': passiveMin,
        'resource': resource,
        'who': who,
        'finishSteps': finishSteps.map((e) => e.toJson()).toList(),
        if (container != null) 'container': container,
        if (containerAr != null) 'containerAr': containerAr,
        if (session != null) 'session': session,
        if (soakBefore) 'soakBefore': true,
      };
}

class CookStep implements JsonModel {
  final String text;
  /// Optional Arabic version of [text].
  final String? textAr;
  final int? minutes;
  final String? timerLabel;
  /// Optional Arabic version of [timerLabel].
  final String? timerLabelAr;
  final int? tempC;

  /// Component this step makes; see [FireStep.makesComponentId].
  final String? makesComponentId;
  const CookStep({required this.text, this.textAr, this.minutes, this.timerLabel, this.timerLabelAr, this.tempC, this.makesComponentId});
  factory CookStep.fromJson(Map<String, dynamic> j) => CookStep(
        text: j['text'] as String? ?? '',
        textAr: j['textAr'] as String?,
        minutes: _i(j['minutes']),
        timerLabel: j['timerLabel'] as String?,
        timerLabelAr: j['timerLabelAr'] as String?,
        tempC: _i(j['tempC']),
        makesComponentId: j['makes'] as String?,
      );
  @override
  Map<String, dynamic> toJson() => {
        'text': text,
        if (textAr != null) 'textAr': textAr,
        if (minutes != null) 'minutes': minutes,
        if (timerLabel != null) 'timerLabel': timerLabel,
        if (timerLabelAr != null) 'timerLabelAr': timerLabelAr,
        if (tempC != null) 'tempC': tempC,
        if (makesComponentId != null) 'makes': makesComponentId,
      };
}

/// A unit of prep work for the Friday/Saturday scheduler.
class PrepTask implements JsonModel {
  final String id; // unique within the dish
  final String title;
  /// Optional Arabic version of [title].
  final String? titleAr;
  final String who; // him | her | either
  final String when; // friday | saturday | day_before | cook_day | at_thaw
  final String kind; // hands | oven | burner | passive
  final int minutes;
  final List<String> dependsOn; // ids within the same dish
  /// Max minutes allowed between the end of a dependency and this task's start.
  final int? maxWaitMin;

  /// The full cooking method of a cook-ahead task (braise, sauce, soup base): heat, order, liquid,
  /// times. Empty for simple tasks whose title says it all.
  final List<CookStep> steps;
  const PrepTask({
    required this.id,
    required this.title,
    this.titleAr,
    this.who = 'either',
    this.when = 'friday',
    this.kind = 'hands',
    this.minutes = 10,
    this.dependsOn = const [],
    this.maxWaitMin,
    this.steps = const [],
  });
  factory PrepTask.fromJson(Map<String, dynamic> j) => PrepTask(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        titleAr: j['titleAr'] as String?,
        who: j['who'] as String? ?? 'either',
        when: j['when'] as String? ?? 'friday',
        kind: j['kind'] as String? ?? 'hands',
        minutes: _i(j['minutes']) ?? 10,
        dependsOn: (j['dependsOn'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        maxWaitMin: _i(j['maxWaitMin']),
        steps: (j['steps'] as List?)?.whereType<Map>().map((e) => CookStep.fromJson(Map<String, dynamic>.from(e))).toList() ?? const [],
      );
  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (titleAr != null) 'titleAr': titleAr,
        'who': who,
        'when': when,
        'kind': kind,
        'minutes': minutes,
        if (dependsOn.isNotEmpty) 'dependsOn': dependsOn,
        if (maxWaitMin != null) 'maxWaitMin': maxWaitMin,
        if (steps.isNotEmpty) 'steps': [for (final s in steps) s.toJson()],
      };
}

class FreezerInfo implements JsonModel {
  final bool freezable;
  final bool acidAtThaw;
  final String? labelNote;

  /// Arabic version of [labelNote] (R4-U5).
  final String? labelNoteAr;
  final int? keepsDaysFridge;
  const FreezerInfo({this.freezable = false, this.acidAtThaw = false, this.labelNote, this.labelNoteAr, this.keepsDaysFridge});
  factory FreezerInfo.fromJson(Map<String, dynamic> j) => FreezerInfo(
        freezable: j['freezable'] as bool? ?? false,
        acidAtThaw: j['acidAtThaw'] as bool? ?? false,
        labelNote: j['labelNote'] as String?,
        labelNoteAr: j['labelNoteAr'] as String?,
        keepsDaysFridge: _i(j['keepsDaysFridge']),
      );
  static FreezerInfo parse(String? json) =>
      (json == null || json.isEmpty) ? const FreezerInfo() : FreezerInfo.fromJson(Map<String, dynamic>.from(jsonDecode(json) as Map));
  @override
  Map<String, dynamic> toJson() => {
        'freezable': freezable,
        'acidAtThaw': acidAtThaw,
        if (labelNote != null) 'labelNote': labelNote,
        if (labelNoteAr != null) 'labelNoteAr': labelNoteAr,
        if (keepsDaysFridge != null) 'keepsDaysFridge': keepsDaysFridge,
      };
}

class SafetyInfo implements JsonModel {
  final int? herTargetTempC;
  final String? note;
  final String? noteAr;

  /// Whole beef / lamb cut: his plate comes off earlier than hers (null = decide from the dish).
  final bool? wholeCut;

  /// His pull temperature (a single value or the min-max range), whole cuts only.
  final int? hisMinC;
  final int? hisMaxC;
  const SafetyInfo({this.herTargetTempC, this.note, this.noteAr, this.wholeCut, this.hisMinC, this.hisMaxC});
  factory SafetyInfo.fromJson(Map<String, dynamic> j) => SafetyInfo(
        herTargetTempC: _i(j['herTargetTempC']),
        note: j['note'] as String?,
        noteAr: j['noteAr'] as String?,
        wholeCut: j['wholeCut'] as bool?,
        hisMinC: _i(j['hisMinC']),
        hisMaxC: _i(j['hisMaxC']),
      );
  static SafetyInfo parse(String? json) =>
      (json == null || json.isEmpty) ? const SafetyInfo() : SafetyInfo.fromJson(Map<String, dynamic>.from(jsonDecode(json) as Map));
  @override
  Map<String, dynamic> toJson() => {
        if (herTargetTempC != null) 'herTargetTempC': herTargetTempC,
        if (note != null) 'note': note,
        if (noteAr != null) 'noteAr': noteAr,
        if (wholeCut != null) 'wholeCut': wholeCut,
        if (hisMinC != null) 'hisMinC': hisMinC,
        if (hisMaxC != null) 'hisMaxC': hisMaxC,
      };
}

/// Output of the prep scheduler: one placed task on the timeline.
class ScheduledTask implements JsonModel {
  final String key; // "<dishId>:<taskId>"
  final String dishId;
  final String title;
  final String? titleAr;
  final String who; // him | her
  final String kind; // hands | oven | burner | passive
  final String? resource; // oven | burner1 | burner2 | ... | null
  final int startMin; // minutes from session start
  final int endMin;

  /// A passive wait that keeps going after the session ends (pickle, brine, marinate, set): it
  /// does not count toward the session length or finish time.
  final bool after;
  const ScheduledTask({
    required this.key,
    required this.dishId,
    required this.title,
    this.titleAr,
    required this.who,
    required this.kind,
    this.resource,
    required this.startMin,
    required this.endMin,
    this.after = false,
  });
  factory ScheduledTask.fromJson(Map<String, dynamic> j) => ScheduledTask(
        key: j['key'] as String? ?? '',
        dishId: j['dishId'] as String? ?? '',
        title: j['title'] as String? ?? '',
        titleAr: j['titleAr'] as String?,
        who: j['who'] as String? ?? 'him',
        kind: j['kind'] as String? ?? 'hands',
        resource: j['resource'] as String?,
        startMin: _i(j['startMin']) ?? 0,
        endMin: _i(j['endMin']) ?? 0,
        after: j['after'] == true,
      );
  @override
  Map<String, dynamic> toJson() => {
        'key': key,
        'dishId': dishId,
        'title': title,
        if (titleAr != null) 'titleAr': titleAr,
        'who': who,
        'kind': kind,
        if (resource != null) 'resource': resource,
        'startMin': startMin,
        'endMin': endMin,
        if (after) 'after': true,
      };
}

class ProgramItem implements JsonModel {
  final String exerciseId;
  final int sets;
  final int? repsMin;
  final int? repsMax;
  final int? seconds;
  final double? meters;
  final int restSec;
  final String? note;
  const ProgramItem({required this.exerciseId, this.sets = 3, this.repsMin, this.repsMax, this.seconds, this.meters, this.restSec = 90, this.note});
  factory ProgramItem.fromJson(Map<String, dynamic> j) => ProgramItem(
        exerciseId: j['exerciseId'] as String? ?? '',
        sets: _i(j['sets']) ?? 3,
        repsMin: _i(j['repsMin']),
        repsMax: _i(j['repsMax']),
        seconds: _i(j['seconds']),
        meters: _d(j['meters']),
        restSec: _i(j['restSec']) ?? 90,
        note: j['note'] as String?,
      );
  @override
  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'sets': sets,
        if (repsMin != null) 'repsMin': repsMin,
        if (repsMax != null) 'repsMax': repsMax,
        if (seconds != null) 'seconds': seconds,
        if (meters != null) 'meters': meters,
        'restSec': restSec,
        if (note != null) 'note': note,
      };
}

class ProgramDay implements JsonModel {
  final String name;
  final List<ProgramItem> items;
  const ProgramDay({required this.name, this.items = const []});
  factory ProgramDay.fromJson(Map<String, dynamic> j) => ProgramDay(
        name: j['name'] as String? ?? '',
        items: (j['items'] as List?)?.whereType<Map>().map((m) => ProgramItem.fromJson(Map<String, dynamic>.from(m))).toList() ?? const [],
      );
  @override
  Map<String, dynamic> toJson() => {'name': name, 'items': items.map((e) => e.toJson()).toList()};
}

