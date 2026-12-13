import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:jarz_kitchen/core/db/database.dart';

AppDatabase memDb() => AppDatabase.forTesting(NativeDatabase.memory());

Future<void> addPeople(AppDatabase db, {String herExclusions = '[]'}) async {
  await db.into(db.people).insert(PeopleCompanion.insert(id: 'him', name: 'Him'));
  await db.into(db.people).insert(
      PeopleCompanion.insert(id: 'her', name: 'Her', ttcSafety: const Value(true), exclusionsJson: Value(herExclusions)));
}

Future<void> addIng(AppDatabase db, String id, String name, {String category = 'other', List<String> flags = const []}) =>
    db.into(db.ingredients).insert(IngredientsCompanion.insert(id: id, nameEn: name, category: category, flagsJson: Value(jsonEncode(flags))));

Future<void> addDish(
  AppDatabase db,
  String id, {
  String mealType = 'dinner',
  String? protein,
  String difficulty = 'easy',
  int active = 15,
  String status = 'active',
  List<Map<String, dynamic>> ingredients = const [],
  List<String> tags = const [],
  String? equipment,
  String? name,
  Map<String, dynamic>? safety,
}) =>
    db.into(db.dishes).insert(DishesCompanion.insert(
          id: id,
          name: name ?? id,
          mealType: mealType,
          proteinType: Value(protein),
          difficulty: Value(difficulty),
          activeMin: Value(active),
          status: Value(status),
          ingredientsJson: Value(jsonEncode(ingredients)),
          tagsJson: Value(jsonEncode(tags)),
          equipment: Value(equipment),
          safetyJson: Value(jsonEncode(safety ?? {})),
          // fixture seafood freezes (otherwise the fridge-life guard confines it to Friday to Sunday, R2-S8)
          freezerJson: Value(jsonEncode({'freezable': true})),
        ));

/// A balanced pool: 3 chicken, 3 red, 2 fish, 2 shrimp, 2 breakfasts.
Future<void> seedPool(AppDatabase db) async {
  for (var i = 0; i < 4; i++) {
    await addDish(db, 'chk$i', protein: 'chicken');
  }
  for (var i = 0; i < 3; i++) {
    await addDish(db, 'red$i', protein: i == 0 ? 'lamb' : 'beef', difficulty: 'medium', active: 30);
    await addDish(db, 'redE$i', protein: 'beef');
  }
  for (var i = 0; i < 2; i++) {
    await addDish(db, 'fish$i', protein: 'fish', tags: ['oven']);
    await addDish(db, 'shr$i', protein: 'shrimp');
  }
  await addDish(db, 'bfH', mealType: 'breakfast', protein: 'eggs', tags: ['home']);
  await addDish(db, 'bfO', mealType: 'breakfast', protein: 'eggs', tags: ['office']);
}
