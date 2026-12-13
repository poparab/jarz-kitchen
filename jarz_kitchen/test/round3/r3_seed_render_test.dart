// Round 3: what the Cook "Finish" list and the Arabic cook texts really show for every dinner (the validators read the
// seed; this reads what the screen composes from it).
// Run: bash tool/check.sh test test/round3/r3_seed_render_test.dart
@Timeout(Duration(minutes: 8))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/cook/service_tab.dart' show finishBullets;
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import '../scenarios/harness.dart';

final w = World();

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('Cook Finish list: no "pull list" text, no near-duplicate bullets, Arabic bullets are Arabic', () async {
    final cook = CookRepository(w.db);
    final generic = <String>[];
    final dup = <String>[];
    final arLatin = <String>[];
    var checked = 0;
    for (final d in w.dishes.values) {
      if (d.mealType == 'snack') continue;
      final cd = await cook.load(d.id, day: DateTime(2026, 12, 21));
      if (cd == null || cd.card.isEmpty) continue;
      checked++;
      for (final ar in [false, true]) {
        // the list Cook shows (the same function the Finish section of the screen uses)
        final bullets = finishBullets(cd, arabic: ar);
        for (final b in bullets) {
          if (RegExp(r'pull list|amount in your pull|قايمة السحب').hasMatch(b)) generic.add('${d.id} ${ar ? 'AR' : 'EN'}: ${b.substring(0, b.length.clamp(0, 110))}');
          if (ar && RegExp(r'[A-Za-z]{4,}').hasMatch(b.replaceAll(RegExp(r'\(.*?\)'), ''))) arLatin.add('${d.id}: ${b.substring(0, b.length.clamp(0, 110))}');
        }
        if (!ar) {
          for (var i = 0; i < bullets.length; i++) {
            for (var j = i + 1; j < bullets.length; j++) {
              final a = bullets[i].toLowerCase().split(RegExp(r'\W+')).where((x) => x.length > 3).toSet();
              final b = bullets[j].toLowerCase().split(RegExp(r'\W+')).where((x) => x.length > 3).toSet();
              if (a.length >= 5 && b.length >= 5 && a.intersection(b).length / (a.length < b.length ? a.length : b.length) > 0.7) {
                dup.add('${d.id}: "${bullets[i].substring(0, bullets[i].length.clamp(0, 70))}" ~ "${bullets[j].substring(0, bullets[j].length.clamp(0, 70))}"');
              }
            }
          }
        }
      }
    }
    expect(checked, greaterThan(40));
    expect(dup, isEmpty, reason: '${dup.length} near-duplicate Finish bullets:\n${dup.take(10).join('\n')}');
    expect([...generic, ...arLatin.take(10)], isEmpty, reason: 'generic/leaking bullets (${generic.length} generic, ${arLatin.length} latin):\n${[...generic.take(12), ...arLatin.take(8)].join('\n')}');
  });
}
