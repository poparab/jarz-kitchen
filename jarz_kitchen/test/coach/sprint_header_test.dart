// R3-U8: Today counts from the running sprint; a current sprint's review has no "Start next sprint".
import 'package:drift/native.dart';
import 'package:flutter/material.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/coach/sprint_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();
  final s01 = Sprint(id: 's01', name: 'Sprint 01', start: DateTime(2026, 9, 15), end: DateTime(2026, 12, 15));
  final s02 = Sprint(id: 's02', name: 'Sprint 02', start: DateTime(2026, 12, 16), end: DateTime(2027, 3, 16));

  test('sprintProgress: week and day inside the running sprint', () {
    final p = sprintProgress([s01, s02], DateTime(2026, 12, 23))!;
    expect((p.sprint.id, p.week, p.day), ('s02', 2, 8));
    expect(p.days, 91);
    expect(sprintProgress([s01, s02], DateTime(2026, 12, 16))!.day, 1);
    expect(sprintProgress([s01], DateTime(2027, 1, 20)), isNull);
  });

  testWidgets('a running sprint\'s review offers no "Start next sprint"; an ended one does', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final now = today();
    final running = Sprint(id: 's09', name: 'Sprint 09', start: addDays(now, -10), end: addDays(now, 80));
    await setSetting(db, sprintListKey, encodeSprintList([running]));
    await pumpScreen(t, db, const SprintReviewScreen(id: 's09'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Sprint 09'), findsWidgets);
    expect(find.text('Start next sprint'), findsNothing);
    await unmountAll(t);
    final ended = Sprint(id: 's09', name: 'Sprint 09', start: addDays(now, -100), end: addDays(now, -10));
    await setSetting(db, sprintListKey, encodeSprintList([ended]));
    await pumpScreen(t, db, const SprintReviewScreen(id: 's09'), size: const Size(400, 2400));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Start next sprint'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });
}
