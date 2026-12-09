import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/sync/settings_repo.dart';
import 'package:jarz_kitchen/features/settings/data_transfer.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('export then import into a fresh db restores rows and safe settings only', () async {
    final a = AppDatabase.forTesting(NativeDatabase.memory());
    await a.into(a.weighIns).insert(WeighInsCompanion.insert(id: 'w', person: 'him', day: DateTime(2026, 12, 1), kg: 139.5));
    await a.into(a.people).insert(PeopleCompanion.insert(id: 'him', name: 'Him', exclusionsJson: const Value('["x"]')));
    final s = SettingsRepo(a);
    await s.set('reminders', '{"enabled":true}');
    await s.set('supabase.anonKey', 'SECRET');
    final text = await exportAllJson(a);
    expect(text.contains('SECRET'), isFalse);

    final b = AppDatabase.forTesting(NativeDatabase.memory());
    final r = await importAllJson(b, text);
    expect(r.rows, 2);
    expect((await b.select(b.weighIns).getSingle()).kg, 139.5);
    expect((await b.select(b.people).getSingle()).exclusionsJson, '["x"]');
    expect(await SettingsRepo(b).get('reminders'), '{"enabled":true}');
    expect(await SettingsRepo(b).get('supabase.anonKey'), isNull);
    await a.close();
    await b.close();
  });

  test('import never overwrites newer local data and rejects other files', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.into(db.weighIns).insert(WeighInsCompanion.insert(id: 'w', person: 'him', day: DateTime(2026, 12, 1), kg: 130, updatedAt: Value(DateTime.utc(2026, 12, 9))));
    final old = jsonEncode({
      'format': exportFormat,
      'tables': {
        'weigh_ins': [
          {'id': 'w', 'person': 'him', 'day': '2026-12-01T00:00:00Z', 'kg': 150.0, 'updated_at': '2026-12-01T00:00:00Z', 'deleted': false}
        ]
      }
    });
    expect((await importAllJson(db, old)).rows, 0);
    expect((await db.select(db.weighIns).getSingle()).kg, 130);
    expect(() => importAllJson(db, '{"hello":1}'), throwsFormatException);
    expect(() => importAllJson(db, 'nope'), throwsFormatException);
    await db.close();
  });
}
