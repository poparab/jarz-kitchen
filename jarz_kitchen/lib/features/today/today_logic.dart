// Pure helpers for the Today screen (unit-tested in test/today/).
import 'dart:convert';

import '../../core/db/database.dart' show Dish, FreezerBag;
import '../../core/models/models.dart' show BiText, FreezerInfo, IngredientLine, decodeList;
import '../../core/providers.dart' show prepWeekStart;
import '../freezer/freezer_logic.dart' show bagIsActive;
import '../train/train_models.dart' show ProgramClock, TrainPhase, TrainSchedule;
import '../../core/providers.dart' show addDays;

/// From this hour the evening cards (night-before, tomorrow's marinade) show.
const eveningHour = 17;

/// Breakfast feedback is asked until this hour; after it the question is stale.
const breakfastFeedbackUntilHour = 17;

/// What the "rate last night" slot of the rate card does (E11): a dinner marked cooked is rated; a past
/// dinner nobody marked asks "Did you cook it?" first; skipped / ate out has nothing to rate.
enum LastNightKind { none, rate, askCooked }

LastNightKind lastNightKind(String status) => switch (status) {
      'cooked' => LastNightKind.rate,
      'planned' => LastNightKind.askCooked,
      _ => LastNightKind.none,
    };

/// The other person of the household ('him' <-> 'her').
String partnerOf(String person) => person == 'her' ? 'him' : 'her';

/// Night-before steps that move something out of the freezer only make sense when something is in it
/// (a frozen bag or a prepped batch of the dish's components): without stock "Move 2 burritos" is a lie.
List<BiText> nightBeforeSteps(List<BiText> steps, {required bool hasFrozenStock}) => [
      for (final s in steps)
        if (hasFrozenStock || !RegExp(r'freezer|فريزر', caseSensitive: false).hasMatch('${s.text} ${s.textAr ?? ''}')) s,
    ];

/// Which days the at-thaw card lists: today's items until today's dinner is cooked, and from
/// [eveningHour] tomorrow's too (no dead window between them).
({bool showToday, bool showTomorrow}) atThawCardDays(DateTime now) => (showToday: true, showTomorrow: now.hour >= eveningHour);

class TrainToday {
  final String label;
  final String? mode; // home | gym | swim | walk
  const TrainToday(this.label, this.mode);
}

const _dayNames = {
  'mon': 1, 'monday': 1, 'tue': 2, 'tues': 2, 'tuesday': 2, 'wed': 3, 'wednesday': 3,
  'thu': 4, 'thur': 4, 'thurs': 4, 'thursday': 4, 'fri': 5, 'friday': 5, 'sat': 6, 'saturday': 6,
  'sun': 7, 'sunday': 7,
};

String? _modeOf(String text) {
  final t = text.toLowerCase();
  if (t.contains('swim') || t.contains('pool')) return 'swim';
  if (t.contains('gym')) return 'gym';
  if (t.contains('home')) return 'home';
  if (t.contains('walk')) return 'walk';
  return null;
}

bool _isRest(String s) {
  final t = s.trim().toLowerCase();
  return t.isEmpty || t == 'rest' || t == 'off' || t == 'none' || t == '-';
}

TrainToday? _fromValue(Object? v) {
  if (v == null) return null;
  if (v is String) return _isRest(v) ? null : TrainToday(v.trim(), _modeOf(v));
  if (v is Map) {
    final label = (v['name'] ?? v['label'] ?? v['title'] ?? v['mode'] ?? v['type'] ?? '').toString();
    final mode = (v['mode'] ?? v['type'])?.toString();
    if (_isRest(label) && (mode == null || _isRest(mode))) return null;
    return TrainToday(label.isEmpty ? (mode ?? 'Workout') : label, mode != null ? (_modeOf(mode) ?? mode) : _modeOf(label));
  }
  return null;
}

