// Pure freezer/fridge rules: shelf life, expiry colour, labels, QR payload,
// thaw-reminder plan, emergency buffer. No Flutter, no database.
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart' show addDays, daysBetweenDates;
import '../planner/rules/auto_plan.dart' show planClock;
import '../prep/prep_constants.dart';

const freezerMonths = 3;
const bufferTarget = 2;
const thawReminderFirstId = 1200;
const thawReminderLastId = 1299;

/// Breakfast "night before" reminders: one per evening for the next 7 nights.
const breakfastReminderFirstId = 1800;
const breakfastReminderLastId = 1899;

/// How many evenings ahead the thaw and breakfast reminders are scheduled (tonight + 6).
const reminderNightsAhead = 7;

enum Expiry { ok, soon, today, expired }

DateTime _d(DateTime d) => DateTime(d.year, d.month, d.day);

/// Raw marinated protein in the fridge: chicken 2 days, fish/shrimp/seafood 1 day,
/// red meat 3 days. A dish's own `keepsDaysFridge` wins.
/// Raw fish, shrimp and seafood: 1 day in the fridge, whatever a dish note says (trying-to-conceive food safety, R3-U2).
bool isRawSeafood(String? proteinType) => const {'fish', 'shrimp', 'seafood'}.contains((proteinType ?? '').toLowerCase());

/// What the card offers for a raw seafood bag that is not in the freezer (R4-B7).
enum RawSeafoodAction { none, freeze, discard }

/// Raw seafood outside the freezer: past its use-by it is binned, never frozen; one that still has a dinner (a cook day)
/// is cooked, not frozen; only a spare (no dinner needs it) that is still within its use-by is frozen today.
RawSeafoodAction rawSeafoodAction(FreezerBag bag, DateTime today) {
  if (bag.deleted || !bagIsActive(bag) || !isRawSeafood(bag.protein)) return RawSeafoodAction.none;
  if (bag.location == 'freezer' && bag.status == 'frozen') return RawSeafoodAction.none;
  final t = DateTime(today.year, today.month, today.day);
  final by = bag.useBy == null ? null : DateTime(bag.useBy!.year, bag.useBy!.month, bag.useBy!.day);
  if (by != null && by.isBefore(t)) return RawSeafoodAction.discard;
  if (bag.cookDay != null) return RawSeafoodAction.none;
  return RawSeafoodAction.freeze;
}

/// Note on a raw seafood spare that is already past its use-by.
const pastUseByNote = 'Past its use-by: discard';

int fridgeShelfDays(String? proteinType, {int? keepsDaysFridge}) {
  if (isRawSeafood(proteinType)) return 1;
  if (keepsDaysFridge != null && keepsDaysFridge > 0) return keepsDaysFridge;
  switch ((proteinType ?? '').toLowerCase()) {
    case 'chicken':
      return 2;
    case 'fish':
    case 'shrimp':
    case 'seafood':
      return 1;
    case 'beef':
    case 'lamb':
      return 3;
    default:
      return 2;
  }
}

class StoragePlan {
  final String location; // freezer | fridge
  final String status; // frozen | thawing
  final DateTime useBy;
  const StoragePlan(this.location, this.status, this.useBy);
}

/// Where a freshly packed bag goes. Mon-Thu dinners are frozen; dinners cooked
/// within 2 days (Sat/Sun) stay in the fridge, unless the raw shelf life would not
/// reach the cook day (e.g. Sunday fish packed Friday) - then it is frozen.
StoragePlan planStorage({
  required String? proteinType,
  required DateTime packedOn,
  required DateTime? cookDay,
  int? keepsDaysFridge,
}) {
  final packed = _d(packedOn);
  final shelf = fridgeShelfDays(proteinType, keepsDaysFridge: keepsDaysFridge);
  if (cookDay != null) {
    final days = daysBetweenDates(packed, cookDay);
    if (days <= fridgeDinnerDays && shelf >= days) {
      return StoragePlan('fridge', 'thawing', addDays(packed, shelf));
    }
  }
  return StoragePlan('freezer', 'frozen', addDays(packed, freezerShelfDays));
}

/// Colour class of a use-by date. Fridge items turn "soon" [fridgeSoonDays] ahead, frozen ones [freezerSoonDays].
Expiry expiryOf(DateTime? useBy, DateTime now, {String location = 'freezer'}) {
  if (useBy == null) return Expiry.ok;
  final days = daysBetweenDates(now, useBy);
  if (days < 0) return Expiry.expired;
  if (days == 0) return Expiry.today;
  return days <= (location == 'fridge' ? fridgeSoonDays : freezerSoonDays) ? Expiry.soon : Expiry.ok;
}

