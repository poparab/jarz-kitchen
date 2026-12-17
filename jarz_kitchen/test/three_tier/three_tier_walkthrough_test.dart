// Screenshots for the three-tier Commissary-to-Line user guide (walkthrough/three_tier). One fake month:
//   Fri 1 Jan 2027   the monthly commissary session (waves planned, bags packed flat into the freezer)
//   Thu 7 Jan        swipe + Confirm of the week Fri 8 - Thu 14 Jan (every dinner is a stocked bag)
//   Fri 8 Jan        freshness session; Sat 9 Jan thaw wave; Sat/Sun cook mode; Library
//
//   flutter test --no-pub --tags screenshots test/three_tier
//
// Phone size, fixed clock, real seed, real router. PNGs land in build/walkthrough/ (the same folder as the main
// walkthrough, so run the two one after the other, never together). Normal test runs skip it (`--exclude-tags screenshots`).
@Tags(['screenshots'])
@Timeout(Duration(minutes: 40))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/features/commissary/commissary_logic.dart';
import 'package:jarz_kitchen/features/commissary/commissary_repository.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/track/track_repository.dart';
import 'package:jarz_kitchen/core/models/models.dart';

import '../screenshots/fonts.dart';
import '../screenshots/walk.dart';

DateTime at(int day, int h, [int m = 0]) => DateTime(2027, 1, day, h, m);

final week = DateTime(2027, 1, 8); // Friday: the first stocked week runs Fri 8 - Thu 14 Jan

/// The week's dinners (all stocked bags), Fri 8 Jan to Thu 14 Jan.
const dinners = <int, String>{
  8: 'dish-a5', // peri-peri chicken
  9: 'dish-c-short-ribs', // braise
  10: 'dish-c-seabass-herb-butter', // thaw the night before
  11: 'dish-a3', // shish tawook
  12: 'dish-a6', // Adana kebab
  13: 'dish-a4', // garlic-chili shrimp
  14: 'dish-c-moroccan-chicken-chickpea', // braise
};

/// What the monthly session makes: dish id -> bags (12 chicken, 8 red meat, 4 fish, 4 shrimp / seafood soup).
const monthBags = <CommissaryWave, Map<String, int>>{
  CommissaryWave.braise: {'dish-c-short-ribs': 3, 'dish-c-moroccan-chicken-chickpea': 2, 'dish-c-harissa-lamb-shanks': 1},
  CommissaryWave.redMeat: {'dish-a6': 2, 'dish-a2': 2},
  CommissaryWave.chicken: {'dish-a5': 4, 'dish-a3': 3},
  CommissaryWave.seafood: {'dish-c-seabass-herb-butter': 2, 'dish-c-sole-shatta-lime': 1, 'dish-a4': 3},
};
const monthComponents = <String, int>{
  'cmp-shakshuka-base': 1,
  'cmp-garlic-herb-butter-coins': 1,
  'cmp-harissa-paprika-butter-coins': 1,
};

Future<void> main() async {
  late LoadedFonts fonts;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('ar');
    fonts = await loadWalkthroughFonts();
    for (final n in fonts.notes) {
      stdout.writeln('FONTS: $n');
    }
    if (!fonts.roboto || !fonts.icons) {
      throw StateError('Roboto / MaterialIcons not found (${fonts.notes.join('; ')}). Run `flutter precache --universal`.');
    }
  });

  testWidgets('three-tier walkthrough screenshots', (t) async {
    final clock = Stopwatch()..start();
    final k = Walk(t, fonts);
    await k.boot(at(1, 8));
    await sceneMonthly(k);
    await sceneThursday(k);
    await sceneFriday(k);
    await sceneSaturday(k);
    await sceneSunday(k);
    await sceneLibrary(k);
    k.writeManifest(clock.elapsed);
    final failed = k.results.where((r) => r.status == 'failed').toList();
    stdout.writeln('THREE-TIER: ${k.results.where((r) => r.status == 'ok').length} shots, ${failed.length} failed, ${clock.elapsed.inSeconds}s');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 10));
    expect(failed, isEmpty, reason: 'steps that could not be reproduced: ${failed.map((r) => '${r.stem} (${r.note})').join('; ')}');
  });
}

Future<void> setLang(Walk k, String lang) => k.act(() => setSetting(k.db, 'app.language', lang));

