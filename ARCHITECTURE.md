# Jarz Kitchen — architecture and worker rules

Private Flutter app for one household in Giza, Egypt (him + her). Android first; web build is used for
testing. Plan doc: https://claude.ai/artifact/R3AdibnwUWQurrz1uxgC8j. Household rules, targets and food
safety: `E:\Abdelrahman Mamdouh\Claude\Diet\CLAUDE.md` — **read its "Core Rules" and "Household Profile"
sections; they are product requirements.**

Project root: `E:\Abdelrahman Mamdouh\Claude\Diet\app\jarz_kitchen` (Flutter 3.44.6, Dart 3.12, Windows,
PowerShell or Git Bash). Backend: `E:\Abdelrahman Mamdouh\Claude\Diet\app\backend` (Supabase).

## Stack (fixed — do not add packages)
flutter_riverpod 3 (plain `Provider`/`StreamProvider`/`FutureProvider`/`NotifierProvider`, **no code
generation**), go_router, drift (SQLite, offline-first), supabase_flutter, flutter_local_notifications +
timezone, wakelock_plus, share_plus, url_launcher, health, permission_handler, home_widget, intl, uuid,
collection, flutter_tts, speech_to_text, mobile_scanner, qr_flutter, shared_preferences, file_picker,
image_picker, http, fl_chart. **Never edit pubspec.yaml**; if you truly need a package, say so in your report.

## Shared contract (orchestrator-owned — do NOT edit)
- `lib/core/db/tables.dart`, `lib/core/db/database.dart` (+ generated `database.g.dart`): all tables.
  Data classes: Person, Ingredient, Substitution, Component, Dish, PlanEntry, ShoppingItem, PantryStock,
  FreezerBag, PrepSession, Rating, WeighIn, DailyMetric, Exercise, Program, WorkoutSession, WorkoutSet,
  ImportJob, CoachNote, Setting, OutboxEntry. Companions: `DishesCompanion`, etc.
- `lib/core/models/models.dart`: JSON shapes in `*Json` columns (IngredientLine, DishComponentRef,
  CookStep, PrepTask, FreezerInfo, SafetyInfo, ScheduledTask, ProgramItem, ProgramDay) + helpers
  `decodeList`, `decodeStrings`, `encodeList`.
- `lib/core/providers.dart`: `dbProvider`, `newId()`, `today()`, `dateOnly()`, `prepWeekStart()` (Friday),
  `him`/`her`.
- `lib/core/rules/portions.dart`: table portions (3 = her 1x + his 2x), smart double for finishers.
- `lib/core/router.dart`: all routes (paths listed at the top of the file). Screens keep their class names
  and constructors as in the stubs.
- `lib/core/notifications/notifications.dart`: `NotificationsService.instance` API + id ranges.
  Implemented by the TRACK worker; everyone else only calls it.
- `lib/core/theme/app_theme.dart`: `AppColors`, `AppSpace`, `AppTheme` (CORE worker refines; names stable).

Need a schema/contract change? Do not make it. Work around it (e.g. JSON in an existing text column or a
`Settings` key) and list the request in your report.

## Data rules
- Every write to a synced table sets `updatedAt: Value(DateTime.now())`. Delete = set `deleted: true`;
  every query filters `deleted.equals(false)`.
- New ids: `newId()`. Seed ids are stable, readable strings (e.g. `dish-a1`, `ing-chicken-thigh`).
- Dish quantities are for the **full table (3 portions)**; per-plate numbers come from `portions.dart`.
- Dates: store local dates at 00:00 via `dateOnly()`. Prep week runs Friday → Thursday.
- Sync is updatedAt-based (sync worker); you don't touch the Outbox.

## Seed files (`assets/seed/*.json`, loaded on first run by the CORE worker's seeder)
Each file is a JSON array of objects whose keys are the drift **column getter names** (camelCase). For
`*Json` columns use the name **without** the `Json` suffix and give native JSON (array/object).
Examples: dish `{"id":"dish-a1","name":"…","mealType":"dinner","ingredients":[{IngredientLine}],
"steps":[{CookStep}],"prepTasks":[{PrepTask}],"freezer":{FreezerInfo},"safety":{SafetyInfo},"tags":[…],
"components":[{DishComponentRef}]}`; exercise `{"id":"ex-goblet-squat","equipment":["dumbbell"],
"regressions":["ex-box-squat"]}`; program `{"id":"prog-home-a","days":[{ProgramDay}]}`; ingredient
`{"flags":[…]}`; component `{"ingredients":[…],"steps":[…]}`; person `{"exclusions":[…]}`.
Files: `people.json`, `ingredients.json`, `substitutions.json`, `components.json`, `dishes.json`
(SEED worker); `exercises.json`, `programs.json` (TRAIN worker).