String proteinLabel(String? proteinType) {
  final p = (proteinType ?? '').trim();
  if (p.isEmpty) return '';
  return p[0].toUpperCase() + p.substring(1);
}

final _dayFmt = DateFormat('EEE d MMM');
final _dayYearFmt = DateFormat('EEE d MMM yyyy');
final _shortYearFmt = DateFormat('d MMM yyyy');

/// "Thu 11 Mar" (this year) or "Thu 11 Mar 2027" (any other year). [short] drops the weekday.
String fmtDay(DateTime d, {bool short = false}) {
  final other = d.year != DateTime.now().year;
  return (short ? (other ? _shortYearFmt : _shortFmt) : (other ? _dayYearFmt : _dayFmt)).format(d);
}
final _shortFmt = DateFormat('d MMM');

/// protein · treatment · split · cook day · packed date
String bagLabelText({
  String? protein,
  required String treatment,
  String? split,
  DateTime? cookDay,
  required DateTime packedOn,
}) {
  final parts = <String>[
    if (protein != null && protein.isNotEmpty) protein,
    treatment,
    if (split != null && split.isNotEmpty) split,
    if (cookDay != null) 'cook ${_dayFmt.format(cookDay)}',
    'packed ${_shortFmt.format(packedOn)}',
  ];
  return parts.join(' · ');
}

final _cookDayInNote = RegExp(r'\bcook\s+(?:day|mon|tue|wed|thu|fri|sat|sun)[a-z]*(?:\s+\d{1,2}\s+[A-Za-z]{3})?', caseSensitive: false);

/// Text added when the bag thaws (acid etc.). A "cook Tue" / "cook day" in the dish's stored note is
/// replaced by the bag's real cook day, so the label and the at-thaw note always name the same day.
String? atThawNote(FreezerInfo info, {DateTime? cookDay}) {
  final note = info.acidAtThaw ? (info.labelNote ?? 'Add the lemon juice / vinegar when it thaws') : info.labelNote;
  if (note == null || cookDay == null) return note;
  return note.replaceAll(_cookDayInNote, 'cook ${_dayFmt.format(cookDay)}');
}

/// Everything needed to insert the bag for a packed dinner.
class NewBag {
  final String? dishId;
  final String label, location, status;
  final String? protein, treatment, split, atThaw;
  final DateTime? cookDay;
  final DateTime packedOn;
  final DateTime useBy;
  const NewBag({
    this.dishId,
    required this.label,
    this.protein,
    this.treatment,
    this.split,
    this.atThaw,
    this.cookDay,
    required this.packedOn,
    required this.useBy,
    required this.location,
    required this.status,
  });
}

NewBag buildBag({
  required String? dishId,
  required String dishName,
  required String? proteinType,
  required String? splitNote,
  required FreezerInfo freezer,
  required DateTime cookDay,
  required DateTime packedOn,

  /// Replaces the dish's stored at-thaw note (e.g. "mix the marinade and add it as it thaws" when the
  /// marinating moved to the cook day).
  String? atThawOverride,
}) {
  final plan = planStorage(
    proteinType: proteinType,
    packedOn: packedOn,
    cookDay: cookDay,
    keepsDaysFridge: freezer.keepsDaysFridge,
  );
  final protein = proteinLabel(proteinType);
  return NewBag(
    dishId: dishId,
    label: bagLabelText(protein: protein, treatment: dishName, split: splitNote, cookDay: cookDay, packedOn: packedOn),
    protein: protein.isEmpty ? null : protein,
    treatment: dishName,
    split: splitNote,
    atThaw: atThawOverride ?? atThawNote(freezer, cookDay: cookDay),
    cookDay: _d(cookDay),
    packedOn: _d(packedOn),
    useBy: plan.useBy,
    location: plan.location,
    status: plan.status,
  );
}

/// Use-by of a bag that was just thawed on [today] (never refrozen): raw fish and shellfish keep 1 day,
/// other raw protein 2, cooked chicken and other cooked dishes 3. The freezer's own use-by is never
/// later than the fridge's, so the earlier date wins when the bag was already close to its date.
///
/// A bag counts as cooked when [cooked] is set, its label says "cooked", or its dish is in [cookedDishIds] (the
/// commissary braises: dishes tagged `braise` are cooked, cooled and frozen, so they keep 3 days, not the raw 2).
DateTime thawedUseBy(FreezerBag bag, DateTime today, {bool cooked = false, Set<String> cookedDishIds = const {}}) {
  final p = (bag.protein ?? '').toLowerCase();
  final isCooked = cooked || (bag.dishId != null && cookedDishIds.contains(bag.dishId)) || RegExp(r'\bcooked\b').hasMatch(bag.label.toLowerCase());
  final raw = RegExp(r'fish|shrimp|prawn|seafood|calamari|squid').hasMatch(p);
  final days = isCooked ? 3 : (raw ? 1 : 2);
  final t = addDays(_d(today), days);
  final old = bag.useBy == null ? null : _d(bag.useBy!);
  return old != null && old.isBefore(t) ? old : t;
}

