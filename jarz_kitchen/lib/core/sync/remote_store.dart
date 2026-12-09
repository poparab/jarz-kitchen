// Remote side of sync. `SyncService` only knows this interface; tests use a fake.
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class RemoteStore {
  /// Upserts rows (already containing household_id) into [table] by primary key.
  Future<void> upsert(String table, List<Map<String, dynamic>> rows);

  /// Rows with updated_at >= [since] (all when null), ordered by updated_at then id.
  Future<List<Map<String, dynamic>>> fetch(String table, {DateTime? since, required int offset, required int limit});
}

class SupabaseRemoteStore implements RemoteStore {
  SupabaseRemoteStore(this.client, this.householdId);
  final SupabaseClient client;
  final String householdId;

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    await client.from(table).upsert(rows);
  }

  @override
  Future<List<Map<String, dynamic>>> fetch(String table,
      {DateTime? since, required int offset, required int limit}) async {
    var q = client.from(table).select().eq('household_id', householdId);
    if (since != null) q = q.gte('updated_at', since.toUtc().toIso8601String());
    final res = await q.order('updated_at', ascending: true).order('id', ascending: true).range(offset, offset + limit - 1);
    return (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
