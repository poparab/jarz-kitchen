// SHARED CONTRACT — the drift database. Module workers must NOT edit this file.
// Queries live in repositories inside each feature folder (or lib/core/data/).
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;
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
        // Self-healing: a database can reach v2 without the v2 columns (e.g. a web database
        // whose stored version was lost, so drift ran onCreate with CREATE TABLE IF NOT EXISTS
        // over the old tables). Every open checks and adds anything missing; it is a no-op once
        // the schema is complete.
        beforeOpen: (details) async {
          await ensureV2Schema(createMigrator());
        },
      );

  /// v1 -> v2 (mise en place): new component/dish columns + the `prep_batches` table.
  /// Additive and idempotent; existing rows keep their data and take the column defaults.
  Future<void> migrateV1ToV2(Migrator m) => ensureV2Schema(m);

  /// Adds any missing v2 columns/tables on an already-open database. Safe to call any time.
  Future<void> healSchema() async {
    await ensureV2Schema(createMigrator());
    debugPrint('Schema: v2 columns checked');
  }

  Future<Set<String>> _columns(String table) async =>
      (await customSelect('PRAGMA table_info("$table")').get()).map((r) => r.read<String>('name')).toSet();

  Future<void> ensureV2Schema(Migrator m) async {
    final c = await _columns('components');
    if (!c.contains('freezer_days')) await m.addColumn(components, components.freezerDays);
    if (!c.contains('yield_qty')) await m.addColumn(components, components.yieldQty);
    if (!c.contains('yield_unit')) await m.addColumn(components, components.yieldUnit);
    if (!c.contains('finish_json')) await m.addColumn(components, components.finishJson);
    if (!c.contains('prep_json')) await m.addColumn(components, components.prepJson);
    final d = await _columns('dishes');
    if (!d.contains('service_json')) await m.addColumn(dishes, dishes.serviceJson);
    final hasBatches = (await customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'prep_batches'")
        .get())
        .isNotEmpty;
    if (!hasBatches) await m.createTable(prepBatches);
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
