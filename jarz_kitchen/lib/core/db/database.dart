// SHARED CONTRACT — the drift database. Module workers must NOT edit this file.
// Queries live in repositories inside each feature folder (or lib/core/data/).
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(tables: [
  People,
  Ingredients,
  Substitutions,
  Components,
  Dishes,
  PlanEntries,
  ShoppingItems,
  PantryStocks,
  FreezerBags,
  PrepSessions,
  Ratings,
  WeighIns,
  DailyMetrics,
  Exercises,
  Programs,
  WorkoutSessions,
  WorkoutSets,
  ImportJobs,
  CoachNotes,
  Settings,
  Outbox,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// In-memory database for tests.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  static QueryExecutor _open() => driftDatabase(
        name: 'jarz_kitchen',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      );

  /// Names of tables mirrored to Supabase (snake_case, as in the SQL migration).
  static const syncedTables = <String>[
    'people', 'ingredients', 'substitutions', 'components', 'dishes',
    'plan_entries', 'shopping_items', 'pantry_stocks', 'freezer_bags',
    'prep_sessions', 'ratings', 'weigh_ins', 'daily_metrics', 'exercises',
    'programs', 'workout_sessions', 'workout_sets', 'import_jobs', 'coach_notes',
  ];
}
