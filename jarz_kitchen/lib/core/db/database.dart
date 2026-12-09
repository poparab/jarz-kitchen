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
  PrepBatches,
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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) await migrateV1ToV2(m);
        },
      );

  /// v1 -> v2 (mise en place): new component/dish columns + the `prep_batches` table.
  /// Additive only; existing rows keep their data and take the column defaults.
  Future<void> migrateV1ToV2(Migrator m) async {
    await m.addColumn(components, components.freezerDays);
    await m.addColumn(components, components.yieldQty);
    await m.addColumn(components, components.yieldUnit);
    await m.addColumn(components, components.finishJson);
    await m.addColumn(components, components.prepJson);
    await m.addColumn(dishes, dishes.serviceJson);
    await m.createTable(prepBatches);
  }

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
    'prep_sessions', 'prep_batches', 'ratings', 'weigh_ins', 'daily_metrics', 'exercises',
    'programs', 'workout_sessions', 'workout_sets', 'import_jobs', 'coach_notes',
  ];
}