## UI rules
- Material 3, `AppTheme`. Big touch targets (≥48 dp; cook mode and workout logging ≥64 dp). Works on a
  phone (360–420 dp wide) and adapts to a tablet (≥840 dp: two panes) via `LayoutBuilder`.
- English UI; show Arabic names next to ingredients/fish when present. Plain, short labels.
- Him = `AppColors.him`, her = `AppColors.her` wherever a task/plate belongs to one of them.
- Every list has an empty state with one clear action. No lorem ipsum, no fake data in screens.
- Use `StreamProvider` over drift `watch()` queries so screens update live.
- Web: notifications, Health Connect, TTS/voice, home widget, camera are unavailable — guard with
  `kIsWeb` and hide or disable the control; never crash.

## Language (English / Arabic)
- `lib/core/l10n/l10n.dart` (orchestrator-owned): every user-visible string is written as
  `context.tr('English', 'العربية')`; `context.isArabic` for layout tweaks. The app locale comes from
  Settings `app.language` ('en'|'ar'); Material widgets flip to right-to-left automatically in Arabic.
- RTL-safe layout: `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`,
  `TextAlign.start/end`, `BorderRadiusDirectional`; never hard-code left/right. Icons that point a
  direction (arrows, chevrons) use the auto-mirroring Material versions or `Directionality` checks.
- Keep stored data as is (dish names, ingredient names; show `nameAr` beside or instead of `nameEn`
  in Arabic when present). Numbers and units stay Western digits with g/kg/°C/min for clarity.
- Text built for sharing (WhatsApp lists) already has its own language toggle — keep it.

## Code rules
- Only edit files inside the folder(s) you own (listed in your brief). Put repositories/providers for your
  module in your folder (e.g. `lib/features/shop/shop_repository.dart`).
- No codegen in feature code (no freezed/riverpod_generator/json_serializable).
- Pure logic (rules, scheduler, progression, nutrition) goes in plain Dart files with **unit tests** in
  `test/<your_feature>/`. Tests use `AppDatabase.forTesting(NativeDatabase.memory())`
  (`import 'package:drift/native.dart';`).
- Before finishing: analyze and test **only through the lock script** (RAM is tight; ~8 workers run in
  parallel and the script makes heavy Dart jobs take turns):
  `bash tool/check.sh analyze lib/features/<yours> test/<yours>` → no errors or warnings;
  `bash tool/check.sh test test/<yours>` → all pass. Never call `flutter analyze/test/build/run` or
  `dart run build_runner` directly, and don't run `flutter pub get`. Batch your fixes so you need few runs.
  Info-level lints are filtered out; fix warnings and errors.
- No git commits. Don't touch other workers' folders, even to fix their errors — report them instead.

## Report back (keep it under 300 words)
Files created, what works, what is stubbed and why, test results, contract change requests, and anything
the orchestrator must wire up (e.g. a call in main.dart).

## Changing dishes without a release (server-first catalog)
Dish and component changes reach both phones and the web app through the normal backend sync; **no APK, no deploy**.
Release only for code.

1. Edit the seed (`jarz_kitchen/assets/seed/dishes.json`, `components.json`, built with `seed_tools/`).
2. Validate: `python seed_tools/validate_seed.py` (push_catalog runs it too and refuses to push on any error).
3. Preview: `python seed_tools/push_catalog.py --dry-run` (needs `ssh` to the server; env `HOST`, `KEY` override the defaults).
4. Push: `python seed_tools/push_catalog.py` (optional `--only ID`, `--status-id ID` to also push a seed status change,
   `--force-id ID` for a library/manual dish). It writes only changed or new rows, in one transaction, with
   `updated_at = now()`, and records the time in `assets/seed/catalog_meta.json` plus `seed_tools/push_catalog.log.jsonl`.
5. Commit the seed files and `catalog_meta.json` (no `[release]` needed). The apps pull on open, on resume and every 10 min.

Safety rules: rows saved in the dish editor (`service.userEdited`) or with status `keep` are skipped and reported; status,
tweak notes, photo and source of an existing dish are never changed (except `--status-id`); library/manual dishes are
skipped unless forced; plan, ratings, freezer and every other table are never touched. A row changed on the server
between read and write aborts the whole push. Never edit the database by hand for catalog data.

App side: the seeder (`lib/core/data/seeder.dart`) reads `catalog_meta.json` (`stamp`). A bundled seed never overwrites a
dish or component whose `updatedAt` is after the stamp, and seed rows get the stamp as `updatedAt`, so an old bundled
seed can never overwrite a newer server edit or be pushed back over it. Without the file the old behaviour applies.
Tests: `test/core/catalog_server_first_test.dart`.
