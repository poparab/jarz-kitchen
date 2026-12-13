import 'dart:io';
import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';

Future<String?> newLoader(String f) async {
  final file = File('assets/seed/$f');
  return file.existsSync() ? file.readAsString() : null;
}

Future<String?> oldLoader(String f) async =>
    f == 'dishes.json' ? File('${Platform.environment['TEMP']}/old_dishes.json').readAsString() : newLoader(f);

void main() {
  test('existing install picks up R6 seed; edits to a seeded dish', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedIfEmpty(db, loader: oldLoader);
    final sprint = (await db.select(db.dishes).get()).firstWhere((d) => d.source == 'sprint01' && d.summary != null);
    // the user edits a seeded dish (English summary + tweak) and a sprint01 dish gets an Arabic note
    await (db.update(db.dishes)..where((t) => t.id.equals(sprint.id))).write(const DishesCompanion(summary: Value('MY OWN SUMMARY'), splitNote: Value('MY SPLIT')));
    await reseedMissing(db, loader: newLoader);
    final after = await (db.select(db.dishes)..where((t) => t.id.equals(sprint.id))).getSingle();
    final svc = ServiceCard.parse(after.serviceJson);
    print('sprint dish ${sprint.id}: summaryAr=${svc.summaryAr != null} splitNoteAr=${svc.splitNoteAr != null} summary="${after.summary}" split="${after.splitNote}"');
    final lib = await (db.select(db.dishes)..where((t) => t.id.equals('dish-lib-main-157'))).getSingle();
    print('lib 157 labelNoteAr present: ${FreezerInfo.parse(lib.freezerJson).labelNoteAr != null}');
    // a second start: nothing changes, no second overwrite
    await (db.update(db.dishes)..where((t) => t.id.equals(sprint.id))).write(const DishesCompanion(summary: Value('MY OWN SUMMARY 2')));
    await reseedMissing(db, loader: newLoader);
    final again = await (db.select(db.dishes)..where((t) => t.id.equals(sprint.id))).getSingle();
    print('second start keeps edit: ${again.summary}');
    // dish with service {} and Arabic extras only: isEmpty?
    final extrasOnly = (await db.select(db.dishes).get()).where((d) => d.source == 'sprint01').where((d) { final c = ServiceCard.parse(d.serviceJson); return c.summaryAr != null && c.isEmpty; }).length;
    print('sprint01 dishes with extras-only service card (isEmpty true): $extrasOnly');
    await db.close();
  });
}
