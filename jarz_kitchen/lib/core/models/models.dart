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
  return raw is List ? raw.map((e) => e.toString()).toList() : const [];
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
  /// Optional group heading inside a dish, e.g. "Marinade", "Salad".
  final String? group;
  /// True for calorie-dense finishers (oil, nuts, cheese, tahini, butter, toum)
  /// that scale ~1.3x instead of 2x for his smart double.
  final bool finisher;
  const IngredientLine({this.ingredientId, required this.name, this.qty, this.unit, this.note, this.group, this.finisher = false});
  factory IngredientLine.fromJson(Map<String, dynamic> j) => IngredientLine(
        ingredientId: j['ingredientId'] as String?,
        name: j['name'] as String? ?? '',
        qty: _d(j['qty']),
        unit: j['unit'] as String?,
        note: j['note'] as String?,
        group: j['group'] as String?,
        finisher: j['finisher'] as bool? ?? false,
      );
  @override
  Map<String, dynamic> toJson() => {
        if (ingredientId != null) 'ingredientId': ingredientId,
        'name': name,
        if (qty != null) 'qty': qty,
        if (unit != null) 'unit': unit,
        if (note != null) 'note': note,
        if (group != null) 'group': group,
        if (finisher) 'finisher': true,
      };
}

class DishComponentRef implements JsonModel {
  final String role;
  final String componentId;
  const DishComponentRef({required this.role, required this.componentId});
  factory DishComponentRef.fromJson(Map<String, dynamic> j) =>
      DishComponentRef(role: j['role'] as String? ?? 'side', componentId: j['componentId'] as String? ?? '');
  @override
  Map<String, dynamic> toJson() => {'role': role, 'componentId': componentId};
}

class CookStep implements JsonModel {
  final String text;
  /// Optional Arabic version of [text].
  final String? textAr;
  final int? minutes;
  final String? timerLabel;
  final int? tempC;
  const CookStep({required this.text, this.textAr, this.minutes, this.timerLabel, this.tempC});
  factory CookStep.fromJson(Map<String, dynamic> j) => CookStep(
        text: j['text'] as String? ?? '',
        textAr: j['textAr'] as String?,
        minutes: _i(j['minutes']),
        timerLabel: j['timerLabel'] as String?,
        tempC: _i(j['tempC']),
      );
  @override
  Map<String, dynamic> toJson() => {
        'text': text,
        if (textAr != null) 'textAr': textAr,
        if (minutes != null) 'minutes': minutes,
        if (timerLabel != null) 'timerLabel': timerLabel,
        if (tempC != null) 'tempC': tempC,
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
      };
}

class FreezerInfo implements JsonModel {
  final bool freezable;
  final bool acidAtThaw;
  final String? labelNote;
  final int? keepsDaysFridge;
  const FreezerInfo({this.freezable = false, this.acidAtThaw = false, this.labelNote, this.keepsDaysFridge});
  factory FreezerInfo.fromJson(Map<String, dynamic> j) => FreezerInfo(
        freezable: j['freezable'] as bool? ?? false,
        acidAtThaw: j['acidAtThaw'] as bool? ?? false,
        labelNote: j['labelNote'] as String?,
        keepsDaysFridge: _i(j['keepsDaysFridge']),
      );
  static FreezerInfo parse(String? json) =>
      (json == null || json.isEmpty) ? const FreezerInfo() : FreezerInfo.fromJson(Map<String, dynamic>.from(jsonDecode(json) as Map));
  @override
  Map<String, dynamic> toJson() => {
        'freezable': freezable,
        'acidAtThaw': acidAtThaw,
        if (labelNote != null) 'labelNote': labelNote,
        if (keepsDaysFridge != null) 'keepsDaysFridge': keepsDaysFridge,
      };
}

class SafetyInfo implements JsonModel {
  final int? herTargetTempC;
  final String? note;
  const SafetyInfo({this.herTargetTempC, this.note});
  factory SafetyInfo.fromJson(Map<String, dynamic> j) =>
      SafetyInfo(herTargetTempC: _i(j['herTargetTempC']), note: j['note'] as String?);
  static SafetyInfo parse(String? json) =>
      (json == null || json.isEmpty) ? const SafetyInfo() : SafetyInfo.fromJson(Map<String, dynamic>.from(jsonDecode(json) as Map));
  @override
  Map<String, dynamic> toJson() => {
        if (herTargetTempC != null) 'herTargetTempC': herTargetTempC,
        if (note != null) 'note': note,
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
