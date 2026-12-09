// Pure freezer/fridge rules: shelf life, expiry colour, labels, QR payload,
// thaw-reminder plan, emergency buffer. No Flutter, no database.
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/models/models.dart';

const freezerMonths = 3;
const freezerDays = 92;
const bufferTarget = 2;
const thawReminderFirstId = 1200;
const thawReminderLastId = 1299;

enum Expiry { ok, soon, today, expired }

DateTime _d(DateTime d) => DateTime(d.year, d.month, d.day);

/// Raw marinated protein in the fridge: chicken 2 days, fish/shrimp/seafood 1 day,
/// red meat 3 days. A dish's own `keepsDaysFridge` wins.
int fridgeShelfDays(String? proteinType, {int? keepsDaysFridge}) {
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
    final days = _d(cookDay).difference(packed).inDays;
    if (days <= 2 && shelf >= days) {
      return StoragePlan('fridge', 'thawing', packed.add(Duration(days: shelf)));
    }
  }
  return StoragePlan('freezer', 'frozen', packed.add(const Duration(days: freezerDays)));
}

/// Colour class of a use-by date. Fridge items turn "soon" 1 day ahead, frozen ones 14 days ahead.
Expiry expiryOf(DateTime? useBy, DateTime now, {String location = 'freezer'}) {
  if (useBy == null) return Expiry.ok;
  final days = _d(useBy).difference(_d(now)).inDays;
  if (days < 0) return Expiry.expired;
  if (days == 0) return Expiry.today;
  return days <= (location == 'fridge' ? 1 : 14) ? Expiry.soon : Expiry.ok;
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

/// Text added when the bag thaws (acid etc.).
String? atThawNote(FreezerInfo info) {
  if (info.acidAtThaw) return info.labelNote ?? 'Add the lemon juice / vinegar when it thaws';
  return info.labelNote;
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
    atThaw: atThawNote(freezer),
    cookDay: _d(cookDay),
    packedOn: _d(packedOn),
    useBy: plan.useBy,
    location: plan.location,
    status: plan.status,
  );
}

bool bagIsActive(FreezerBag b) => b.status != 'used' && b.status != 'discarded';

/// Sections shown on the Freezer screen.
enum BagSection { freezer, fridge, used }

BagSection sectionOf(FreezerBag b) {
  if (!bagIsActive(b)) return BagSection.used;
  return b.location == 'fridge' || b.status == 'thawing' ? BagSection.fridge : BagSection.freezer;
}

int bufferCount(Iterable<FreezerBag> bags) => bags.where((b) => !b.deleted && bagIsActive(b) && b.emergencyBuffer).length;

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

/// 21:00 tonight for each frozen bag whose cook day is tomorrow.
List<ThawReminder> planThawReminders(Iterable<FreezerBag> bags, DateTime now, {int hour = 21}) {
  final tomorrow = _d(now).add(const Duration(days: 1));
  final at = DateTime(now.year, now.month, now.day, hour);
  if (!at.isAfter(now)) return const [];
  final due = bags
      .where((b) => !b.deleted && b.status == 'frozen' && b.location == 'freezer' && b.cookDay != null && _d(b.cookDay!) == tomorrow)
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final out = <ThawReminder>[];
  for (var i = 0; i < due.length && thawReminderFirstId + i <= thawReminderLastId; i++) {
    final b = due[i];
    final note = (b.atThaw == null || b.atThaw!.isEmpty) ? '' : ' ${b.atThaw}';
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

/// Plain-text sheet of labels (for sharing).
String labelsAsText(Iterable<FreezerBag> bags, {bool arabic = false}) {
  final b = StringBuffer();
  for (final bag in bags) {
    b.writeln(bag.label);
    if (bag.atThaw != null && bag.atThaw!.isNotEmpty) b.writeln('  ${arabic ? 'عند فك التجميد' : 'At thaw'}: ${bag.atThaw}');
    if (bag.useBy != null) b.writeln(arabic
        ? '  يُستخدم قبل ${fmtDay(bag.useBy!)} (${bag.location == 'fridge' ? 'الثلاجة' : 'الفريزر'})'
        : '  Use by ${fmtDay(bag.useBy!)} (${bag.location})');
    b.writeln('  ${qrPayload(bag.id)}');
    b.writeln();
  }
  return b.toString().trimRight();
}
