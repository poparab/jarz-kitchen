// The scenes of the walkthrough, in the order of the week. Each scene changes the state like the household does
// (through the real repositories and the real screens) and captures the steps of the page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/swipe/swipe_state.dart';
import 'package:drift/drift.dart' show Value;
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_list.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/prep/prep_summary.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';
import 'package:jarz_kitchen/features/track/track_repository.dart';

import 'walk.dart';

final friday = DateTime(2026, 12, 18);
DateTime at(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m);

/// The week's dinners, Fri 18 Dec to Thu 24 Dec (the household seed's dish ids).
const dinners = <int, String>{
  18: 'dish-b3', // Joojeh kabab with mast-o-khiar
  19: 'dish-scout-ras-el-hanout-lamb', // chef's night
  20: 'dish-b6', // Tandoori chicken
  21: 'dish-b4', // Chermoula sea bass with harissa
  22: 'dish-a3', // Shish tawook
  23: 'dish-b5', // Bulgogi lettuce wraps
  24: 'dish-scout-tandoori-prawns',
};

Future<void> runAllScenes(Walk w) async {
  await sceneThursday(w);
  await sceneFriday(w);
  await sceneSaturday(w);
  await sceneSunday(w);
  await sceneMonTue(w);
  await sceneWednesday(w);
  await sceneWeekly(w);
  await sceneArabic(w);
}