bool bagIsActive(FreezerBag b) => b.status != 'used' && b.status != 'discarded';

/// Sections shown on the Freezer screen.
enum BagSection { freezer, fridge, used }

BagSection sectionOf(FreezerBag b) {
  if (!bagIsActive(b)) return BagSection.used;
  return b.location == 'fridge' || b.status == 'thawing' ? BagSection.fridge : BagSection.freezer;
}

/// A bag outside the freezer whose use-by day has passed: nobody eats it any more (R7-B1). Any protein, spare or not.
bool bagExpiredOutsideFreezer(FreezerBag b, DateTime today) {
  if (b.deleted || !bagIsActive(b) || b.useBy == null) return false;
  if (b.location == 'freezer') return false;
  return _d(b.useBy!).isBefore(_d(today));
}

/// Emergency dinners in stock. A raw seafood bag that sits in the fridge is not one: it keeps a day and is
/// either frozen today or cooked, never "usable until Monday" (R3-U2). A spare outside the freezer that is past its
/// use-by is not one either: it is to be discarded (R7-B1). [today] defaults to the app's day.
int bufferCount(Iterable<FreezerBag> bags, {DateTime? today}) {
  final t = today ?? planClock();
  return bags
      .where((b) =>
          !b.deleted &&
          bagIsActive(b) &&
          b.emergencyBuffer &&
          !(isRawSeafood(b.protein) && (b.location == 'fridge' || b.status == 'thawing')) &&
          !bagExpiredOutsideFreezer(b, t))
      .length;
}

/// A stored at-thaw note without its own "At thaw:" lead-in, so a card that adds the heading does not say it twice (R7-U4).
String atThawBody(String note) => note.replaceFirst(RegExp(r'^\s*(at thaw|عند فك التجميد|عند الفك|وقت الفك)\s*:\s*', caseSensitive: false), '');

/// R7-U2: the bags Today asks to deal with. A bag outside the freezer that is past its use-by, or a spare (no dinner of its
/// own, e.g. its dinner was skipped or eaten out) with no planned dinner of its dish inside its remaining life: it is
/// never refrozen once thawed, so the choice is cook it, or discard it. [plannedDinners] are the planned dinners (dish id
/// and day) from today on.
List<FreezerBag> bagsToDeal(Iterable<FreezerBag> bags, DateTime today, Iterable<(String?, DateTime)> plannedDinners) {
  final t = _d(today);
  final out = <FreezerBag>[];
  for (final b in bags) {
    if (b.deleted || !bagIsActive(b) || b.location == 'freezer' || b.useBy == null) continue;
    if (bagExpiredOutsideFreezer(b, t)) {
      out.add(b);
      continue;
    }
    if (b.cookDay != null || !b.emergencyBuffer || !isRawSeafood(b.protein)) continue;
    final by = _d(b.useBy!);
    final cookable = plannedDinners.any((d) => d.$1 == b.dishId && !_d(d.$2).isBefore(t) && !_d(d.$2).isAfter(by));
    if (!cookable) out.add(b);
  }
  return out;
}

/// R7-B2: a bag in the fridge (or thawing) whose use-by day is before the dinner it is for. Frozen bags are not
/// judged here (their use-by is the freezer's). A spare has no dinner.
bool bagUseByBeforeDinner(FreezerBag b) {
  if (b.deleted || !bagIsActive(b) || b.cookDay == null || b.useBy == null) return false;
  if (b.location == 'freezer' && b.status == 'frozen') return false;
  return _d(b.useBy!).isBefore(_d(b.cookDay!));
}

/// R8-U5: THE red line for a bag that expires before its dinner. The Fridge chip, the dinner card and "Tomorrow's bag"
/// all say it with this one function ("Use by Mon · dinner Tue: cook earlier or discard"), so none of them can say
/// "cook it tomorrow" while another says "discard".
String bagConflictText(DateTime useBy, DateTime dinner, {bool arabic = false}) {
  String day(DateTime d) => DateFormat('EEE', arabic ? 'ar' : 'en_US').format(d);
  final by = day(useBy), f = day(dinner);
  return arabic ? 'يُستخدم قبل $by · العشاء $f: اطبخه بدري أو ارميه' : 'Use by $by · dinner $f: cook earlier or discard';
}