/// Reads Settings `train.schedule` for [weekday] (DateTime.monday..sunday). The format is owned by
/// the Train/Settings workers, so this accepts the plausible shapes: a map keyed by weekday number or
/// name, a list of 7 entries (Monday first), or a list of objects with `weekday`/`day`.
/// Returns null for a rest day or an unreadable / missing schedule.
TrainToday? trainForWeekday(String? json, int weekday) {
  if (json == null || json.trim().isEmpty) return null;
  Object? raw;
  try {
    raw = jsonDecode(json);
  } catch (_) {
    return null;
  }
  if (raw is Map) {
    // Canonical shape written by the Train module:
    // {"swimDays":[1..7],"gymDays":[...],"homeDays":[...]} with Monday = 1.
    final m = raw;
    if (m.containsKey('swimDays') || m.containsKey('gymDays') || m.containsKey('homeDays')) {
      bool has(String key) => (m[key] as List?)?.any((d) => (d as num).toInt() == weekday) ?? false;
      if (has('swimDays')) return const TrainToday('Swim', 'swim');
      if (has('gymDays')) return const TrainToday('Gym session', 'gym');
      if (has('homeDays')) return const TrainToday('Home workout', 'home');
      return null;
    }
    final inner = raw['days'] ?? raw['schedule'];
    if (inner != null && inner is! String) return trainForWeekday(jsonEncode(inner), weekday);
    for (final e in raw.entries) {
      final k = e.key.toString().toLowerCase();
      final n = int.tryParse(k) ?? _dayNames[k];
      if (n == weekday) return _fromValue(e.value);
    }
    return null;
  }
  if (raw is List) {
    if (raw.isNotEmpty && raw.every((e) => e is Map && (e.containsKey('weekday') || e.containsKey('day')))) {
      for (final e in raw.cast<Map>()) {
        final k = (e['weekday'] ?? e['day']).toString().toLowerCase();
        final n = int.tryParse(k) ?? _dayNames[k];
        if (n == weekday) return _fromValue(e);
      }
      return null;
    }
    if (raw.length == 7) return _fromValue(raw[weekday - 1]);
  }
  return null;
}

/// 'morning' (before 12), 'afternoon' (12-17), 'evening' (18+) by local hour.
String dayPartFor(int hour) => hour < 12 ? 'morning' : (hour < 18 ? 'afternoon' : 'evening');

String greetingFor(int hour) => switch (dayPartFor(hour)) { 'morning' => 'Good morning', 'afternoon' => 'Good afternoon', _ => 'Good evening' };

/// Index of the first candidate (tonight first, then last night) that is not rated yet, or null when all are.
int? firstUnratedIndex(List<DateTime?> ratedAt) {
  for (var i = 0; i < ratedAt.length; i++) {
    if (ratedAt[i] == null) return i;
  }
  return null;
}

/// Index of the candidate rated most recently: the dish the "Rated: ..." confirmation must name
/// (the one just rated), not simply the first candidate. Null when none is rated.
int? latestRatedIndex(List<DateTime?> ratedAt) {
  int? best;
  for (var i = 0; i < ratedAt.length; i++) {
    final t = ratedAt[i];
    if (t == null) continue;
    if (best == null || t.isAfter(ratedAt[best]!)) best = i;
  }
  return best;
}

/// Whether the one-tap weigh-in card shows: Fridays, or when no weigh-in happened in the current
/// prep week (Fri..Thu); never when today is already weighed.
bool showWeighInCard({required DateTime now, required List<DateTime> weighInDays}) {
  final d = DateTime(now.year, now.month, now.day);
  if (weighInDays.any((w) => DateTime(w.year, w.month, w.day) == d)) return false;
  if (d.weekday == DateTime.friday) return true;
  final back = (d.weekday - DateTime.friday) % 7;
  final weekStart = addDays(d, -back);
  return !weighInDays.any((w) => !DateTime(w.year, w.month, w.day).isBefore(weekStart));
}

/// After this time tonight's dinner is ratable even if nobody marked it cooked.
const rateFromMinutes = 20 * 60 + 30;

/// Tonight's rating is ready once the dinner is cooked or from 20:30.
bool tonightRatable({required String status, required DateTime now}) =>
    status == 'cooked' || now.hour * 60 + now.minute >= rateFromMinutes;

/// The one primary action for tonight's dinner: 'cook' until it is cooked (or 20:30 passes), then 'rate'.
String dinnerPrimaryAction({required String status, required DateTime now}) =>
    tonightRatable(status: status, now: now) ? 'rate' : 'cook';


/// What the Today "Training" card shows, from the SAME inputs the Train tab uses: the weekly schedule
/// (`train.schedule`, with its default when unset) and the programme clock (`train.programStart`).
enum TrainTodayKind { session, rest, setSwimDays }

class TrainTodayPlan {
  final TrainTodayKind kind;
  final String? mode; // home | gym | swim for a session
  final int week;
  final int month;
  const TrainTodayPlan(this.kind, this.mode, this.week, this.month);
}

/// From month 2 a schedule with no swim or gym day is the untouched month-1 default: ask for swim
/// days instead of pretending today is a home session (the Train tab shows the same prompt).
TrainTodayPlan trainTodayPlan(TrainSchedule schedule, ProgramClock clock, DateTime now, {String? phaseAck}) {
  final stale = clock.phase == TrainPhase.gymSwim && phaseAck != 'gymSwim' && schedule.swimDays.isEmpty && schedule.gymDays.isEmpty;
  if (stale) return TrainTodayPlan(TrainTodayKind.setSwimDays, null, clock.week, clock.month);
  final mode = schedule.modeFor(now.weekday);
  return TrainTodayPlan(mode == null ? TrainTodayKind.rest : TrainTodayKind.session, mode, clock.week, clock.month);
}