Future<void> saveSelections(Walk k) => k.act(() async {
      final repo = CommissaryRepository(k.db);
      for (final e in monthBags.entries) {
        await repo.saveWaveSelection(e.key, WaveSelection(dishes: e.value));
      }
      await repo.saveWaveSelection(CommissaryWave.basesAndButters, const WaveSelection(components: monthComponents));
    });

Future<void> clearSelections(Walk k) => k.act(() async {
      final repo = CommissaryRepository(k.db);
      for (final w in CommissaryWave.values) {
        await repo.saveWaveSelection(w, const WaveSelection());
      }
    });

/// Packs every bag of the month (except [skip] bags of the dishes already packed through the screen).
Future<void> packMonth(Walk k, {Map<String, int> already = const {}}) => k.act(() async {
      final repo = CommissaryRepository(k.db);
      for (final e in monthBags.values.expand((m) => m.entries)) {
        final n = e.value - (already[e.key] ?? 0);
        for (var i = 0; i < n; i++) {
          await repo.packDishBag(k.w.dishes[e.key]!, packedOn: k.clock.t);
        }
      }
      for (final e in monthComponents.entries) {
        await repo.packComponentBatch(k.w.compRows[e.key]!, batches: e.value, madeOn: k.clock.t);
      }
    });

// ------------------------------------------------------------------------------------------ helpers
/// The Commissary screen's dish card needs about 440 logical pixels (its stepper + "Pack 1 bag to freezer" row overflows at
/// 390): that screen is captured on a wider phone. See the bug list in the guide report.
Future<void> wide(Walk k, bool on) async {
  k.t.view.physicalSize = Size(on ? 440 * phoneDpr : phoneLogical.width * phoneDpr, 880 * phoneDpr);
  await k.settle();
}

/// Taps "Pack 1 bag to freezer" on the dish card whose title contains [name].
Future<void> packOnCard(Walk k, String name) async {
  final card = find.ancestor(of: find.textContaining(name), matching: find.byType(Card)).first;
  final btn = find.descendant(of: card, matching: find.text('Pack 1 bag to freezer'));
  await k.t.ensureVisible(btn);
  await k.t.pump(const Duration(milliseconds: 100));
  await k.t.tap(btn, warnIfMissed: false);
  await k.settle();
}

/// What the household does each evening from 17:00: taps "Move them to the fridge" on the Today thaw card.
Future<void> thawWave(Walk k, DateTime day, {Set<String> cooked = const {}}) => k.act(() async {
      final repo = FreezerRepository(k.db);
      final plan = planThawWave(await repo.all(), day, cookedDishIds: cooked);
      await repo.moveWaveToFridge([for (final b in plan.moveNow) b.id], now: day);
    });

// ------------------------------------------------------------------------------------------ Fri 1 Jan: the monthly session
Future<void> sceneMonthly(Walk k) async {
  await k.act(() => setDevicePerson(k.db, 'him'));
  await k.go('/kitchen');
  await k.step('t01-hub-nudge', () async {}, expect: ['0 dinners stocked', 'Run the monthly commissary']);
  await saveSelections(k);
  await wide(k, true);
  await k.go('/commissary');
  await k.step('t02-commissary-month-card', () async {}, expect: ['Month plan', 'Session ~']);
  await k.step('t03-commissary-braises', () async {
    await k.tapText('Braises');
    await k.scrollBy(330);
  }, expect: ['Slow-braised beef short ribs']);
  await k.step('t04-commissary-chicken', () async {
    await k.scrollTop();
    await k.tapText('Chicken');
    await k.scrollBy(330);
  });
  await k.step('t05-commissary-bases-butters', () async {
    await k.scrollTop();
    await k.tapText('Bases & Butters');
    await k.reveal('Shakshuka tomato base');
  });
  // pack the first bag through the screen, the rest as the household would (same repository call)
  await k.step('t06-commissary-pack-one-bag', () async {
    await k.scrollTop();
    await k.tapText('Braises');
    await k.scrollBy(330);
    await packOnCard(k, 'Slow-braised beef short ribs');
  }, expect: ['Packed 1 bag of Slow-braised']);
  await packMonth(k, already: const {'dish-c-short-ribs': 1});
  await clearSelections(k);
  await k.go('/commissary');
  await k.step('t07-commissary-after-packing', () async {}, expect: ['Month plan']);
  await setLang(k, 'ar');
  await k.step('t07b-ar-commissary', () async {}, needsArabic: true);
  await setLang(k, 'en');
  await wide(k, false);
  await k.go('/freezer');
  await k.step('t08-freezer-after-month', () async {});
}