/// The conflict line of [b], or null when its use-by is fine for its dinner (see [bagUseByBeforeDinner]).
String? bagConflictLine(FreezerBag b, {bool arabic = false}) =>
    bagUseByBeforeDinner(b) ? bagConflictText(b.useBy!, b.cookDay!, arabic: arabic) : null;

/// Message for the manual bag edit, null when the values are fine (R7-B2): a fridge bag must keep until its cook day.
String? bagEditError({required String location, required DateTime? cookDay, required DateTime? useBy, bool arabic = false}) {
  if (location != 'fridge' || cookDay == null || useBy == null) return null;
  if (!_d(useBy).isBefore(_d(cookDay))) return null;
  return arabic
      ? 'الكيس في التلاجة وتاريخ استخدامه قبل يوم الطهي. غيّر التاريخين أو الكيس يروح الفريزر.'
      : 'A fridge bag cannot expire before its cook day. Change one of the dates, or keep it in the freezer.';
}

class ThawWavePlan {
  final List<FreezerBag> moveNow;
  final List<FreezerBag> holdForNightBefore;
  const ThawWavePlan({
    this.moveNow = const [],
    this.holdForNightBefore = const [],
  });
  bool get isEmpty => moveNow.isEmpty && holdForNightBefore.isEmpty;
}

/// True when [b] is an active, non-buffer frozen bag with no assigned cook day (commissary stock).
bool isCommissaryStockBag(FreezerBag b) =>
    !b.deleted &&
    bagIsActive(b) &&
    b.location == 'freezer' &&
    b.status == 'frozen' &&
    b.cookDay == null &&
    !b.emergencyBuffer &&
    b.dishId != null;

/// Available commissary stock bags grouped by dish id.
Map<String, int> countCommissaryStockByDish(Iterable<FreezerBag> bags) {
  final counts = <String, int>{};
  for (final b in bags) {
    if (!isCommissaryStockBag(b)) continue;
    counts[b.dishId!] = (counts[b.dishId!] ?? 0) + 1;
  }
  return counts;
}

