// SHARED CONTRACT — owned by the orchestrator. Module workers must NOT edit this
// file. Ask for schema changes in your report instead.
//
// Conventions
// - Every synced table has: id (TEXT uuid PK), updatedAt, deleted (soft delete).
// - Lists/objects are stored as JSON text columns (suffix `Json`) and decoded in
//   repositories via the models in lib/core/models/.
// - Person ids are the strings 'him' and 'her'.
// - Quantities for dishes are for the FULL TABLE (3 portions: him 2x, her 1x).
import 'package:drift/drift.dart';

mixin Synced on Table {
  TextColumn get id => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {id};
}

/// him / her profile + daily targets.
@DataClassName('Person')
class People extends Table with Synced {
  TextColumn get name => text()();
  RealColumn get heightCm => real().nullable()();
  RealColumn get startKg => real().nullable()();
  RealColumn get goalKg => real().nullable()();
  IntColumn get kcalMin => integer().nullable()();
  IntColumn get kcalMax => integer().nullable()();
  IntColumn get proteinMinG => integer().nullable()();
  IntColumn get proteinMaxG => integer().nullable()();
  IntColumn get fiberMinG => integer().nullable()();
  /// Portion multiplier at the table (him 2.0, her 1.0).
  RealColumn get portionFactor => real().withDefault(const Constant(1.0))();
  /// JSON list of strings: personal exclusions (e.g. "molokhia").
  TextColumn get exclusionsJson => text().withDefault(const Constant('[]'))();
  /// True while trying to conceive → stricter food-safety flags.
  BoolColumn get ttcSafety => boolean().withDefault(const Constant(false))();
}

@DataClassName('Ingredient')
class Ingredients extends Table with Synced {
  TextColumn get nameEn => text()();
  TextColumn get nameAr => text().nullable()();
  /// poultry | red_meat | seafood | dairy_eggs | produce | herbs | legumes |
  /// grains_carbs | nuts_seeds | oils_fats | spices | condiments | bakery | drinks | other
  TextColumn get category => text()();
  /// butcher | chicken_shop | fish_shop | grocery
  TextColumn get defaultShop => text().withDefault(const Constant('grocery'))();
  /// g | ml | pc
  TextColumn get unit => text().withDefault(const Constant('g'))();
  /// Grams per piece when unit == pc (for nutrition math).
  RealColumn get gramsPerPiece => real().nullable()();
  RealColumn get kcal100 => real().nullable()();
  RealColumn get protein100 => real().nullable()();
  RealColumn get carbs100 => real().nullable()();
  RealColumn get fat100 => real().nullable()();
  RealColumn get fiber100 => real().nullable()();
  /// usda | off | egypt_table | approx | manual
  TextColumn get nutritionSource => text().nullable()();
  /// CORE | STAPLE | OCCASIONAL ... (from the approved pantry "Role")
  TextColumn get role => text().nullable()();
  BoolColumn get approved => boolean().withDefault(const Constant(true))();
  TextColumn get notes => text().nullable()();
  /// JSON list of strings, e.g. ["allergen:oats","her_excluded"].
  TextColumn get flagsJson => text().withDefault(const Constant('[]'))();
}

@DataClassName('Substitution')
class Substitutions extends Table with Synced {
  TextColumn get fromName => text()();
  TextColumn get toName => text()();
  TextColumn get note => text().nullable()();
}

/// Reusable building blocks: marinades, sauces, rubs, sides, salads, bases.
@DataClassName('Component')
class Components extends Table with Synced {
  TextColumn get name => text()();
  TextColumn get nameAr => text().nullable()();
  /// protein | marinade | rub | sauce | side | salad | carb | garnish | base | drink
  TextColumn get role => text()();
  /// JSON List<IngredientLine> (see models.dart)
  TextColumn get ingredientsJson => text().withDefault(const Constant('[]'))();
  /// JSON List<String>
  TextColumn get stepsJson => text().withDefault(const Constant('[]'))();
  IntColumn get keepsDays => integer().nullable()();
  BoolColumn get freezable => boolean().withDefault(const Constant(false))();
  IntColumn get heat => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  // ---- schema v2 (mise en place) ----
  /// Days in the freezer when [freezable].
  IntColumn get freezerDays => integer().nullable()();
  /// Amount one recipe (as written in ingredientsJson) makes, in [yieldUnit].
  RealColumn get yieldQty => real().nullable()();
  /// g | ml | pc
  TextColumn get yieldUnit => text().nullable()();
  /// JSON List<IngredientLine>: added at service, per full-table use.
  TextColumn get finishJson => text().nullable().withDefault(const Constant('[]'))();
  /// JSON ComponentPrep object (see models.dart). The three v2 JSON columns are nullable in Dart
  /// (so old test fixtures keep compiling) but always hold their default in the database.
  TextColumn get prepJson => text().nullable().withDefault(const Constant('{}'))();
}

