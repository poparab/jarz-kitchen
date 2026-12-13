// Round 2 prep rules (pure): marinate windows in every session (R2-M1/S1), honest short windows, acid
// windows shorter than the thaw lead (R2-S2), split-freeze catch-up (R2-M2), top-up batches (R2-M6),
// fridge-only dinners (R2-S8), Arabic text without English words.
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/prep/at_thaw.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/session_builder.dart';
import 'package:jarz_kitchen/features/prep/scheduler.dart';
import 'package:jarz_kitchen/features/prep/session_fit.dart';

final friday = DateTime(2026, 12, 18);
DateTime at(int i) => DateTime(2026, 12, 18 + i);

const satMarinate = PrepTask(
    id: 'marinate',
    title: 'Cube the chicken and marinate (Saturday session, fridge, up to 40 h)',
    titleAr: 'قطّع الفراخ وتتبّل (جلسة السبت، لحد 40 ساعة)',
    who: 'him',
    when: 'saturday',
    minutes: 10);

const satMarinateMin = PrepTask(id: 'marinate', title: 'Marinate the chicken (fridge 12-40 h)', who: 'him', when: 'saturday', minutes: 10);

PlannedDish dish(DateTime day, {List<PrepTask> tasks = const [satMarinate], FreezerInfo freezer = const FreezerInfo(freezable: true)}) => PlannedDish(
    dishId: 'a3', name: 'Shish tawook', nameAr: 'شيش طاووق', slot: 'dinner', day: day, proteinType: 'chicken', tasks: tasks, freezer: freezer);

String titles(List<SessionTask> t) => t.map((e) => e.task.title).join('|');

