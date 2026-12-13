// C29: a double tap on a prep sheet's row pops the sheet once, not the screen under it too.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/prep/midweek_day_picker.dart';

import '../w3/w3_helpers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  quietDrift();

  testWidgets('mid-week day picker: two quick taps pop the sheet once', (t) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await pumpScreen(
        t,
        db,
        Builder(
            builder: (c) => Scaffold(
                body: Center(
                    child: TextButton(
                        onPressed: () => Navigator.push(
                            c,
                            MaterialPageRoute<void>(
                                builder: (_) => Consumer(
                                    builder: (c2, ref, _) =>
                                        Scaffold(body: Center(child: TextButton(onPressed: () => showMidweekDayPicker(c2, ref), child: const Text('open')))))),
                        ),
                        child: const Text('go'))))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final row = find.text('Tuesday');
    expect(row, findsOneWidget);
    // Two taps delivered before the next frame (a double tap): call the handler twice.
    final tile = t.widget<ListTile>(find.ancestor(of: row, matching: find.byType(ListTile)));
    tile.onTap!();
    tile.onTap!();
    await t.pumpAndSettle();
    expect(find.text('open'), findsOneWidget, reason: 'the page under the sheet is still there');
    expect(find.text('go'), findsNothing);
    await unmountAll(t);
    await db.close();
  });
}
