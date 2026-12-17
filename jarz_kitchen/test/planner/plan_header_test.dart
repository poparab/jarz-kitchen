// R2-U12: the Plan header calls a week that has not started yet "next week".
import 'package:flutter/material.dart' show Size;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/planner_screen.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  testWidgets('Wednesday 23 Dec: this week says (this week), the week of 25 Dec says (next week)', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final c = await pumpScreen(t, db, const PlannerScreen(), at: DateTime(2026, 12, 23, 12), size: const Size(500, 2000));
    expect(find.textContaining('(this week)'), findsOneWidget);
    expect(find.textContaining('(next week)'), findsNothing);
    c.read(planWeekProvider.notifier).shift(1);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('(next week)'), findsOneWidget);
    expect(find.textContaining('(this week)'), findsNothing);
    expect(find.byTooltip('Back to this week'), findsOneWidget);
    await unmountAll(t);
    await db.close();
  });
}