/// Cooked and rated by both of them that evening (the dinner is marked cooked and its bag used).
Future<void> rateTonight(Walk w, int day, String dishId) async {
  await w.setNow(at(day, 21));
  await w.act(() async {
    await CookRepository(w.db).submitRatings(dishId, {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: at(day, 21));
  });
}

PrepRepository prepRepo(Walk w) => PrepRepository(w.db, clock: () => w.clock.t);

/// Ticks one task of a session by (part of) its title. The Done button in the app stamps the phone's real date on the bag
/// or jar, so the walkthrough ticks through the repository with the fake clock instead.
Future<void> tickByTitle(Walk w, String kind, String titlePart) => w.act(() async {
      final repo = prepRepo(w);
      final mi = await repo.midweekIndex();
      final row = (await repo.sessionFor(sessionDayOf(friday, kind, mi), kind))!;
      final t = decodeList(row.timelineJson, ScheduledTask.fromJson).firstWhere((t) => t.title.contains(titlePart));
      await repo.setDone(row, t.key, true);
    });

/// Ticks every counted task of a session (what the household does by the end of it).
Future<void> tickAll(Walk w, String kind) => w.act(() async {
      final repo = prepRepo(w);
      final mi = await repo.midweekIndex();
      final row = (await repo.sessionFor(sessionDayOf(friday, kind, mi), kind))!;
      for (final t in countedTasks(decodeList(row.timelineJson, ScheduledTask.fromJson))) {
        await repo.setDone(row, t.key, true);
      }
    });

// ---------------------------------------------------------------------------------------------- Thursday 17 Dec
Future<void> sceneThursday(Walk w) async {
  // sample history: weigh-ins over Sprint 01 so Track and the sprint review have a curve
  await w.act(() async {
    final start = DateTime(2026, 9, 15);
    for (var d = 0; d <= 91; d += 7) {
      await saveWeighIn(w.db, 'him', 148.0 - d * 0.093, day: start.add(Duration(days: d)));
      await saveWeighIn(w.db, 'her', 74.0 - d * 0.024, day: start.add(Duration(days: d)));
    }
  });
  // Sprint 01 dinners the household cooked and rated (the sprint review lists them)
  await w.act(() async {
    final hist = [
      ('dish-b3', 'keep', 'keep'), ('dish-b4', 'keep', 'keep'), ('dish-b2', 'keep', 'tweak'), ('dish-a3', 'keep', 'keep'),
      ('dish-b6', 'tweak', 'keep'), ('dish-b5', 'keep', 'keep'), ('dish-scout-bulgogi', 'drop', 'tweak'), ('dish-scout-tandoori-prawns', 'keep', 'keep'),
      ('dish-scout-ras-el-hanout-lamb', 'keep', 'keep'), ('dish-b3', 'keep', 'keep'), ('dish-b4', 'tweak', 'keep'), ('dish-a3', 'keep', 'keep'),
    ];
    for (var i = 0; i < hist.length; i++) {
      final day = DateTime(2026, 9, 20).add(Duration(days: 7 * i));
      await w.db.into(w.db.planEntries).insert(PlanEntriesCompanion.insert(
          id: 'hist-$i', day: day, slot: 'dinner', dishId: Value(hist[i].$1), status: const Value('cooked')));
      await saveRating(w.db, hist[i].$1, 'him', hist[i].$2, day: day);
      await saveRating(w.db, hist[i].$1, 'her', hist[i].$3, day: day);
    }
  });
  await w.go('/');
  await w.step('01-whose-phone', () async {}, expect: ['Whose phone is this?']);
  await w.act(() => setDevicePerson(w.db, 'him'));
  await w.go('/plan');
  await w.step('02-plan-empty', () async {});
  await w.go('/plan/week?week=2026-12-18');
  // the screen seeds its deck from the phone's clock; restart it with a fixed seed so every run (CI and local) gets
  // the same cards and the same "Let the app choose" week
  await w.act(() => w.container.read(swipeControllerProvider.notifier).open(friday, seed: 11));
  await w.step('03-swipe-dinner-card', () async {});

  // "Let the app choose" fills every step; walk on to the review
  await w.step('08-review-week', () async {
    for (var i = 0; i < 6 && !w.has('Confirm week'); i++) {
      if (w.hasExact('Let the app choose')) {
        await w.tapText('Let the app choose');
      } else if (w.hasExact('Review the week')) {
        await w.tapText('Review the week');
      } else if (w.hasExact('Next')) {
        await w.tapText('Next');
      } else {
        break;
      }
    }
    if (!w.has('Confirm week')) throw StateError('did not reach the review');
  });
  await w.step('09-review-day-list', () async {
    await w.scrollBy(200);
  });
  await w.step('08b-review-swap-picker', () async {
    await w.scrollTop();
    await w.tapTooltipNear('Tuesday 22 Dec', 'Replace this dinner');
  }, expect: ['Any dish']);
  // pick Shish tawook for Tuesday (the picker is a sheet or a page: find the dish by name)
  await w.step('08c-pick-tawook', () async {
    await w.typeInSheet('Shish tawook with toum');
    await w.tapRowInSheet('Shish tawook with toum');
  }, capture: false, expectNot: ['Any dish']);
  await w.step('10-confirmed-plan', () async {
    await w.tapText('Confirm week');
    // the household's own week: the days the other dinners fall on
    await w.act(() async {
      final plan = PlanRepository(w.db);
      for (final e in dinners.entries) {
        await plan.setSlot(DateTime(2026, 12, e.key), 'dinner', e.value);
      }
      // the same breakfasts every refresh (the swipe deck picks them at random): beef and chicken burritos, no snacks
      for (var d = 18; d <= 24; d++) {
        await plan.setSlot(DateTime(2026, 12, d), 'breakfast', d.isEven ? 'dish-bf-beef-burrito' : 'dish-bf-chicken-burrito');
        await plan.setSlot(DateTime(2026, 12, d), 'snack', null);
        await plan.setSlot(DateTime(2026, 12, d), 'lunch', null);
      }
      await ShopRepository(w.db).regenerate(friday);
    });
    await w.go('/plan');
    if (w.hasExact('Update')) await w.tapText('Update');
    await w.scrollTop();
  }, expect: ['Confirmed']);
}

// ---------------------------------------------------------------------------------------------- Friday 18 Dec
Future<void> sceneFriday(Walk w) async {
  await w.setNow(at(18, 8));
  await w.go('/');
  await w.step('36-today-weighin-sprint-prep-cards', () async {
    await w.reveal('Log weight');
  }, expect: ['Log weight']);
  await w.step('47-weighin-keypad', () async {
    await w.tapText('Log weight');
  }, expect: ['Weight', 'Waist']);
  // the keypad stores the weigh-in under the phone's real date, so the walkthrough saves it under the fake day instead
  await w.t.tapAt(const Offset(5, 120));
  await w.settle();
  await w.step('48-weighin-saved', () async {
    await w.act(() => saveWeighIn(w.db, 'him', 139.6, waistCm: 128, day: at(18, 8)));
    await w.go('/');
    await w.reveal('Weighed today');
  }, expect: ['Weighed today: 139.6 kg']);
  await w.go('/');
  await w.setNow(at(18, 10));
  await w.go('/shop');
  await w.step('11-shopping-butcher', () async {
    if (w.hasExact('Butcher')) await w.tapText('Butcher');
  });
  await w.step('12-shopping-ticked', () async {
    await w.tapKindFirst<Checkbox>();
  });
  await w.step('13-shopping-fish', () async {
    await w.tapContaining('Fish (');
  });
  await w.step('14-shopping-grocery', () async {
    await w.tapContaining('Grocery (');
  });
  // a dinner swapped in after the shopping started: its extra items go in their own group
  await w.setNow(at(18, 14, 30));
  await w.act(() async {
    await PlanRepository(w.db).setSlot(DateTime(2026, 12, 20), 'dinner', 'dish-scout-joojeh-kabab');
    await ShopRepository(w.db).regenerate(friday);
  });
  await w.step('14b-shopping-added-after', () async {
    await w.go('/shop');
    await w.tapContaining('Grocery (');
    await w.reveal('ADDED AFTER SHOPPING');
  });
  // the Friday prep session
  await w.setNow(at(18, 17));
  await w.act(() async {
    await setSetting(w.db, midweekDaySettingKey, '${DateTime.tuesday}');
    for (final k in sessionKinds) {
      await prepRepo(w).buildAndSave(weekStart: friday, kind: k, reminders: false, now: at(18, 17));
    }
  });
  await w.go('/prep?week=2026-12-18');
  await w.step('15-prep-friday-next-up', () async {}, expect: ['Next up']);
  await w.step('18-prep-reem-lane', () async {
    await w.reveal('Reem next up');
  }, expect: ['Reem next up']);
  await w.step('19-prep-batch-sheet', () async {
    await w.scrollTop();
    await w.tapTooltipNear('Make ', 'Recipe, container and use-by');
  });
  await w.step('20-prep-batch-done-button', () async {
    await w.reveal('Label');
  }, expect: ['Done']);
  await w.step('21-prep-after-done', () async {
    await w.t.tapAt(const Offset(5, 120)); // close the batch sheet
    await w.settle();
    await tickByTitle(w, 'friday', 'Burrito beef filling');
  });
  await w.step('22-prep-timeline', () async {
    await w.scrollTop();
    await w.tapText('Timeline');
  });
  await w.step('23-prep-by-dish', () async {
    await w.tapText('By dish');
  });
  await w.step('24-prep-dish-pack-label', () async {
    for (final dish in ['Shish tawook with toum', 'Chermoula sea bass', 'Bulgogi-style tenderloin']) {
      await w.tapContaining(dish);
    }
    await w.reveal('pack & label');
  }, expect: ['pack & label']);
  await w.step('25-prep-pack-ticked', () async {
    await tickByTitle(w, 'friday', 'Coat the fillets');
  });
  await tickAll(w, 'friday');
  await w.setNow(at(18, 20, 30));
  await w.go('/freezer');
  await w.step('26-freezer-new-bag', () async {
    await w.reveal('Chermoula sea bass');
  }, expect: ['At thaw']);
  await w.step('26b-freezer-tawook-at-thaw', () async {
    await w.reveal('Shish tawook marinade');
  });
  await w.go('/prep-fridge');
  await w.step('30-prep-fridge', () async {});
  await w.go('/kitchen');
  await w.step('30b-kitchen-menu', () async {});
  await rateTonight(w, 18, 'dish-b3');
}


// ---------------------------------------------------------------------------------------------- Saturday 19 Dec
Future<void> sceneSaturday(Walk w) async {
  await w.setNow(at(19, 10));
  await w.go('/prep?week=2026-12-18');
  await w.step('27-prep-saturday', () async {
    await w.tapContaining('Sat ');
  });
  await w.step('28-prep-mid-tuesday', () async {
    await w.tapContaining('Mid ');
  });
  await w.step('29-prep-change-day', () async {
    await w.tapText('Change day');
  }, expect: ['Mid-week sauce day']);
  await w.back();
  await tickAll(w, 'saturday');
  // a bag moved to the fridge too early: Monday's sea bass is raw seafood, it keeps one day
  await w.go('/freezer');
  await w.step('26c-freezer-thaw-too-early', () async {
    await w.tapTextNear('Chermoula sea bass', 'Move to fridge');
  }, expect: ['Too early']);
  await w.tapText('Keep frozen').catchError((_) {});
  // chef's night: the lamb chops
  await w.setNow(at(19, 17, 30));
  await w.go('/');
  await w.step('31-today-dinner-card', () async {});
  await w.step('32-today-fridge-no-stock', () async {
    await w.reveal('From the fridge');
  });
  await w.step('33-today-finish-steps', () async {
    await w.reveal('Steps (');
  });
  await w.go('/cook/dish-scout-ras-el-hanout-lamb');
  await w.step('39-cook-service-pull', () async {});
  await w.step('40a-cook-service-lamb-fire', () async {
    await w.reveal('Fire');
  });
  await w.step('40-cook-service-finish', () async {
    await w.reveal('Finish');
  });
  await w.step('41-cook-full-recipe-step1', () async {
    await w.tapText('Full recipe');
  });
  await w.step('42-cook-full-recipe-step2-timer', () async {
    await w.tapText('Next');
  });
  await w.step('42b-cook-lamb-chops-doneness', () async {
    await w.tapText('Next');
  });
  await w.step('43-cook-last-page-rating', () async {
    for (var i = 0; i < 8 && !w.hasExact('Save ratings') && !w.hasExact('Skip rating'); i++) {
      await w.tapText(w.hasExact('Finish') ? 'Finish' : 'Next');
    }
    await w.tapText('Keep', index: 0);
    await w.tapText('Keep', index: 1);
  }, expect: ['Save ratings']);
  // the Save button stamps the phone's real date; the walkthrough rates under the fake day
  await w.step('46-today-rated-confirmation', () async {
    await w.act(() => CookRepository(w.db).submitRatings('dish-scout-ras-el-hanout-lamb',
        {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('keep')}, now: at(19, 21)));
    await w.setNow(at(19, 21));
    await w.go('/');
    await w.reveal('Rated:');
  }, expect: ['Rated:']);
  await w.go('/library/dish/dish-scout-ras-el-hanout-lamb', keepSnack: false);
  await w.step('41b-library-lamb-chops-rules', () async {
    await w.reveal('Household rules');
  });
  await w.step('41c-library-ingredients-heading', () async {
    await w.reveal('Ingredients');
    final h = w.t.getSize(find.text('Ingredients').first);
    stdout.writeln('PROBE ingredients heading ${h.width.toStringAsFixed(0)} x ${h.height.toStringAsFixed(0)} (a stacked heading is taller than wide)');
  });
}

// ---------------------------------------------------------------------------------------------- Sunday 20 Dec
Future<void> sceneSunday(Walk w) async {
  await w.setNow(at(20, 9, 30));
  await w.go('/');
  await w.step('35-today-breakfast-rate-card', () async {
    await w.reveal('How was breakfast?');
  }, expect: ['How was breakfast?']);
  await w.step('38-today-training-steps-water', () async {
    await w.reveal('Steps and water');
  });
  await w.step('38b-today-sprint-02-header', () async {
    await w.reveal('Sprint 02');
  }, expect: ['Sprint 02']);
  await rateTonight(w, 20, 'dish-scout-joojeh-kabab');
}

// ---------------------------------------------------------------------------------------------- Monday 21 and Tuesday 22 Dec
Future<void> sceneMonTue(Walk w) async {
  await w.setNow(at(21, 18));
  await w.go('/');
  await w.step('34-today-tomorrows-bag', () async {
    await w.reveal('Move tomorrow');
  }, expect: ['Move tomorrow']);
  await rateTonight(w, 21, 'dish-b4');
  await w.setNow(at(22, 10));
  await w.go('/');
  await w.step('34b-today-marinade-for-tonight', () async {
    await w.reveal('Marinade for tonight');
  }, expect: ['Marinade for tonight']);
  await w.setNow(at(22, 10, 5));
  await w.go('/prep?week=2026-12-18');
  await w.tapContaining('Mid ').catchError((_) {});
  await w.setNow(at(22, 17, 30));
  await w.go('/cook/dish-a3');
  await w.step('39b-cook-service-at-thaw-tawook', () async {}, expect: ['At thaw']);
  await w.step('44-cook-tawook-pull-list', () async {
    await w.reveal('Pull');
  });
  await w.step('44b-cook-tawook-service-74', () async {
    await w.reveal('74');
  }, expect: ['74']);
  await w.step('44c-cook-tawook-her-plate', () async {
    await w.reveal('plate');
  }, expect: ['same for both']);
  await w.step('44d-cook-tawook-full-step3', () async {
    await w.tapText('Full recipe');
    await w.tapText('Next');
    await w.tapText('Next');
  });
  await w.go('/cook/dish-lib-main-002');
  await w.tapText('Full recipe').catchError((_) {});
  await w.step('45a-cook-kofta-checklist', () async {
    await w.tapTooltip('Ingredients checklist');
  }, expect: ['ready)']);
  await w.step('45b-cook-kofta-step1-labels', () async {
    await w.t.tapAt(const Offset(5, 120));
    await w.settle();
  }, expect: ['Step 1 of']);
  await w.step('45c-cook-kofta-step3', () async {
    await w.tapText('Next');
    await w.tapText('Next');
  });
  await w.step('45d-cook-kofta-step4', () async {
    await w.tapText('Next');
  });
  await rateTonight(w, 22, 'dish-a3');
}

// ---------------------------------------------------------------------------------------------- Wednesday 23 Dec
Future<void> sceneWednesday(Walk w) async {
  // one jar left undone on Tuesday and a spare bag past its use-by: the catch-up and Discard cards
  await w.act(() async {
    await w.db.into(w.db.freezerBags).insert(FreezerBagsCompanion.insert(
        id: 'spare-1',
        label: 'Chicken · Joojeh kabab · spare',
        packedOn: at(16, 12),
        useBy: Value(at(22, 12)),
        location: const Value('fridge'),
        status: const Value('thawing'),
        emergencyBuffer: const Value(true)));
  });
  await w.setNow(at(23, 17, 30));
  await w.go('/');
  await w.step('52-today-catchup-card', () async {
    await w.reveal('Prep catch-up today');
  }, expect: ['Prep catch-up today']);
  await w.step('52b-today-discard-card', () async {
    await w.reveal('Bag to deal with today');
  }, expect: ['Bag to deal with today']);
}

Future<void> sceneArabic(Walk w) async {
  await w.act(() => setSetting(w.db, 'app.language', 'ar'));
  await w.setNow(at(23, 17, 30));
  await w.go('/');
  await w.step('60-arabic-today', () async {}, needsArabic: true);
  await w.go('/freezer');
  await w.step('61-arabic-freezer', () async {}, needsArabic: true);
  await w.go('/library/dish/dish-a3');
  await w.step('62-arabic-dish-page', () async {}, needsArabic: true);
  await w.act(() => setSetting(w.db, 'app.language', 'en'));
}

Future<void> sceneWeekly(Walk w) async {
  await w.go('/track');
  await w.step('49-track-weight', () async {});
  await w.step('50-track-steps-sleep', () async {
    await w.scrollBy(500);
  });
  await w.go('/train');
  await w.step('51-train-home-program', () async {});
  await w.go('/coach');
  await w.step('53-coach-review-this-week', () async {});
  await w.step('54-sprint-review-top', () async {
    await w.reveal('Sprint 01');
    await w.tapContaining('Sprint 01');
  });
  await w.step('55-sprint-review-dishes', () async {
    await w.scrollBy(700);
  });
  await w.go('/coach/sprint-new?after=sprint-01');
  await w.step('56-sprint-start-next-form', () async {});
  await w.go('/settings');
  await w.step('57-settings-top', () async {});
  await w.step('58-settings-appliances-sauce-day-backend', () async {
    await w.scrollBy(700);
  });
  await w.step('59-settings-reminders-data', () async {
    await w.scrollBy(900);
  });
}