// ------------------------------------------------------------------------------------------ Thu 7 Jan: swipe + Confirm
Future<void> sceneThursday(Walk k) async {
  await k.setNow(at(7, 16));
  await k.go('/kitchen');
  await k.step('t09-hub-stocked', () async {}, expect: ['dinners stocked']);
  await k.go('/plan/week?week=2027-01-08');
  // a seed whose first card is a dish that is in the freezer (the deck does not look at the freezer itself)
  final stockedIds = {for (final m in monthBags.values) ...m.keys};
  final swipe = k.container.read(swipeControllerProvider.notifier);
  for (var seed = 1; seed < 60; seed++) {
    await k.act(() => swipe.open(week, seed: seed));
    final first = k.container.read(swipeControllerProvider).deck?.currentCard;
    if (first != null && stockedIds.contains(first.id)) {
      stdout.writeln('SWIPE seed $seed first card ${first.name}');
      break;
    }
  }
  await k.step('t10-swipe-dinner-card', () async {});
  await k.act(() async {
    swipe.autoFillAll();
    for (final e in dinners.entries) {
      swipe.replaceDinner(DateTime(2027, 1, e.key), e.value);
    }
    // light breakfasts (salad kit, pickles, boiled eggs): a stocked week is a freshness week
    final s = k.container.read(swipeControllerProvider);
    // ignore: invalid_use_of_protected_member
    swipe.state = s.copy(breakfasts: {
      for (var d = 8; d <= 14; d++) DateTime(2027, 1, d): d.isEven ? 'dish-bf-halloumi-sogo' : 'dish-bf-quraish-spiced-beef',
    });
  });
  await k.step('t11-review-week', () async {
    await k.scrollTop();
  }, expect: ['Confirm week']);
  await k.step('t12-review-days', () async {
    await k.scrollBy(240);
  });
  await k.step('t13-confirmed', () async {
    await k.scrollTop();
    await k.tapText('Confirm week');
    await k.go('/plan');
    if (k.hasExact('Update')) await k.tapText('Update');
    await k.scrollTop();
  });
  await k.go('/shop');
  await k.step('t14-shopping-stocked', () async {});
  await k.step('t15-shopping-butcher', () async {
    if (k.hasExact('Butcher')) await k.tapText('Butcher');
  });
  await k.step('t16-shopping-grocery', () async {
    await k.tapContaining('Grocery (');
  });
  // Thursday evening: the first thaw wave (Fri chicken, Sat braise)
  await k.setNow(at(7, 17, 30));
  await thawWave(k, DateTime(2027, 1, 7));
}

