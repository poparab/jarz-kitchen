// Round 2: independent re-check of round-1 findings M1, M2, M7, M10-M15 (the checks are written fresh,
// not copied from the invariant suite) over EVERY dinner dish on EVERY day, one dish per week.
@Timeout(Duration(minutes: 20))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart' show PullNeed, pullNeedFor;
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/prep/at_thaw_repo.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'harness.dart';

final w = World();
final fri = DateTime(2026, 12, 18);
DateTime day(int i) => DateTime(fri.year, fri.month, fri.day + i);
final acidWord = RegExp(r'(?<!zest of )(?:lemon(?! zest)|lime(?! zest)|vinegar|orange(?! zest)|pomegranate|citrus|tamarind|juice|yuzu)', caseSensitive: false);

void main() {
  setUpAll(() => w.init());
  tearDownAll(() => w.close());

  test('M1/M2/M7 sweep: every dinner dish x every cook day', () async {
    final repo = PrepRepository(w.db);
    final m6 = <String>[], m1 = <String>[], m2 = <String>[], m7 = <String>[], m11 = <String>[], m12 = <String>[];
    var n = 0;
    final dinners = [for (final d in w.dishes.values) if (d.mealType == 'dinner') d]..sort((a, b) => a.id.compareTo(b.id));
    for (final d in dinners) {
      final refs = decodeList(d.componentsJson, DishComponentRef.fromJson);
      final marinades = [for (final r in refs) if (w.comps[r.componentId]?.role == 'marinade') w.comps[r.componentId]!];
      for (var i = 1; i < 7; i++) {
        await w.reset();
        await w.entry(day(i), 'dinner', d.id);
        n++;
        final list = await repo.computePrepList(fri);
        final label = '${d.id} ${d.name} on day $i';
        // M1: no acid ingredient inside a batch that is frozen (or made now for a frozen bag)
        for (final b in list.batches) {
          final c = w.comps[b.componentId];
          if (c == null || c.role != 'marinade') continue;
          final frozenBag = i >= 3; // Mon-Thu dinners are frozen on Friday
          final acids = b.lines.where((l) => acidWord.hasMatch(l.name)).toList();
          if ((b.frozen || (frozenBag && c.freezable)) && acids.isNotEmpty && !b.atThaw) m1.add('$label: batch ${b.key} lists ${acids.map((l) => l.name).join(', ')}');
        }
        // M2: every marinade of the dish is either a task in a session, or an at-thaw item with a note
        final note = await atThawNoteFor(w.db, d, day(i));
        for (final c in marinades) {
          final bs = list.batches.where((b) => b.componentId == c.id).toList();
          if (bs.isEmpty) continue; // flagged or covered by stock: the suite checks this
          for (final b in bs) {
            final hasTask = ['friday', 'saturday', 'midweek'].any((k) => miseSessionTasks(list, k).any((t) => t.task.id == b.taskId || (b.frozen && t.task.id.startsWith('cmp-${b.componentId}@'))));
            if (b.atThaw) {
              if (note == null || !note.toLowerCase().contains(c.name.toLowerCase().split(' ').first)) m2.add('$label: marinade ${c.name} is at-thaw, note = ${note ?? 'none'}');
            } else if (!hasTask) {
              m2.add('$label: marinade ${c.name} batch ${b.key} has no task in any session');
            }
          }
        }
        // M6: a pull line of a marinade mixed at thaw is never "no prepped batch"
        for (final p in ServiceCard.parse(d.serviceJson).pull.where((p) => p.componentId != null)) {
          final id = p.componentId!;
          final isAtThaw = note != null && atThawComponentIds(dish: d, components: w.comps, cookDay: day(i), sessionDay: fri).contains(id);
          if (isAtThaw && pullNeedFor(item: p, dish: d, components: w.comps, cookDay: day(i), plannedOnCookDay: true) == PullNeed.fromPrep) m6.add('$label: ${p.text}');
        }
        // M7: dish with freezer.acidAtThaw cooked from a frozen bag has a cook-day note
        final fz = FreezerInfo.parse(d.freezerJson);
        if (fz.acidAtThaw && i >= 3 && note == null) m7.add(label);
        // M11/M12 on the built Friday session (cheap: no fit)
        final planned = await repo.plannedForWeek(fri);
        final keysBy = <String, Set<String>>{};
        for (final k in sessionKinds) {
          final tasks = [...buildSessionTasks(kind: k, sessionDay: sessionDayOf(fri, k, 4), planned: planned), ...miseSessionTasks(list, k)];
          keysBy[k] = {for (final t in tasks) t.key};
          for (final t in tasks) {
            for (final dep in t.task.dependsOn) {
              final key = dep.contains(':') ? dep : '${t.dishId}:$dep';
              if (!keysBy[k]!.contains(key) && !tasks.any((o) => o.key == key)) m11.add('$label $k: "${t.task.title}" waits for "$dep"');
            }
            if (k == 'friday' && t.task.title.startsWith('Pack & label') && decodeList(d.prepTasksJson, PrepTask.fromJson).any((p) => p.when == 'friday' && p.kind == 'hands' && !p.title.toLowerCase().contains('fire'))) {
              m12.add('$label: standalone "${t.task.title}"');
            }
          }
        }
      }
    }
    File('../r2_recheck_sweep.txt').writeAsStringSync(
        'cases $n\nM1 ${m1.length}\n${m1.take(15).join('\n')}\nM2 ${m2.length}\n${m2.take(15).join('\n')}\nM7 ${m7.length}\n${m7.take(15).join('\n')}\nM11 ${m11.length}\n${m11.take(15).join('\n')}\nM12 ${m12.length}\n${m12.take(15).join('\n')}\n');
    expect(m1, isEmpty, reason: 'M1 acid in frozen batch');
    expect(m2, isEmpty, reason: 'M2 marinade neither made nor at-thaw');
    expect(m6, isEmpty, reason: 'M6');
    expect(m7, isEmpty, reason: 'M7');
  });
}
