// Round 5: soak jobs and reminder ids, plan-fingerprint swap-back, derived service cards on a real planned week.
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_reminders.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';

import '../scenarios/harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);
final out = StringBuffer();

void main() {
  setUpAll(() => w.init(clock: DateTime(2026, 12, 17, 18)));
  tearDownAll(() async {
    File('${Directory.systemTemp.path}/r5_out_misc.txt').writeAsStringSync(out.toString());
    await w.close();
  });

  test('reminder id ranges do not overlap', () {
    final ranges = <String, (int, int)>{
      'weigh': (1000, 1000),
      'rate': (1100, 1199),
      'thaw': (thawReminderFirstId, thawReminderLastId),
      'marinade': (marinadeFirstId, marinadeLastId),
      'prep': (prepStartFirstId, prepStartLastId),
      'training': (1500, 1599),
      'timers': (1600, 1699),
      'plan': (1700, 1799),
      'breakfast': (breakfastReminderFirstId, breakfastReminderLastId),
      'soak': (soakFirstId, soakLastId),
    };
    final names = ranges.keys.toList();
    for (var i = 0; i < names.length; i++) {
      for (var j = i + 1; j < names.length; j++) {
        final a = ranges[names[i]]!, b = ranges[names[j]]!;
        expect(a.$2 < b.$1 || b.$2 < a.$1, isTrue, reason: '${names[i]} overlaps ${names[j]}');
      }
    }
  });

  test('ta\'meya promoted: soak job, reminder, texts', () async {
    await w.reset();
    await setSetting(w.db, midweekDaySettingKey, '${DateTime.tuesday}');
    await w.db.customStatement("UPDATE dishes SET status = 'active' WHERE id = 'dish-bf-taameya'");
    await w.autoWeek(fri, 5, midweek: DateTime.tuesday, today: DateTime(2026, 12, 17, 18));
    await w.entry(day(2), 'breakfast', 'dish-bf-taameya');
    final repo = PrepRepository(w.db, clock: () => day(-1));
    final list = await repo.computePrepList(fri);
    final tm = list.batches.where((b) => b.componentId == 'cmp-taameya-mix').toList();
    out.writeln('taameya batches: ${tm.map((b) => '${b.session} soakMin=${b.soakMin} passive=${b.passiveMin} qty=${b.qty}${b.unit} lines=${b.lines.map((l) => '${l.name} ${l.qty}${l.unit} [${l.note}]').join('; ')}').join(' | ')}');
    for (final night in [day(-1), day(0), day(3)]) {
      final notes = await repo.soakNotesForNight(night);
      out.writeln('soak night ${night.month}-${night.day}: ${notes.map((n) => '${n.name} / ${n.nameAr}').toList()}');
    }
    final notes = await repo.soakNotesForNight(day(-1));
    if (tm.isNotEmpty) {
      expect(notes, isNotEmpty, reason: 'ta\'meya batch exists but there is no soak job');
      for (final n in notes) {
        expect(RegExp(r'[A-Za-z]{3,}').hasMatch((n.nameAr ?? '').replaceAll(RegExp(r'\b(g)\b'), '')), isFalse, reason: 'English in Arabic soak text: ${n.nameAr}');
      }
    }
    final rem = planSoakReminders({day(-1): [for (final n in notes) n.name]}, DateTime(2026, 12, 17, 10));
    out.writeln('reminders: ${rem.map((r) => '${r.id} ${r.at} ${r.body}').toList()}');
    // second soak the same night: ids stay inside the range
    final many = planSoakReminders({for (var i = 0; i < 40; i++) day(i): ['x']}, DateTime(2026, 12, 1));
    expect(many.every((r) => r.id >= soakFirstId && r.id <= soakLastId), isTrue);
  });

  test('swap a dinner and swap it back: no "Plan changed" chip', () async {
    await w.reset();
    await setSetting(w.db, midweekDaySettingKey, '${DateTime.tuesday}');
    await w.autoWeek(fri, 7, midweek: DateTime.tuesday, today: DateTime(2026, 12, 17, 18));
    await SwipeRepository(w.db).confirmCurrent(fri, reminders: false);
    final repo = PrepRepository(w.db, clock: () => day(-1));
    final s = await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false, now: day(-1));
    final before = await repo.planFingerprint(fri);
    final wed = (await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner') & t.day.equals(day(5)))).get()).single;
    final cur = w.dishes[wed.dishId]!;
    final used = {for (final e in await (w.db.select(w.db.planEntries)..where((t) => t.deleted.equals(false) & t.slot.equals('dinner'))).get()) e.dishId};
    final other = w.dishes.values.firstWhere((x) => x.mealType == 'dinner' && x.status == 'active' && x.proteinType == cur.proteinType && !used.contains(x.id));
    await PlanRepository(w.db).setSlot(day(5), 'dinner', other.id);
    expect(await repo.planFingerprint(fri), isNot(before));
    await PlanRepository(w.db).setSlot(day(5), 'dinner', cur.id);
    expect(await repo.planFingerprint(fri), before, reason: 'swap and swap back leaves the plan identical but the fingerprint differs');
    expect(s.row.id, isNotEmpty);
  });
}
