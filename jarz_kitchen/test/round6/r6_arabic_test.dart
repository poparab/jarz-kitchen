// Round 6, R5-U9: Arabic with no English on every active dish page and bag card.
@Timeout(Duration(minutes: 10))
library;

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart' show addDays;
import 'package:jarz_kitchen/core/tag_names_ar.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_screen.dart';
import 'package:jarz_kitchen/features/library/dish_detail_screen.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';

import '../scenarios/harness.dart' show fileLoader;
import '../w3/w3_helpers.dart';

final _latin = RegExp(r'[A-Za-z]{2,}');

/// Every visible string on the screen (Text and RichText).
List<String> texts(WidgetTester t) {
  final out = <String>[];
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    final s = w.data ?? w.textSpan?.toPlainText();
    if (s != null && s.trim().isNotEmpty) out.add(s);
  }
  return out;
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  testWidgets('R5-U9: every active dish page is in Arabic with no Latin word (summary, split note, tags, groups)', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
    final dishes = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.status.equals('active') & d.deleted.equals(false))).get()))!;
    expect(dishes.length, greaterThanOrEqualTo(30));
    final bad = <String>[];
    for (final d in dishes) {
      await pumpScreen(t, db, DishDetailScreen(id: d.id), at: DateTime(2026, 12, 18, 9), arabic: true, size: const Size(420, 12000));
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 100));
      }
      for (final s in texts(t)) {
        final m = _latin.allMatches(s).map((x) => x.group(0)).toSet();
        if (m.isNotEmpty) bad.add('${d.id}: ${m.join(', ')}  <- "${s.length > 90 ? s.substring(0, 90) : s}"');
      }
      await unmountAll(t);
    }
    expect(bad, isEmpty, reason: '${bad.length} Latin words on Arabic dish pages:\n${bad.take(400).join('\n')}');
  });

  test('R5-U9: tag and cuisine names are Arabic; technical tags are hidden in Arabic and kept in English', () {
    expect(displayTags(['egyptian', 'sprint01', 'week-a', 'variant:x', 'grill'], arabic: true), ['مصري', 'مشويات']);
    expect(displayTags(['egyptian', 'sprint01'], arabic: false), ['egyptian', 'sprint01']);
    expect(traditionIn('Egyptian', arabic: true), 'مصري');
    expect(traditionIn('Egyptian', arabic: false), 'Egyptian');
    expect(traditionIn('Unheard', arabic: true), isNull);
  });

  testWidgets('R5-U9: bag cards of every active dish, a swapped shrimp bag and a swapped-in library churrasco have no Latin word in Arabic', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await t.runAsync(() => seedIfEmpty(db, loader: fileLoader));
    final dishes = (await t.runAsync(() => (db.select(db.dishes)..where((d) => d.deleted.equals(false))).get()))!;
    final byId = {for (final d in dishes) d.id: d};
    final repo = FreezerRepository(db);
    final plan = PlanRepository(db);
    final fri = DateTime(2026, 12, 18);
    await t.runAsync(() async {
      var i = 0;
      final ids = [for (final d in dishes) if (d.status == 'active' && d.mealType == 'dinner') d.id, 'dish-lib-main-093'];
      for (final id in ids) {
        final d = byId[id]!;
        final day = addDays(fri, 2 + i % 5);
        await repo.insertNew(buildBag(
            dishId: d.id,
            dishName: d.name,
            proteinType: d.proteinType,
            splitNote: d.splitNote,
            freezer: FreezerInfo.parse(d.freezerJson),
            cookDay: day,
            packedOn: fri));
        await plan.setSlot(day, 'dinner', d.id);
        i++;
      }
      // the swap: two dinners trade days, the bags follow the plan
      final a = addDays(fri, 2), b = addDays(fri, 3);
      await plan.swapDays(a, b, 'dinner');
      await repo.reconcileWithPlan(today: fri);
    });
    await pumpScreen(t, db, const FreezerScreen(), at: DateTime(2026, 12, 19, 9), arabic: true, size: const Size(420, 20000));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
    final bad = <String>[];
    for (final s in texts(t)) {
      final m = _latin.allMatches(s).map((x) => x.group(0)).toSet();
      if (m.isNotEmpty) bad.add('${m.join(', ')}  <- "${s.length > 120 ? s.substring(0, 120) : s}"');
    }
    expect(bad, isEmpty, reason: '${bad.length} Latin words on Arabic bag cards:\n${bad.take(400).join('\n')}');
    await unmountAll(t);
  });
}