void main() {
  group('R2-S1 the window guard covers a Saturday step', () {
    test('Saturday tag: Sunday dinner keeps the step on Saturday, Monday-Thursday move to Friday as portion-and-freeze', () {
      final sunSat = buildSessionTasks(kind: 'saturday', sessionDay: at(1), planned: [dish(at(2))]);
      expect(titles(sunSat), contains('up to 40 h'));
      for (final d in [3, 4, 5, 6]) {
        final sat = buildSessionTasks(kind: 'saturday', sessionDay: at(1), planned: [dish(at(d))]);
        expect(sat.where((t) => t.dishId == 'a3'), isEmpty, reason: 'day +$d: Saturday does not hold the marinate step');
        final fri = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(d))]);
        expect(titles(fri), contains('bag it flat and freeze'), reason: 'day +$d: Friday portions and freezes');
        expect(titles(fri), isNot(contains('up to 40 h')));
        expect(fri.map((e) => e.key), contains('a3:pack-${dayStamp(at(d))}'));
      }
    });

    test('pastWindow and the at-thaw decision agree for a Saturday step, whichever day the list is asked from', () {
      expect(pastWindow(satMarinate, at(2), friday), isFalse);
      expect(pastWindow(satMarinate, at(2), at(1)), isFalse);
      expect(pastWindow(satMarinate, at(3), friday), isTrue);
      expect(pastWindow(satMarinate, at(3), at(1)), isTrue);
      expect(taskSessionDay(satMarinate, friday), at(1));
      // a Friday-only rule would have said "inside the window" for Monday asked from Friday: 72 h > 40 h too, but
      // Sunday (24 h from Saturday) must stay inside
      expect(pastWindow(const PrepTask(id: 'x', title: 'Coat (up to 40 h)', when: 'day_before'), at(6), friday), isFalse);
    });

    test('a dinner sooner than the 12 h minimum says so', () {
      final sat = buildSessionTasks(kind: 'saturday', sessionDay: at(1), planned: [dish(at(1), tasks: const [satMarinateMin])]);
      final m = sat.firstWhere((t) => t.task.id == 'marinate').task;
      expect(m.title, contains('only about 9 h before dinner'));
      expect(m.title, contains('12 h'));
      expect(m.titleAr, contains('ساعة'));
      // Sunday: 33 h, inside 12-40
      final sun = buildSessionTasks(kind: 'saturday', sessionDay: at(1), planned: [dish(at(2), tasks: const [satMarinateMin])]);
      expect(sun.firstWhere((t) => t.task.id == 'marinate').task.title, isNot(contains('only about')));
    });

    test('the split step has Arabic text without English words', () {
      final fri = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(4))]);
      final ar = fri.map((e) => e.task.titleAr ?? '').join('|');
      expect(RegExp(r'[A-Za-z]{3,}').hasMatch(ar), isFalse, reason: ar);
      expect(ar, contains('شيش طاووق'));
    });
  });

  group('R2-S2 an acid window shorter than the thaw lead belongs to the cook day', () {
    test('parses the phrasings', () {
      expect(acidLeadWindow('the citrus marinade goes on 2 to 4 h before cooking')?.max, 4);
      expect(acidLeadWindow('add the lime 2–4 h before cooking')?.min, 2);
      expect(acidLeadWindow('add the lime 2-4 h before cooking')?.max, 4);
      expect(acidLeadWindow('add it up to 4 h before cooking')?.upTo, isTrue);
      final m = acidLeadWindow('add 25 g lemon juice 30 min before cooking')!;
      expect((m.minutes, m.max), (true, 30));
      expect(acidLeadWindow('Marinate the steaks 2-4 h (cook day)')?.max, 4);
      expect(acidLeadWindow('Move the bag to the fridge and add 25 g lemon juice'), isNull);
      expect(acidLeadWindow('marinate overnight'), isNull);
      expect(acidLeadText(acidLeadWindow('add 2 to 4 h before cooking')!), '2–4 h before cooking');
      expect(acidLeadText(acidLeadWindow('add 2 to 4 h before cooking')!, ar: true), 'قبل الطبخ من ساعتين لـ 4 ساعات'); // R3-A4
      expect(acidLeadText(acidLeadWindow('add 30 min before cooking')!, ar: true), 'قبل الطبخ بـ 30 دقيقة');
    });

    final marinade = MiseComponent(
      id: 'cmp-m',
      name: 'Citrus marinade',
      nameAr: 'تتبيلة حمضيات',
      role: 'marinade',
      keepsDays: 3,
      freezable: true,
      yieldQty: 69,
      yieldUnit: 'g',
      finish: const [IngredientLine(ingredientId: 'ing-lime', name: 'Lime juice', qty: 30, unit: 'g')],
    );
    final refs = [const DishComponentRef(role: 'marinade', componentId: 'cmp-m', qty: 69, unit: 'g')];

    List<AtThawItem> items(List<PrepTask> tasks, {String? note}) => atThawItemsFor(
          dishId: 'd',
          proteinType: 'beef',
          refs: refs,
          tasks: tasks,
          freezer: FreezerInfo(freezable: true, acidAtThaw: true, labelNote: note),
          components: {marinade.id: marinade},
          cookDay: at(4),
          sessionDay: friday,
          ingredientNamesAr: const {'ing-lime': 'ليمون أخضر'},
        );

    test('a stated 2-4 h window puts the acid on the cook day, with the hours in the text (EN and AR)', () {
      final i = items(const [PrepTask(id: 'thaw', title: 'Move the steaks to the fridge to thaw; the citrus goes on 2 to 4 h before cooking', when: 'at_thaw')]);
      final held = i.firstWhere((x) => x.componentId == 'cmp-m');
      expect(held.onCookDay, isTrue);
      expect(held.textEn, contains('2–4 h before cooking'));
      expect(held.textEn, contains('30 g Lime juice'));
      expect(held.textAr, contains('ساعتين'));
      expect(held.textAr, contains('ليمون أخضر'));
      expect(RegExp(r'[A-Za-z]{3,}').hasMatch(held.textAr), isFalse, reason: held.textAr);
      expect(i.where((x) => x.componentId.isEmpty).every((x) => x.onCookDay), isTrue);
    });

    test('no window in the text falls back to the night-before thaw', () {
      final i = items(const [PrepTask(id: 'thaw', title: 'Move the bag to the fridge and add 30 g lime juice', when: 'at_thaw')]);
      final held = i.firstWhere((x) => x.componentId == 'cmp-m');
      expect(held.onCookDay, isFalse);
      expect(held.textEn, startsWith('At thaw: add'));
    });

    test('a long window (12 h or more) stays an at-thaw item', () {
      final i = items(const [PrepTask(id: 'thaw', title: 'Add the lime 12-24 h before cooking', when: 'at_thaw')]);
      expect(i.firstWhere((x) => x.componentId == 'cmp-m').onCookDay, isFalse);
    });

    test('the window can come from the dish label note', () {
      final i = items(const [], note: 'citrus marinade at thaw, 30 min before cooking');
      expect(i.any((x) => x.onCookDay), isTrue);
    });
  });

  group('R2-M2 a ticked split-freeze component is not offered again', () {
    PlannedBatch batch(String key, {bool frozen = false, String session = 'friday'}) => PlannedBatch(
        key: key,
        componentId: 'cmp-x',
        name: 'Burrito filling',
        session: session,
        frozen: frozen,
        needQty: 100,
        qty: 100,
        unit: 'g',
        scale: 1,
        activeMin: 10,
        useBy: friday.add(const Duration(days: 5)),
        firstNeedDay: 2,
        lastNeedDay: 5);

    test('the freezer sibling is done when the fridge key is done', () {
      final list = PrepList([batch('cmp-x@friday'), batch('cmp-x@friday~frozen', frozen: true)], const []);
      final done = withCatchUp(list, 'saturday', [PastSession('friday', friday, doneKeys: {'component:cmp-cmp-x@friday'})]);
      expect(done.batches, isEmpty);
      final notDone = withCatchUp(list, 'saturday', [PastSession('friday', friday)]);
      expect(notDone.batches.map((b) => b.session).toSet(), {'saturday'});
      expect(notDone.batches.length, 2);
    });
  });

  group('R2-M6 top-up batch', () {
    test('the shortfall batch is a scaled copy with its own key and a "Top up" title', () {
      final b = PlannedBatch(
          key: 'cmp-v@friday',
          componentId: 'cmp-v',
          name: 'Lemon vinaigrette',
          session: 'friday',
          needQty: 92,
          qty: 100,
          unit: 'g',
          scale: 2,
          lines: const [IngredientLine(name: 'Oil', qty: 60, unit: 'g')],
          activeMin: 5,
          useBy: friday.add(const Duration(days: 5)),
          firstNeedDay: 1,
          lastNeedDay: 5);
      final t = b.topUp(50, session: 'saturday', shelf: 5);
      expect(t.isTopUp, isTrue);
      expect(t.key, 'cmp-v@friday$topUpSuffix');
      expect(t.qty, 50);
      expect(t.lines.single.qty, 30);
      expect(t.storedShelfDays, 5);
      final task = miseSessionTasks(PrepList([t], const []), 'saturday').first.task;
      expect(task.title, startsWith('Top up Lemon vinaigrette'));
      expect(task.titleAr, startsWith('كمّل'));
    });
  });

  group('R2-S8 a fridge-only dinner planned beyond its life', () {
    const fridgeOnly = FreezerInfo(freezable: false, keepsDaysFridge: 2);
    test('the pack step carries a clear warning (Monday), none for Sunday', () {
      final mon = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(3), tasks: const [], freezer: fridgeOnly)]);
      final pack = mon.firstWhere((t) => t.key.contains(':pack-'));
      expect(pack.task.title, contains('not for the freezer'));
      expect(pack.task.titleAr, contains('مش للفريزر'));
      final sun = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(2), tasks: const [], freezer: fridgeOnly)]);
      expect(sun.firstWhere((t) => t.key.contains(':pack-')).task.title, isNot(contains('not for the freezer')));
      final freezable = buildSessionTasks(kind: 'friday', sessionDay: friday, planned: [dish(at(3), tasks: const [])]);
      expect(freezable.firstWhere((t) => t.key.contains(':pack-')).task.title, isNot(contains('not for the freezer')));
    });
  });
}