@DataClassName('Dish')
class Dishes extends Table with Synced {
  TextColumn get name => text()();
  TextColumn get nameAr => text().nullable()();
  /// dinner | breakfast | snack | soup | side | drink
  TextColumn get mealType => text()();
  /// chicken | beef | lamb | fish | shrimp | seafood | eggs | legumes | dairy | mixed | veg
  TextColumn get proteinType => text().nullable()();
  /// e.g. Egyptian, Lebanese, Turkish, Persian, Argentinian, Peruvian,
  /// Portuguese, Korean, Japanese, Indian, Mexican, Greek, Moroccan, Other
  TextColumn get tradition => text().nullable()();
  /// 0 none … 3 bold
  IntColumn get heat => integer().withDefault(const Constant(1))();
  /// easy | medium | hard
  TextColumn get difficulty => text().withDefault(const Constant('easy'))();
  IntColumn get activeMin => integer().nullable()();
  IntColumn get totalMin => integer().nullable()();
  /// want_to_try | active | keep | tweak | drop
  TextColumn get status => text().withDefault(const Constant('active'))();
  /// sprint01 | library_v5 | imported | scout | manual
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get sourceUrl => text().nullable()();
  TextColumn get equipment => text().nullable()();
  TextColumn get summary => text().nullable()();
  /// JSON List<DishComponentRef> {role, componentId}
  TextColumn get componentsJson => text().withDefault(const Constant('[]'))();
  /// JSON List<IngredientLine> for the full table (3 portions)
  TextColumn get ingredientsJson => text().withDefault(const Constant('[]'))();
  /// JSON List<CookStep> {text, minutes?, timerLabel?, tempC?}
  TextColumn get stepsJson => text().withDefault(const Constant('[]'))();
  /// JSON List<PrepTask> (see models.dart)
  TextColumn get prepTasksJson => text().withDefault(const Constant('[]'))();
  /// JSON FreezerInfo {freezable, acidAtThaw, labelNote, keepsDaysFridge}
  TextColumn get freezerJson => text().withDefault(const Constant('{}'))();
  /// JSON SafetyInfo {herTargetTempC?, note?}
  TextColumn get safetyJson => text().withDefault(const Constant('{}'))();
  /// Split note, e.g. "500 g him / 250 g her"
  TextColumn get splitNote => text().nullable()();
  /// Measured carb side suggestion (her own / his swim days)
  TextColumn get carbSide => text().nullable()();
  /// Estimated per-portion (1x) nutrition, computed from ingredients.
  RealColumn get kcalPerPortion => real().nullable()();
  RealColumn get proteinPerPortion => real().nullable()();
  RealColumn get carbsPerPortion => real().nullable()();
  RealColumn get fiberPerPortion => real().nullable()();
  TextColumn get costNote => text().nullable()();
  TextColumn get photoUrl => text().nullable()();
  /// JSON List<String>
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  TextColumn get tweakNotes => text().nullable()();
  /// JSON ServiceCard object (pull / fire / finish), see models.dart. Schema v2.
  TextColumn get serviceJson => text().nullable().withDefault(const Constant('{}'))();
}

/// One slot in the plan calendar.
@DataClassName('PlanEntry')
class PlanEntries extends Table with Synced {
  DateTimeColumn get day => dateTime()(); // date at 00:00 local
  /// breakfast | lunch | dinner | snack
  TextColumn get slot => text()();
  TextColumn get dishId => text().nullable()();
  TextColumn get freeText => text().nullable()();
  /// Measured carb side planned (swim/training day)
  BoolColumn get carbDay => boolean().withDefault(const Constant(false))();
  /// planned | cooked | skipped | eaten_out
  TextColumn get status => text().withDefault(const Constant('planned'))();
  TextColumn get note => text().nullable()();
}

