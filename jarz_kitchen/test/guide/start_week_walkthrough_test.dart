// Screenshots for the "Start here" guide (walkthrough/start_week): the first real week, chicken + seafood only.
//   Thu 17 Dec 2026 evening  plan the week Fri 18 - Thu 24 Dec, Confirm, open Shopping
//   Fri 18 Dec               the Friday prep session (timeline, Reem's lane)
//   Sat 19 / Sun 20 Dec      Today, Cook, the move-to-fridge reminder
//
//   flutter test --no-pub --tags screenshots test/guide
//
// Phone size, fixed clock, real seed, real router. PNGs land in build/walkthrough/ (shared with the other walkthroughs,
// so run them one after the other). Normal test runs skip it (`--exclude-tags screenshots`).
@Tags(['screenshots'])
@Timeout(Duration(minutes: 40))
library;

import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/track/track_repository.dart';

import '../screenshots/fonts.dart';
import '../screenshots/walk.dart';

DateTime at(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m);

final friday = DateTime(2026, 12, 18);

/// Week 1: chicken + seafood only, Fri 18 - Thu 24 Dec.
const dinners = <int, String>{
  18: 'dish-c-moroccan-chicken-chickpea',
  19: 'dish-a5', // peri-peri chicken
  20: 'dish-a3', // shish tawook
  21: 'dish-a4', // garlic-chili shrimp
  22: 'dish-b6', // tandoori chicken
  23: 'dish-c-seabass-herb-butter',
  24: 'dish-chicken-burrito-bowl',
};
const breakfasts = ['dish-bf-hummus-shawarma', 'dish-bf-chicken-halloumi-box', 'dish-bf-halloumi-sogo'];

Future<void> main() async {
  late LoadedFonts fonts;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('ar');
    fonts = await loadWalkthroughFonts();
    if (!fonts.roboto || !fonts.icons) {
      throw StateError('Roboto / MaterialIcons not found (${fonts.notes.join('; ')}). Run `flutter precache --universal`.');
    }
  });

  testWidgets('start-week guide screenshots', (t) async {
    final clock = Stopwatch()..start();
    final k = Walk(t, fonts);
    await k.boot(at(17, 19));
    await sceneThursday(k);
    await sceneFriday(k);
    await sceneSaturday(k);
    await sceneSunday(k);
    await sceneArabic(k);
    k.writeManifest(clock.elapsed);
    final failed = k.results.where((r) => r.status == 'failed').toList();
    stdout.writeln('START-WEEK: ${k.results.where((r) => r.status == 'ok').length} shots, ${failed.length} failed');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 10));
    expect(failed, isEmpty, reason: failed.map((r) => '${r.stem} (${r.note})').join('; '));
  });
}

Future<void> setLang(Walk k, String lang) => k.act(() => setSetting(k.db, 'app.language', lang));

PrepRepository prepRepo(Walk k) => PrepRepository(k.db, clock: () => k.clock.t);

Future<void> tickAll(Walk k, String kind) => k.act(() async {
      final repo = prepRepo(k);
      final mi = await repo.midweekIndex();
      final row = (await repo.sessionFor(sessionDayOf(friday, kind, mi), kind))!;
      for (final t in countedTasks(decodeList(row.timelineJson, ScheduledTask.fromJson))) {
        await repo.setDone(row, t.key, true);
      }
    });

/// Prints the generated shopping list per shop (the guide quotes it) into build/walkthrough/shopping.txt.
Future<void> dumpShopping(Walk k) => k.act(() async {
      final rows = await (k.db.select(k.db.shoppingItems)
            ..where((t) => t.deleted.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.shop), (t) => OrderingTerm.asc(t.name)]))
          .get();
      final b = StringBuffer();
      String? shop;
      for (final r in rows) {
        if (r.shop != shop) {
          shop = r.shop;
          b.writeln('== $shop (${rows.where((x) => x.shop == shop).length})');
        }
        b.writeln('${r.name} | ${r.qty ?? ''} ${r.unit ?? ''} | ${r.priceEgp ?? ''} | ${r.note ?? ''}');
      }
      File('build/walkthrough/shopping.txt').writeAsStringSync(b.toString());
    });

Future<void> dumpPrep(Walk k) => k.act(() async {
      final repo = prepRepo(k);
      final mi = await repo.midweekIndex();
      final b = StringBuffer();
      for (final kind in sessionKinds) {
        final row = await repo.sessionFor(sessionDayOf(friday, kind, mi), kind);
        if (row == null) continue;
        b.writeln('== $kind ${row.day}');
        for (final t in decodeList(row.timelineJson, ScheduledTask.fromJson)) {
          b.writeln('${t.toJson()}');
        }
      }
      File('build/walkthrough/prep.txt').writeAsStringSync(b.toString());
    });

