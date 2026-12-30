// How strict the planner is about calories (Settings `planner.calorieMode`).
//
// relaxed (default, "taste first"): the automatic draft and the swipe auto-fill ignore the daily kcal cap
// (no "lightest dish" fallback); they only keep the week to [maxRichDinnersPerWeek] rich dinners.
// strict: the daily kcal cap filters the dinners, as before.
import '../../../core/data/settings_repo.dart';
import '../../../core/db/database.dart';

const calorieModeKey = 'planner.calorieMode';
const calorieRelaxed = 'relaxed';
const calorieStrict = 'strict';

/// A dinner of this many kcal per portion or more is "rich".
const richDinnerKcal = 800;

/// Most rich dinners in one week in the relaxed mode.
const maxRichDinnersPerWeek = 2;

bool isRichDinner(Dish d) => (d.kcalPerPortion ?? 0) >= richDinnerKcal;

/// Anything that is not the word `strict` means relaxed.
bool caloriesRelaxed(String? raw) => raw != calorieStrict;

Future<bool> readCaloriesRelaxed(AppDatabase db) async => caloriesRelaxed(await getSetting(db, calorieModeKey));