/// Splits frozen bags due in the next 1..[windowDays] days into bags safe to move to the fridge now
/// vs. bags that must wait until the night before (consistent with [thawedUseBy] and TTC seafood safety).
ThawWavePlan planThawWave(Iterable<FreezerBag> bags, DateTime today, {int windowDays = 3, Set<String> cookedDishIds = const {}}) {
  final t = _d(today);
  final moveNow = <FreezerBag>[];
  final hold = <FreezerBag>[];
  final candidates = [
    for (final b in bags)
      if (!b.deleted && bagIsActive(b) && b.location == 'freezer' && b.status == 'frozen' && b.cookDay != null) b,
  ]..sort((a, b) {
      final c = _d(a.cookDay!).compareTo(_d(b.cookDay!));
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  for (final b in candidates) {
    final cook = _d(b.cookDay!);
    final days = daysBetweenDates(t, cook);
    if (days < 1 || days > windowDays) continue;
    if (isRawSeafood(b.protein)) {
      if (days == 1) {
        moveNow.add(b);
      } else {
        hold.add(b);
      }
      continue;
    }
    if ((b.protein ?? '').toLowerCase() == 'chicken') {
      if (days <= 2 && !thawedUseBy(b, t, cookedDishIds: cookedDishIds).isBefore(cook)) {
        moveNow.add(b);
      } else {
        hold.add(b);
      }
      continue;
    }
    if (!thawedUseBy(b, t, cookedDishIds: cookedDishIds).isBefore(cook)) {
      moveNow.add(b);
    } else {
      hold.add(b);
    }
  }
  return ThawWavePlan(moveNow: moveNow, holdForNightBefore: hold);
}

/// What a thaw move on [today] would do to a bag whose dinner is later than the thawed use-by (R7-B2).
class ThawWarning {
  /// The use-by the bag would get if moved now.
  final DateTime useBy;
  final DateTime cookDay;

  /// The evening to move it instead (the night before the dinner); null when that cannot help.
  final DateTime? moveOn;
  const ThawWarning(this.useBy, this.cookDay, this.moveOn);
}

ThawWarning? thawWarning(FreezerBag bag, DateTime today, {Set<String> cookedDishIds = const {}}) {
  if (bag.cookDay == null) return null;
  final cook = _d(bag.cookDay!);
  final useBy = thawedUseBy(bag, today, cookedDishIds: cookedDishIds);
  if (!useBy.isBefore(cook)) return null;
  final night = addDays(cook, -1);
  // moving on the night before gets the full thaw days, unless the bag's own use-by is already earlier
  final later = thawedUseBy(bag, night, cookedDishIds: cookedDishIds);
  return ThawWarning(useBy, cook, !later.isBefore(cook) ? night : null);
}

/// QR payload for a bag.
String qrPayload(String bagId) => 'jarz:bag:$bagId';

String? parseQrPayload(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  return s.startsWith('jarz:bag:') && s.length > 9 ? s.substring(9) : null;
}

class ThawReminder {
  final int id;
  final DateTime at;
  final String title, body;
  final String bagId;
  const ThawReminder(this.id, this.at, this.title, this.body, this.bagId);
}

/// 21:00 on the evening before the cook day, for each frozen bag cooked within the next
/// [reminderNightsAhead] nights (tomorrow .. 7 days ahead). Evenings already past are skipped.
///
/// [nightNotes] (bag id to text) replaces a bag's stored at-thaw note in the reminder body: the night-before
/// reminder carries only what is done at the thaw move, never a cook-day step such as the citrus that goes on
/// 2-4 h before cooking (R3-A5). An empty text means no note.
List<ThawReminder> planThawReminders(Iterable<FreezerBag> bags, DateTime now, {int hour = 21, Map<String, String> nightNotes = const {}}) {
  final today = _d(now);
  final due = <(DateTime, FreezerBag)>[];
  for (final b in bags) {
    if (b.deleted || b.status != 'frozen' || b.location != 'freezer' || b.cookDay == null) continue;
    final cook = _d(b.cookDay!);
    final at = DateTime(cook.year, cook.month, cook.day - 1, hour);
    final ahead = daysBetweenDates(today, cook);
    if (ahead < 1 || ahead > reminderNightsAhead || !at.isAfter(now)) continue;
    due.add((at, b));
  }
  due.sort((x, y) {
    final c = x.$1.compareTo(y.$1);
    return c != 0 ? c : x.$2.id.compareTo(y.$2.id);
  });
  final out = <ThawReminder>[];
  for (var i = 0; i < due.length && thawReminderFirstId + i <= thawReminderLastId; i++) {
    final (at, b) = due[i];
    final text = nightNotes.containsKey(b.id) ? nightNotes[b.id] : b.atThaw;
    final note = (text == null || text.isEmpty) ? '' : ' $text';
    out.add(ThawReminder(
      thawReminderFirstId + i,
      at,
      'Move tomorrow\'s dinner to the fridge',
      '${b.treatment ?? b.label}: take it out of the freezer now.$note',
      b.id,
    ));
  }
  return out;
}

class BreakfastReminder {
  final int id;
  final DateTime at;
  final String title, body;
  const BreakfastReminder(this.id, this.at, this.title, this.body);
}

/// 21:00 reminders for the "night before" breakfast steps of the next [reminderNightsAhead]
/// mornings. [stepsByMorning] maps a morning (date) to its steps; id = 1800 + nights from today.
List<BreakfastReminder> planBreakfastReminders(Map<DateTime, List<String>> stepsByMorning, DateTime now, {int hour = 21}) {
  final today = _d(now);
  final out = <BreakfastReminder>[];
  for (var n = 0; n < reminderNightsAhead; n++) {
    final evening = DateTime(today.year, today.month, today.day + n);
    final morning = DateTime(today.year, today.month, today.day + n + 1);
    final steps = stepsByMorning.entries.where((e) => _d(e.key) == morning).expand((e) => e.value).toList();
    final at = DateTime(evening.year, evening.month, evening.day, hour);
    if (steps.isEmpty || !at.isAfter(now)) continue;
    out.add(BreakfastReminder(
      breakfastReminderFirstId + n,
      at,
      'Tonight: set up the breakfast for tomorrow',
      steps.join('; '),
    ));
  }
  return out;
}

/// Plain-text sheet of labels (for sharing).
String labelsAsText(Iterable<FreezerBag> bags, {bool arabic = false}) {
  final b = StringBuffer();
  for (final bag in bags) {
    b.writeln(bag.label);
    if (bag.atThaw != null && bag.atThaw!.isNotEmpty) b.writeln('  ${arabic ? 'عند فك التجميد' : 'At thaw'}: ${atThawBody(bag.atThaw!)}');
    if (bag.useBy != null) b.writeln(arabic
        ? '  يُستخدم قبل ${fmtDay(bag.useBy!)} (${bag.location == 'fridge' ? 'الثلاجة' : 'الفريزر'})'
        : '  Use by ${fmtDay(bag.useBy!)} (${bag.location})');
    b.writeln('  ${qrPayload(bag.id)}');
    b.writeln();
  }
  return b.toString().trimRight();
}

/// Ids of the bags that a cooked dinner of [dishId] on [day] uses up. Exact match first: every
/// non-buffer bag of the dish with cookDay == [day] that is still frozen/thawing. With no exact match,
/// the oldest thawing bag of the dish whose cook day is within one day of [day]; with none of those, the
/// oldest thawing emergency-buffer bag of the dish (the buffer dinner was cooked: the bag is eaten, the
/// buffer count drops).
List<String> bagsUsedByCooking(Iterable<FreezerBag> bags, String dishId, DateTime day) {
  final d = _d(day);
  final live = bags.where((b) => !b.deleted && b.dishId == dishId && bagIsActive(b)).toList();
  final exact = live.where((b) => !b.emergencyBuffer && b.cookDay != null && _d(b.cookDay!) == d).toList();
  if (exact.isNotEmpty) return [for (final b in exact) b.id];
  final near = live
      .where((b) => !b.emergencyBuffer && b.status == 'thawing' && b.cookDay != null && daysBetweenDates(d, b.cookDay!).abs() <= 1)
      .toList()
    ..sort((a, b) => a.packedOn.compareTo(b.packedOn));
  if (near.isNotEmpty) return [near.first.id];
  final buffer = live.where((b) => b.emergencyBuffer && b.status == 'thawing').toList()..sort((a, b) => a.packedOn.compareTo(b.packedOn));
  return buffer.isEmpty ? const [] : [buffer.first.id];
}

/// The bag to put back when a cooked dinner is set back to planned: the most recently changed `used` bag
/// of the dish with exactly that cook day; only when there is none, one within one day of [day] (and only
/// when [allowNear]: a dinner with no use record cooked from no bag must not give back a neighbour's bag).
String? bagToRestoreOnUncook(Iterable<FreezerBag> bags, String dishId, DateTime day, {bool allowNear = true}) {
  final d = _d(day);
  final used = bags.where((b) => !b.deleted && b.dishId == dishId && b.status == 'used' && b.cookDay != null).toList();
  List<FreezerBag> pick(bool Function(FreezerBag) f) => used.where(f).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  final exact = pick((b) => _d(b.cookDay!) == d);
  if (exact.isNotEmpty) return exact.first.id;
  if (!allowNear) return null;
  final near = pick((b) => daysBetweenDates(d, b.cookDay!).abs() <= 1);
  return near.isEmpty ? null : near.first.id;
}

/// What to do with a bag whose dinner is gone from the plan (R2-M3).
class BagFix {
  final String bagId;

  /// The dinner moved: the bag follows it to this day. Null = no dinner left, the bag becomes a spare
  /// (emergency buffer).
  final DateTime? newCookDay;

  /// True when [bagId] is a spare (made by an earlier plan edit) that goes back to a dinner (R3-A1).
  final bool fromSpare;

  /// The cook day the bag had when it became a spare (kept so the dinner coming back takes its own bag).
  final DateTime? spareFromDay;
  const BagFix(this.bagId, this.newCookDay, {this.fromSpare = false, this.spareFromDay});
  bool get isSpare => newCookDay == null;

  @override
  String toString() => 'BagFix($bagId, ${newCookDay ?? 'spare'}${fromSpare ? ', from spare' : ''})';
}

/// Can [b] still be used for a dinner on [day]? Never a day in the past; a fridge (or thawing) bag only up to
/// its use-by; a frozen bag any day from today on (R3-B5).
bool bagServesDay(FreezerBag b, DateTime day, DateTime? today) {
  final d = _d(day);
  if (today != null && d.isBefore(_d(today))) return false;
  final fridge = b.location == 'fridge' || b.status == 'thawing';
  if (fridge && b.useBy != null && d.isAfter(_d(b.useBy!))) return false;
  return true;
}

/// The bags that no longer match a planned dinner. A bag with a dish and a cook day is backed when a
/// planned or cooked dinner of that dish sits on that day. An unbacked bag is only touched when the plan
/// shows its dinner went: another dinner on that day, or the dish's own dinner there was skipped, eaten
/// out or cleared (so a hand-made bag for a day nobody planned stays). It follows the same dish to its
/// new day when there is a planned dinner of it without a bag (from [today] on, inside the bag's safe life);
/// otherwise it becomes a spare. A spare made this way ([spareFrom]: bag id to the cook day it had) goes
/// back to a dinner of the same dish when that dinner returns, the one it came from first (R3-A1). Spares
/// that were made on purpose (the emergency buffer) have no [spareFrom] entry and are never touched.
List<BagFix> planBagFixes(
  Iterable<FreezerBag> bags,
  Iterable<PlanEntry> entries, {
  DateTime? today,
  Map<String, DateTime> spareFrom = const {},
  bool claimCommissaryStock = true,
}) {
  String k(String dish, DateTime day) => '$dish|${_d(day)}';
  final dinners = [for (final e in entries) if (e.slot == 'dinner' && e.dishId != null) e];
  final backing = {for (final e in dinners) if (!e.deleted && (e.status == 'planned' || e.status == 'cooked')) k(e.dishId!, e.day)};
  final liveDays = {for (final e in dinners) if (!e.deleted && (e.status == 'planned' || e.status == 'cooked')) _d(e.day)};
  final gone = {for (final e in dinners) if (e.deleted || e.status == 'skipped' || e.status == 'eaten_out') k(e.dishId!, e.day)};
  final active = [
    for (final b in bags)
      if (!b.deleted && bagIsActive(b) && !b.emergencyBuffer && b.dishId != null && b.cookDay != null) b
  ]..sort((a, b) => _d(a.cookDay!).compareTo(_d(b.cookDay!)));
  final claimed = {for (final b in active) if (backing.contains(k(b.dishId!, b.cookDay!))) k(b.dishId!, b.cookDay!)};
  // planned dinners that have no bag yet, by dish
  final open = <String, List<DateTime>>{};
  for (final e in dinners) {
    if (e.deleted || e.status != 'planned') continue;
    if (claimed.contains(k(e.dishId!, e.day))) continue;
    open.putIfAbsent(e.dishId!, () => []).add(_d(e.day));
  }
  final out = <BagFix>[];
  for (final b in active) {
    final key = k(b.dishId!, b.cookDay!);
    if (backing.contains(key)) continue;
    final evidence = gone.contains(key) || liveDays.contains(_d(b.cookDay!));
    if (!evidence) continue;
    final from = _d(b.cookDay!);
    final days = [for (final x in open[b.dishId] ?? const <DateTime>[]) if (bagServesDay(b, x, today)) x];
    if (days.isEmpty) {
      out.add(BagFix(b.id, null, spareFromDay: from));
      continue;
    }
    final best = (days..sort((x, y) => daysBetweenDates(from, x).abs().compareTo(daysBetweenDates(from, y).abs()))).first;
    open[b.dishId!] = [for (final x in open[b.dishId]!) if (x != best) x];
    out.add(BagFix(b.id, best, spareFromDay: from));
  }
  // R3-A1: spares from earlier plan edits go back to a dinner of their dish that has no bag.
  final spares = [
    for (final b in bags)
      if (!b.deleted && bagIsActive(b) && b.emergencyBuffer && b.dishId != null && spareFrom.containsKey(b.id)) b
  ]..sort((a, b) => a.packedOn.compareTo(b.packedOn));
  final spent = {for (final f in out) f.bagId};
  void link(FreezerBag b, DateTime day) {
    open[b.dishId!] = [for (final x in open[b.dishId]!) if (x != day) x];
    spent.add(b.id);
    out.add(BagFix(b.id, day, fromSpare: true));
  }

  for (final dish in open.keys.toList()) {
    final mine = [for (final b in spares) if (b.dishId == dish && !spent.contains(b.id)) b];
    // 1) the dinner the bag originally belonged to
    for (final day in [...open[dish]!]..sort()) {
      final own = mine.where((b) => !spent.contains(b.id) && _d(spareFrom[b.id]!) == day && bagServesDay(b, day, today));
      if (own.isNotEmpty) link(own.first, day);
    }
    // 2) any other spare of the same dish for a dinner still without a bag
    for (final day in [...open[dish]!]..sort()) {
      // R4-B11: only a dinner of the spare's own prep week (a spare never silently becomes a dinner weeks away)
      final any = mine.where((b) => !spent.contains(b.id) && bagServesDay(b, day, today) && daysBetweenDates(_d(spareFrom[b.id]!), day).abs() <= 6);
      if (any.isNotEmpty) link(any.first, day);
    }
  }
  if (claimCommissaryStock) {
    final stock = [
      for (final b in bags)
        if (isCommissaryStockBag(b) && !spent.contains(b.id)) b,
    ]..sort((a, b) {
        final c = a.packedOn.compareTo(b.packedOn);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    for (final dish in open.keys.toList()) {
      final mine = [for (final b in stock) if (b.dishId == dish && !spent.contains(b.id)) b];
      if (mine.isEmpty) continue;
      for (final day in [...open[dish]!]..sort()) {
        final hit = mine.where((b) => !spent.contains(b.id) && bagServesDay(b, day, today));
        if (hit.isEmpty) continue;
        final b = hit.first;
        open[dish] = [for (final x in open[dish]!) if (x != day) x];
        spent.add(b.id);
        out.add(BagFix(b.id, day, fromSpare: false));
      }
    }
  }
  return out;
}

/// What Today says about tomorrow's protein when no frozen bag is due to be moved: it is already in the fridge
/// (a Friday/Saturday/Sunday dinner packed or marinated in the fridge), or tomorrow is shopping day and the
/// protein is bought fresh. Null = nothing is prepared for it ("no frozen bag: buy fresh" is then true).
List<FreezerBag> _fridgeBagsFor(DateTime tomorrow, Iterable<FreezerBag> bags, Set<String> dishIds) {
  final d = _d(tomorrow);
  return [
    for (final b in bags)
      if (!b.deleted && bagIsActive(b) && b.dishId != null && dishIds.contains(b.dishId) && (b.location == 'fridge' || b.status == 'thawing') && (b.cookDay == null || _d(b.cookDay!) == d)) b
  ];
}

/// R8-U5: tomorrow's bag in the fridge expires before tomorrow's dinner (the note is then the red conflict line).
bool tomorrowBagConflict(DateTime tomorrow, Iterable<FreezerBag> bags, Set<String> dishIds) =>
    _fridgeBagsFor(tomorrow, bags, dishIds).any(bagUseByBeforeDinner);

String? tomorrowProteinNote(DateTime tomorrow, Iterable<FreezerBag> bags, Set<String> dishIds, {bool arabic = false}) {
  final d = _d(tomorrow);
  final inFridge = _fridgeBagsFor(tomorrow, bags, dishIds);
  if (inFridge.isNotEmpty) {
    // R8-U5: a bag that expires before tomorrow's dinner never gets "Cook it tomorrow": the red conflict line instead.
    final bad = [for (final b in inFridge) if (bagUseByBeforeDinner(b)) b];
    if (bad.isNotEmpty) {
      return bad.map((b) => '${b.treatment ?? b.label}: ${bagConflictLine(b, arabic: arabic)}').toSet().join('\n');
    }
    final names = inFridge.map((b) => b.treatment ?? b.label).toSet().join(arabic ? '، ' : ', ');
    return arabic ? 'جاهز في التلاجة: $names. اطبخه بكرة.' : 'Already in the fridge: $names. Cook it tomorrow.';
  }
  if (d.weekday == DateTime.friday) {
    return arabic ? 'بكرة يوم الشراء: البروتين بيتشترى ويتجهّز طازة.' : 'Tomorrow is shopping day: the protein is bought and prepped fresh.';
  }
  // R7-B7: tomorrow is Saturday, so today is Friday: Saturday's protein is the Friday purchase, packed in tonight's prep
  if (d.weekday == DateTime.saturday) {
    return arabic
        ? 'بروتين السبت: بيتشترى النهاردة ويتغلّف في تحضير الليلة.'
        : 'Saturday\'s protein: bought and packed in tonight\'s prep.';
  }
  return null;
}

/// True when [bags] hold an active bag of [dishId] for the cook day [day] (a protein that was actually bought).
bool hasBagFor(Iterable<FreezerBag> bags, String? dishId, DateTime day) =>
    bags.any((b) => !b.deleted && bagIsActive(b) && b.dishId == dishId && b.cookDay != null && _d(b.cookDay!) == _d(day));


/// R6-U4: the active bag of [dishId] for the cook day [day] when it is STILL in the freezer (a swapped-in dinner
/// whose bag was never moved). Null when there is no such bag.
FreezerBag? frozenBagForDinner(Iterable<FreezerBag> bags, String? dishId, DateTime day) {
  if (dishId == null) return null;
  for (final b in bags) {
    if (b.deleted || !bagIsActive(b) || b.dishId != dishId || b.cookDay == null || _d(b.cookDay!) != _d(day)) continue;
    if (b.location == 'freezer' && b.status == 'frozen') return b;
  }
  return null;
}

/// What Today says about a dinner whose bag is still frozen: never "from the fridge".
String stillFrozenNote({bool arabic = false}) => arabic
    ? 'لسه متجمّد: فُكّه في مياه باردة حوالي 20 دقيقة، أو انقله للتلاجة دلوقتي.'
    : 'Still frozen: thaw the bag in cold water for about 20 min, or move it to the fridge now.';
