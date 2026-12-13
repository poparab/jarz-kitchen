// R7-U4: every bag note a seeded dish can produce has an Arabic version (no English left in the Arabic bag card).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';

import '../scenarios/harness.dart';

void main() {
  late World w;
  setUpAll(() async {
    w = World();
    await w.init();
  });
  tearDownAll(() => w.close());

  test('every dish: the bag note it gets (storage note or at-thaw items) has an Arabic version without English words', () async {
    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(w.db)]);
    addTearDown(c.dispose);
    final cook = DateTime(2026, 12, 16);
    final bad = <String>[];
    var n = 0;
    for (final d in w.dishes.values) {
      if (d.mealType != 'dinner' || !(d.source == 'sprint01' || d.source == 'scout')) continue;
      final fz = FreezerInfo.parse(d.freezerJson);
      final items = await atThawItemsForDish(w.db, d, cook);
      final note = atThawItemsNote([for (final i in items) if (!i.onCookDay) i]) ?? atThawNote(fz, cookDay: cook);
      if (note == null || note.isEmpty) continue;
      final bag = FreezerBag(id: 'b-${d.id}', updatedAt: cook, deleted: false, label: 'x', packedOn: DateTime(2026, 12, 11), dishId: d.id, protein: d.proteinType, cookDay: cook, atThaw: note, location: 'freezer', status: 'frozen', emergencyBuffer: false);
      final ar = await c.read(bagArabicProvider(bag).future);
      n++;
      final text = ar.note;
      final latin = text == null ? <String>[] : RegExp(r'[A-Za-z]{3,}').allMatches(text.replaceAll(RegExp(r'\b(g|ml|kg|min|TTC|C)\b'), '')).map((m) => m.group(0)!).toList();
      if (text == null || latin.isNotEmpty) bad.add('${d.id}: "$note" -> ${text ?? 'NO ARABIC'}');
    }
    File('${Directory.systemTemp.path}/r7_ar_notes.txt').writeAsStringSync(bad.join('\n'));
    expect(n, greaterThan(20));
    expect(bad, isEmpty, reason: '${bad.length} of $n: ${bad.take(8).join('\n')}');
  });
}