@DataClassName('ShoppingItem')
class ShoppingItems extends Table with Synced {
  /// Monday... no: the Friday that starts the prep week (date 00:00)
  DateTimeColumn get weekStart => dateTime()();
  TextColumn get ingredientId => text().nullable()();
  TextColumn get name => text()();
  RealColumn get qty => real().nullable()();
  TextColumn get unit => text().nullable()();
  /// butcher | chicken_shop | fish_shop | grocery
  TextColumn get shop => text()();
  BoolColumn get checked => boolean().withDefault(const Constant(false))();
  BoolColumn get manual => boolean().withDefault(const Constant(false))();
  RealColumn get priceEgp => real().nullable()();
  TextColumn get note => text().nullable()();
}

@DataClassName('PantryStock')
class PantryStocks extends Table with Synced {
  TextColumn get ingredientId => text().nullable()();
  TextColumn get name => text()();
  /// pantry | fridge | freezer
  TextColumn get location => text()();
  RealColumn get qty => real().nullable()();
  TextColumn get unit => text().nullable()();
  DateTimeColumn get useBy => dateTime().nullable()();
}

/// Labeled freezer/fridge bags from prep sessions.
@DataClassName('FreezerBag')
class FreezerBags extends Table with Synced {
  TextColumn get dishId => text().nullable()();
  TextColumn get label => text()();
  TextColumn get protein => text().nullable()();
  TextColumn get treatment => text().nullable()();
  TextColumn get split => text().nullable()();
  /// The day it is planned to be cooked
  DateTimeColumn get cookDay => dateTime().nullable()();
  DateTimeColumn get packedOn => dateTime()();
  DateTimeColumn get useBy => dateTime().nullable()();
  /// freezer | fridge
  TextColumn get location => text().withDefault(const Constant('freezer'))();
  /// frozen | thawing | used | discarded
  TextColumn get status => text().withDefault(const Constant('frozen'))();
  /// Text added at thaw (acid etc.)
  TextColumn get atThaw => text().nullable()();
  BoolColumn get emergencyBuffer => boolean().withDefault(const Constant(false))();
}

/// A generated prep session (Friday / Saturday) with its scheduled timeline.
@DataClassName('PrepSession')
class PrepSessions extends Table with Synced {
  DateTimeColumn get day => dateTime()();
  /// friday | saturday | midweek
  TextColumn get kind => text()();
  /// JSON List<ScheduledTask>
  TextColumn get timelineJson => text().withDefault(const Constant('[]'))();
  /// JSON Map<taskId, bool> done flags
  TextColumn get doneJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get startAt => dateTime().nullable()();
}

/// Stock of prepped components (sauces, pickles, rubs...) made in prep sessions. Schema v2.
@DataClassName('PrepBatch')
class PrepBatches extends Table with Synced {
  TextColumn get componentId => text()();
  TextColumn get name => text()();
  DateTimeColumn get madeOn => dateTime()();
  DateTimeColumn get useBy => dateTime()();
  RealColumn get qty => real()();
  RealColumn get qtyLeft => real()();
  /// g | ml | pc
  TextColumn get unit => text().withDefault(const Constant('g'))();
  /// fridge | freezer
  TextColumn get location => text().withDefault(const Constant('fridge'))();
  TextColumn get sessionId => text().nullable()();
  /// active | used | discarded
  TextColumn get status => text().withDefault(const Constant('active'))();
}

@DataClassName('Rating')
class Ratings extends Table with Synced {
  TextColumn get dishId => text()();
  TextColumn get person => text()();
  DateTimeColumn get day => dateTime()();
  /// keep | tweak | drop
  TextColumn get verdict => text()();
  IntColumn get stars => integer().nullable()();
  TextColumn get note => text().nullable()();
}

@DataClassName('WeighIn')
class WeighIns extends Table with Synced {
  TextColumn get person => text()();
  DateTimeColumn get day => dateTime()();
  RealColumn get kg => real()();
  RealColumn get waistCm => real().nullable()();
  /// manual | health_connect
  TextColumn get source => text().withDefault(const Constant('manual'))();
}