// ------------------------------------------------------------------------------------------ Fri 8 Jan: freshness session
Future<void> sceneFriday(Walk k) async {
  await k.setNow(at(8, 16, 30));
  await k.go('/prep?week=2027-01-08');
  await k.step('t17-prep-friday-freshness', () async {}, expect: ['Next up']);
  await k.step('t18-prep-friday-tasks', () async {
    await k.scrollBy(420);
  });
  await k.step('t19-prep-friday-timeline', () async {
    await k.scrollTop();
    await k.tapText('Timeline');
  });
  await k.step('t19b-prep-friday-timeline-2', () async {
    await k.reveal('Thaw wave');
  });
  await k.go('/');
  await k.go('/prep?week=2027-01-08');
  await k.step('t21-prep-tuesday-freshness', () async {
    await k.tapContaining('Mid ');
  });
  await k.go('/');
  await k.go('/prep?week=2027-01-08');
  await setLang(k, 'ar');
  await k.step('t20-ar-prep-friday', () async {}, needsArabic: true);
  await setLang(k, 'en');
  // the session is done by 18:30: everything ticked (this makes the greens kit, sauces and pickles real batches)
  await k.setNow(at(8, 18, 30));
  await tickAll(k, 'friday');
  await k.setNow(at(8, 21));
  await k.act(() async {
    await CookRepository(k.db).submitRatings('dish-a5', {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: at(8, 21));
  });
  await k.setNow(at(8, 21, 15));
  await thawWave(k, DateTime(2027, 1, 8), cooked: const {'dish-a5'});
}

/// Ticks every counted task of a session (what the household does by the end of it).
Future<void> tickAll(Walk k, String kind) => k.act(() async {
      final repo = PrepRepository(k.db, clock: () => k.clock.t);
      final mi = await repo.midweekIndex();
      final row = (await repo.sessionFor(sessionDayOf(week, kind, mi), kind))!;
      for (final t in countedTasks(decodeList(row.timelineJson, ScheduledTask.fromJson))) {
        await repo.setDone(row, t.key, true);
      }
    });

// ------------------------------------------------------------------------------------------ Sat 9 Jan: thaw wave, braise reheat
Future<void> sceneSaturday(Walk k) async {
  await k.setNow(at(9, 17, 30));
  await k.go('/freezer');
  await k.step('t22-freezer-thaw-card', () async {});
  await k.step('t23-freezer-stock-badges', () async {
    await k.scrollBy(500);
  });
  await k.go('/');
  await k.step('t24-today-thaw-wave-card', () async {
    await k.reveal('Thaw wave tonight');
  }, expect: ['Thaw wave tonight']);
  await setLang(k, 'ar');
  await k.go('/');
  await k.step('t25-ar-today-thaw-card', () async {
    await k.reveal('موجة الفك');
  }, needsArabic: true);
  await setLang(k, 'en');
  await k.go('/');
  await k.step('t26-today-braise-dinner-card', () async {
    await k.scrollTop();
    await k.reveal('Slow-braised');
  });
  await k.go('/cook/dish-c-short-ribs');
  await k.step('t27-cook-braise-service', () async {});
  await k.step('t28-cook-braise-steps', () async {
    await k.scrollBy(500);
  });
  await k.step('t29-cook-braise-finish', () async {
    await k.reveal('Finish');
  });
  await k.go('/');
  await k.setNow(at(9, 21));
  await k.act(() async {
    await CookRepository(k.db).submitRatings('dish-c-short-ribs', {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: at(9, 21));
  });
  // the household taps "Move them to the fridge" on the Today card
  await thawWave(k, DateTime(2027, 1, 9), cooked: const {'dish-c-short-ribs'});
}

// ------------------------------------------------------------------------------------------ Sun 10 Jan: sea bass in 8 minutes
Future<void> sceneSunday(Walk k) async {
  await k.setNow(at(10, 17, 30));
  await k.go('/');
  await k.step('t30-today-dinner-chip', () async {
    await k.scrollTop();
    await k.reveal('min');
  }, expect: ['≤10 min']);
  await k.go('/cook/dish-c-seabass-herb-butter');
  await k.step('t31-cook-seabass-service', () async {}, expect: ['≤10 min']);
  await k.step('t32-cook-seabass-steps', () async {
    await k.scrollBy(500);
  });
  await k.step('t33-cook-seabass-finish', () async {
    await k.reveal('Finish');
  });
  await k.step('t34-cook-seabass-full-recipe', () async {
    await k.scrollTop();
    await k.tapText('Full recipe');
  });
  await k.step('t35-cook-seabass-rating', () async {
    for (var i = 0; i < 8 && !k.hasExact('Save ratings') && !k.hasExact('Skip rating'); i++) {
      await k.tapText(k.hasExact('Finish') ? 'Finish' : 'Next');
    }
    await k.tapText('Keep', index: 0);
    await k.tapText('Keep', index: 1);
  }, expect: ['Save ratings']);
}

// ------------------------------------------------------------------------------------------ Library
Future<void> sceneLibrary(Walk k) async {
  await k.go('/library');
  await k.step('t36-library-braise-filter', () async {
    final f = find.byType(TextField);
    if (f.evaluate().isEmpty) throw StateError('no search field');
    await k.t.enterText(f.first, 'braise');
    await k.settle(n: 4);
  });
  await k.go('/library/dish/dish-c-short-ribs');
  await k.step('t37-library-dish-page', () async {});
  await k.step('t38-library-dish-page-split', () async {
    await k.scrollBy(500);
  });
  await setLang(k, 'ar');
  await k.go('/library/dish/dish-c-short-ribs');
  await k.step('t39-ar-dish-page', () async {}, needsArabic: true);
  await setLang(k, 'en');
}
