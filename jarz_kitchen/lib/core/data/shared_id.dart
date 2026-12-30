import 'package:drift/drift.dart' show Variable;

import '../db/database.dart';
import '../providers.dart' show newId;
import 'settings_repo.dart';

/// An id that both phones compute alike for the same thing ([natural], e.g. "plan-2027-01-01-dinner"): when both
/// create it before they sync, the server keeps one row instead of two. The household is part of the id because ids
/// are unique across the whole server table. A fresh id when this device has no household yet, or when a row (also a
/// deleted or moved one) already has the id.
Future<String> sharedRowId(AppDatabase db, String table, String natural) async {
  final household = await getSetting(db, 'supabase.householdId');
  if (household == null || household.isEmpty) return newId();
  final id = '$natural@$household';
  final taken = await db.customSelect('SELECT 1 FROM $table WHERE id = ?1', variables: [Variable<String>(id)]).get();
  return taken.isEmpty ? id : newId();
}
