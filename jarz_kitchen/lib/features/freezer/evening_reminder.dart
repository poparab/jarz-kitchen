// The one 21:00 reminder of an evening: thaw moves first, then what to pack or set up for breakfast,
// then what to soak.
import 'package:drift/drift.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart' show appLanguageKey;
import '../../core/models/models.dart';
import '../prep/at_thaw.dart';
import '../prep/prep_list.dart' show PrepList;
import '../prep/prep_repository.dart' show PrepRepository, boiledEggsTicked;
import '../today/today_logic.dart' show nightBeforeSteps;
import 'freezer_logic.dart';
import 'freezer_repository.dart' show thawNightNotes;

/// One bag to move tonight.
class EveningThaw {
  const EveningThaw(this.name, this.note, this.bagId);
  final String name, note, bagId;
}

class EveningReminder {
  const EveningReminder(this.id, this.at, this.title, this.body, this.payload);
  final int id;
  final DateTime at;
  final String title, body, payload;
}

/// Merges the three kinds per night (maps are keyed by the evening's date). One reminder per evening
/// from tonight to [reminderNightsAhead] nights ahead; id = 1200 + nights from today.
List<EveningReminder> planEveningReminders({
  Map<DateTime, List<EveningThaw>> thaw = const {},
  Map<DateTime, List<String>> pack = const {},
  Map<DateTime, List<String>> soak = const {},
  required DateTime now,
  bool arabic = false,
  int hour = 21,
}) {
  final out = <EveningReminder>[];
  for (var n = 0; n <= reminderNightsAhead; n++) {
    final night = DateTime(now.year, now.month, now.day + n);
    final at = DateTime(night.year, night.month, night.day, hour);
    if (!at.isAfter(now)) continue;
    final bags = thaw[night] ?? const <EveningThaw>[];
    final soaks = soak[night] ?? const <String>[];
    final lines = <String>[
      for (final b in bags) '${arabic ? 'للتلاجة' : 'Thaw'}: ${b.name}${b.note.isEmpty ? '' : '. ${b.note}'}',
      ...{...?pack[night]},
      if (soaks.isNotEmpty) '${arabic ? 'انقع' : 'Soak'}: ${soaks.join(arabic ? '، ' : '; ')}',
    ];
    if (lines.isEmpty) continue;
    out.add(EveningReminder(
      thawReminderFirstId + n,
      at,
      arabic ? 'الليلة في دقيقتين' : 'Tonight in 2 minutes',
      lines.join('\n'),
      bags.isEmpty ? '/' : 'freezer:${bags.first.bagId}',
    ));
  }
  return out;
}

/// Reads the plan, the bags and the prep sessions and returns the evenings' reminders, in the app language.
Future<List<EveningReminder>> buildEveningReminders(AppDatabase db, {required DateTime now}) async {
  final arabic = await getSetting(db, appLanguageKey) == 'ar';
  final bags = await (db.select(db.freezerBags)..where((t) => t.deleted.equals(false))).get();
  final dishCache = <String, Dish?>{};
  Future<Dish?> dishOf(String? id) async => id == null
      ? null
      : dishCache[id] ??= await (db.select(db.dishes)..where((d) => d.id.equals(id))).getSingleOrNull();

  final thaw = <DateTime, List<EveningThaw>>{};
  final nightNotes = await thawNightNotes(db, bags);
  for (final r in planThawReminders(bags, now, nightNotes: nightNotes)) {
    final b = bags.firstWhere((x) => x.id == r.bagId);
    var name = b.treatment ?? b.label;
    var note = nightNotes[b.id] ?? b.atThaw ?? '';
    final dish = await dishOf(b.dishId);
    if (arabic && dish != null) {
      if ((dish.nameAr ?? '').isNotEmpty) name = dish.nameAr!;
      if (note.isNotEmpty) {
        final items = await atThawItemsForDish(db, dish, b.cookDay!);
        note = atThawItemsNote([for (final i in items) if (!i.onCookDay) i], arabic: true) ?? '';
      }
    }
    thaw.putIfAbsent(DateTime(r.at.year, r.at.month, r.at.day), () => []).add(EveningThaw(name, note, b.id));
  }

  final soak = <DateTime, List<String>>{};
  final prepRepo = PrepRepository(db);
  final cache = <DateTime, PrepList>{};
  for (var i = 0; i <= reminderNightsAhead; i++) {
    final night = DateTime(now.year, now.month, now.day + i);
    final notes = await prepRepo.soakNotesForNight(night, cache: cache);
    if (notes.isEmpty) continue;
    soak[night] = [for (final x in notes) arabic && (x.nameAr ?? '').isNotEmpty ? x.nameAr! : x.name];
  }

  return planEveningReminders(
    thaw: thaw,
    pack: await breakfastStepsByNight(db, now: now, arabic: arabic),
    soak: soak,
    now: now,
    arabic: arabic,
  );
}

final _boiledEggStep = RegExp(r'boiled egg|بيض مسلوق', caseSensitive: false);

/// Night-before breakfast lines per evening, with the same filters as Today's NightBeforeCard: skipped
/// breakfasts say nothing, freezer steps need something really in the freezer, and "peel the boiled
/// eggs" needs eggs that were boiled.
Future<Map<DateTime, List<String>>> breakfastStepsByNight(AppDatabase db, {required DateTime now, bool arabic = false}) async {
  final first = DateTime(now.year, now.month, now.day + 1);
  final end = DateTime(now.year, now.month, now.day + reminderNightsAhead + 2);
  final entries = await (db.select(db.planEntries)
        ..where((e) =>
            e.deleted.equals(false) &
            e.slot.equals('breakfast') &
            e.day.isBiggerOrEqualValue(first) &
            e.day.isSmallerThanValue(end) &
            e.dishId.isNotNull()))
      .get();
  if (entries.isEmpty) return {};
  final bags = await (db.select(db.freezerBags)..where((t) => t.deleted.equals(false))).get();
  final batches = await (db.select(db.prepBatches)..where((t) => t.deleted.equals(false))).get();
  final sessions = await (db.select(db.prepSessions)..where((t) => t.deleted.equals(false))).get();
  final out = <DateTime, List<String>>{};
  for (final e in entries) {
    if (e.status == 'skipped') continue;
    final dish = await (db.select(db.dishes)..where((x) => x.id.equals(e.dishId!) & x.deleted.equals(false))).getSingleOrNull();
    if (dish == null) continue;
    final compIds = {for (final r in decodeList(dish.componentsJson, DishComponentRef.fromJson)) r.componentId};
    final stocked = bags.any((b) => b.dishId == dish.id && b.status == 'frozen') ||
        batches.any((b) => compIds.contains(b.componentId) && b.qtyLeft > 0 && b.location == 'freezer' && b.status == 'active');
    final morning = DateTime(e.day.year, e.day.month, e.day.day);
    final from = DateTime(morning.year, morning.month, morning.day - 5);
    final eggs = boiledEggsTicked(sessions.where((s) => !s.day.isAfter(morning) && !s.day.isBefore(from)));
    final lines = [
      for (final s in nightBeforeSteps(ServiceCard.parse(dish.serviceJson).nightBefore, hasFrozenStock: stocked))
        if (eggs || !_boiledEggStep.hasMatch('${s.text} ${s.textAr ?? ''}')) s.of(arabic),
    ];
    if (lines.isEmpty) continue;
    out.putIfAbsent(DateTime(morning.year, morning.month, morning.day - 1), () => []).addAll(lines);
  }
  return out;
}