// ------------------------------------------------------------------------------------------ Thu 17 Dec: plan + confirm + shop
Future<void> sceneThursday(Walk k) async {
  await k.act(() => setDevicePerson(k.db, 'him'));
  await k.go('/plan');
  await k.step('g01-plan-empty', () async {});
  await k.go('/plan/week?week=2026-12-18');
  final swipe = k.container.read(swipeControllerProvider.notifier);
  await k.act(() => swipe.open(friday, seed: 11));
  await k.step('g02-swipe-dinner-card', () async {});
  await k.act(() async {
    swipe.autoFillAll();
    for (final e in dinners.entries.where((e) => e.key != 22)) {
      swipe.replaceDinner(DateTime(2026, 12, e.key), e.value); // Tue 22 is picked by hand below
    }
    final s = k.container.read(swipeControllerProvider);
    // ignore: invalid_use_of_protected_member
    swipe.state = s.copy(breakfasts: {
      for (var d = 18; d <= 24; d++) DateTime(2026, 12, d): breakfasts[(d - 18) % 3],
    });
  });
  await k.step('g03-review-week', () async {
    await k.scrollTop();
  }, expect: ['Confirm week']);
  await k.step('g04-review-days', () async {
    await k.scrollBy(260);
  });
  // swap one dinner through the picker (the way he would change his mind)
  await k.step('g05-replace-picker', () async {
    await k.scrollTop();
    await k.tapTooltipNear('Tuesday 22 Dec', 'Replace this dinner');
  }, expect: ['Any dish']);
  await k.step('g06-picked-dish', () async {
    await k.typeInSheet('Tandoori chicken with mint');
    await k.tapRowInSheet('Tandoori chicken with mint');
    await k.scrollTop();
  }, expectNot: ['Any dish']);
  await k.step('g07-confirmed', () async {
    await k.tapText('Confirm week');
    await k.act(() async {
      // the swipe deck picks breakfasts at random and may add snacks: pin the household's own
      final plan = PlanRepository(k.db);
      for (var d = 18; d <= 24; d++) {
        await plan.setSlot(DateTime(2026, 12, d), 'breakfast', breakfasts[(d - 18) % 3]);
        await plan.setSlot(DateTime(2026, 12, d), 'snack', null);
        await plan.setSlot(DateTime(2026, 12, d), 'lunch', null);
      }
      await ShopRepository(k.db).regenerate(friday);
    });
    await k.go('/plan');
    if (k.hasExact('Update')) await k.tapText('Update');
    await k.scrollTop();
  }, expect: ['Confirmed']);
  await dumpShopping(k);
  await k.go('/shop');
  await k.step('g08-shopping-first-tab', () async {});
  await k.step('g09-shopping-chicken', () async {
    if (k.has('Chicken (')) await k.tapContaining('Chicken (');
  });
  await k.step('g10-shopping-fish', () async {
    await k.tapContaining('Fish (');
  });
  await k.step('g11-shopping-grocery', () async {
    await k.tapContaining('Grocery (');
  });
}

// ------------------------------------------------------------------------------------------ Fri 18 Dec: the prep session
Future<void> sceneFriday(Walk k) async {
  await k.setNow(at(18, 17));
  await k.act(() async {
    for (final kind in sessionKinds) {
      await prepRepo(k).buildAndSave(weekStart: friday, kind: kind, reminders: false, now: at(18, 17));
    }
  });
  await dumpPrep(k);
  await k.go('/prep?week=2026-12-18');
  await k.step('g12-prep-friday-list', () async {}, expect: ['Next up']);
  await k.step('g13-prep-friday-tasks', () async {
    await k.scrollBy(420);
  });
  await k.step('g14-prep-reem-lane', () async {
    await k.reveal('Reem next up');
  });
  await k.step('g15-prep-friday-timeline', () async {
    await k.scrollTop();
    await k.tapText('Timeline');
  });
  await k.step('g16-prep-friday-timeline-2', () async {
    await k.scrollBy(500);
  });
  // Reem's phone, in Arabic, while the session is still open
  await k.act(() => setDevicePerson(k.db, 'her'));
  await setLang(k, 'ar');
  await k.go('/prep?week=2026-12-18');
  await k.step('g23-ar-prep', () async {
    await k.scrollTop();
  }, needsArabic: true);
  await setLang(k, 'en');
  await k.act(() => setDevicePerson(k.db, 'him'));
  await k.setNow(at(18, 20, 30));
  await tickAll(k, 'friday');
  await k.setNow(at(18, 21));
  await k.act(() => CookRepository(k.db).submitRatings('dish-c-moroccan-chicken-chickpea',
      {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: at(18, 21)));
}

// ------------------------------------------------------------------------------------------ Sat 19 Dec: peri-peri
Future<void> sceneSaturday(Walk k) async {
  await k.setNow(at(19, 10));
  await tickAll(k, 'saturday');
  await k.setNow(at(19, 17, 30));
  await k.go('/');
  await k.step('g17-today-dinner-card', () async {
    await k.scrollTop();
  });
  await k.step('g18-today-breakfast', () async {
    await k.scrollTop();
    await k.reveal('Breakfast');
  });
  await k.go('/cook/dish-a5');
  await k.step('g19-cook-peri-peri', () async {});
  await k.step('g20-cook-peri-peri-steps', () async {
    await k.scrollBy(500);
  });
  await k.setNow(at(19, 21));
  await k.act(() => CookRepository(k.db).submitRatings('dish-a5',
      {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: at(19, 21)));
}

// ------------------------------------------------------------------------------------------ Sun 20 Dec: fridge reminder
Future<void> sceneSunday(Walk k) async {
  await k.setNow(at(20, 17, 30));
  await k.go('/');
  await k.step('g21-today-sunday', () async {
    await k.scrollTop();
  });
  await k.step('g22-today-move-to-fridge', () async {
    await k.reveal('Move tomorrow');
  });
}

// ------------------------------------------------------------------------------------------ Reem, in Arabic
Future<void> sceneArabic(Walk k) async {
  await k.setNow(at(20, 17));
  await k.act(() => setDevicePerson(k.db, 'her'));
  await setLang(k, 'ar');
  await k.go('/');
  await k.step('g24-ar-today', () async {
    await k.scrollTop();
  }, needsArabic: true);
  await setLang(k, 'en');
}