final _proteinNames = <String, RegExp>{
  'chicken': RegExp(r'chicken|thigh|breast|wing|فراخ', caseSensitive: false),
  'beef': RegExp(r'beef|steak|sirloin|tenderloin|ribeye|rump|mince|brisket|veal|لحم|سيرلوين', caseSensitive: false),
  'lamb': RegExp(r'lamb|mutton|ضاني|كستليتة', caseSensitive: false),
  'fish': RegExp(r'fish|bass|bream|sole|tilapia|snapper|fillet|mullet|سمك|قاروص|دنيس', caseSensitive: false),
  'shrimp': RegExp(r'shrimp|prawn|جمبري', caseSensitive: false),
  'seafood': RegExp(r'shrimp|calamari|squid|fish|bass|bream|mussel|seafood|جمبري|كاليماري', caseSensitive: false),
};
final _notProtein = RegExp(
    r'tomato|cucumber|onion|pepper|lettuce|romaine|eggplant|aubergine|potato|cabbage|carrot|zucchini|courgette|spinach|salad|greens|herb|parsley|cilantro|mint|rice|bean|chickpea|lentil|yogurt|yoghurt|cheese|pickle|lemon|lime|sauce|broth|stock|bread|flour|cauliflower|broccoli|fruit|طماطم|خيار|بصل|فلفل|خس|باذنجان|بطاطس',
    caseSensitive: false);

/// The dish's protein ingredient line (never a vegetable): by its protein type's words first, else the first big gram
/// line that is not a vegetable, dairy or grain (R4-B8).
IngredientLine? proteinLineOf(Dish dish) {
  final lines = decodeList(dish.ingredientsJson, IngredientLine.fromJson).where((l) => l.unit == 'g' && (l.qty ?? 0) >= 100).toList();
  final re = _proteinNames[(dish.proteinType ?? '').toLowerCase()];
  if (re != null) {
    final hit = lines.where((l) => re.hasMatch(l.name) && !_notProtein.hasMatch(l.name.replaceAll(re, ''))).firstOrNull ?? lines.where((l) => re.hasMatch(l.name)).firstOrNull;
    if (hit != null) return hit;
  }
  return lines.where((l) => (l.qty ?? 0) >= 300 && !_notProtein.hasMatch(l.name)).firstOrNull;
}

/// R3-U3 / R4-B8: a freezable dinner planned AFTER the Friday prep (a swap) has no bag, so the card must not tell them
/// to move a steak from the freezer. Returns "Not prepped: buy fresh, 750 g Beef ..." in that case, else null. Only when
/// the prep plan would have packed a bag for it: the week already has bags (it was prepped), [day] is after the prep
/// Friday (Friday's own dinner cooks fresh during the prep and never gets a bag) and is not in the past, and the dish is
/// freezable (the pack task is only scheduled for those); and no bag exists for it.
String? notPreppedNote(Dish dish, Iterable<FreezerBag> bags, DateTime day, DateTime today, {bool arabic = false}) {
  if (dish.mealType != 'dinner' || !FreezerInfo.parse(dish.freezerJson).freezable) return null;
  final d = DateTime(day.year, day.month, day.day);
  if (d.isBefore(DateTime(today.year, today.month, today.day))) return null;
  final week = prepWeekStart(d);
  if (d == DateTime(week.year, week.month, week.day)) return null;
  bool inWeek(FreezerBag b) => b.cookDay != null && prepWeekStart(b.cookDay!) == week;
  final live = [for (final b in bags) if (!b.deleted && bagIsActive(b)) b];
  if (!live.any(inWeek)) return null; // the week is not prepped yet: nothing to say
  if (live.any((b) => b.dishId == dish.id && b.cookDay != null && DateTime(b.cookDay!.year, b.cookDay!.month, b.cookDay!.day) == d)) return null;
  final protein = proteinLineOf(dish);
  final qty = protein?.qty;
  final name = protein == null ? null : (arabic ? protein.nameIn(true) : protein.name);
  final what = qty == null ? '' : ', ${qty.round()} ${arabic ? 'جم' : 'g'}${name == null ? '' : ' $name'}';
  return arabic ? 'مش متجهّز: اشتريه طازة$what' : 'Not prepped: buy fresh$what';
}