/// Daily health metrics (steps, sleep, BP, glucose) — manual or Health Connect.
@DataClassName('DailyMetric')
class DailyMetrics extends Table with Synced {
  TextColumn get person => text()();
  DateTimeColumn get day => dateTime()();
  IntColumn get steps => integer().nullable()();
  RealColumn get sleepHours => real().nullable()();
  IntColumn get systolic => integer().nullable()();
  IntColumn get diastolic => integer().nullable()();
  RealColumn get fastingGlucose => real().nullable()();
  RealColumn get waterL => real().nullable()();
  TextColumn get source => text().withDefault(const Constant('manual'))();
}

@DataClassName('Exercise')
class Exercises extends Table with Synced {
  TextColumn get name => text()();
  TextColumn get nameAr => text().nullable()();
  /// chest | back | legs | glutes | shoulders | arms | core | full_body | cardio | mobility | swim
  TextColumn get muscle => text()();
  /// JSON List<String>: bodyweight, dumbbell, band, kettlebell, bench, machine,
  /// cable, barbell, pool, bike, treadmill, rower, elliptical, chair, wall
  TextColumn get equipmentJson => text().withDefault(const Constant('[]'))();
  BoolColumn get homeOk => boolean().withDefault(const Constant(true))();
  BoolColumn get gymOk => boolean().withDefault(const Constant(true))();
  BoolColumn get lowImpact => boolean().withDefault(const Constant(true))();
  /// reps | time | distance
  TextColumn get measure => text().withDefault(const Constant('reps'))();
  TextColumn get cues => text().nullable()();
  /// JSON List<String> exercise ids: easier alternatives
  TextColumn get regressionsJson => text().withDefault(const Constant('[]'))();
  /// JSON List<String> exercise ids: harder alternatives
  TextColumn get progressionsJson => text().withDefault(const Constant('[]'))();
  TextColumn get imageUrl => text().nullable()();
}

@DataClassName('Program')
class Programs extends Table with Synced {
  TextColumn get name => text()();
  /// home | gym | swim
  TextColumn get mode => text()();
  TextColumn get person => text().withDefault(const Constant('him'))();
  TextColumn get description => text().nullable()();
  /// JSON List<ProgramDay> (see models.dart)
  TextColumn get daysJson => text().withDefault(const Constant('[]'))();
  BoolColumn get active => boolean().withDefault(const Constant(false))();
}

@DataClassName('WorkoutSession')
class WorkoutSessions extends Table with Synced {
  TextColumn get person => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  /// home | gym | swim | walk
  TextColumn get mode => text()();
  TextColumn get programId => text().nullable()();
  IntColumn get dayIndex => integer().nullable()();
  IntColumn get rpe => integer().nullable()();
  TextColumn get note => text().nullable()();
}

@DataClassName('WorkoutSet')
class WorkoutSets extends Table with Synced {
  TextColumn get sessionId => text()();
  TextColumn get exerciseId => text()();
  IntColumn get setIndex => integer()();
  IntColumn get reps => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get rir => integer().nullable()();
  IntColumn get seconds => integer().nullable()();
  RealColumn get meters => real().nullable()();
  BoolColumn get completed => boolean().withDefault(const Constant(true))();
}

/// Recipe import queue (URL / photo / video) processed by the AI backend.
@DataClassName('ImportJob')
class ImportJobs extends Table with Synced {
  /// url | photo | text | video
  TextColumn get kind => text()();
  TextColumn get input => text()();
  /// queued | processing | ready | failed | accepted
  TextColumn get status => text().withDefault(const Constant('queued'))();
  /// JSON draft dish (same shape as seed dishes.json entries)
  TextColumn get resultJson => text().nullable()();
  TextColumn get error => text().nullable()();
}

/// Coach weekly reviews and AI scout suggestions.
@DataClassName('CoachNote')
class CoachNotes extends Table with Synced {
  DateTimeColumn get weekStart => dateTime()();
  /// review | scout | plan_draft
  TextColumn get kind => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get payloadJson => text().nullable()();
  BoolColumn get accepted => boolean().withDefault(const Constant(false))();
}

/// Local key/value settings (not synced).
@DataClassName('Setting')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

/// Pending local changes to push to Supabase (not synced itself).
@DataClassName('OutboxEntry')
class Outbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get tableName_ => text().named('table_name')();
  TextColumn get rowId => text()();
  /// upsert | delete
  TextColumn get op => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
