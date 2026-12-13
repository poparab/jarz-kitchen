import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull, Component;
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';

/// A Friday: the start of the prep week used by the mise tests (Fri 4 Dec 2026).
final fri = DateTime(2026, 12, 4);
DateTime dayAt(int i) => DateTime(2026, 12, 4 + i);

Dish dishFx(
  String id, {
  String name = 'Dish',
  String mealType = 'dinner',
  List<String> tags = const [],
  List<IngredientLine> lines = const [],
  List<DishComponentRef> comps = const [],
  String? protein,
  String service = '{}',
  double? kcal,
}) =>
    Dish(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      name: name,
      mealType: mealType,
      proteinType: protein,
      heat: 1,
      difficulty: 'easy',
      status: 'active',
      source: 'sprint01',
      componentsJson: encodeList(comps),
      ingredientsJson: encodeList(lines),
      stepsJson: '[]',
      prepTasksJson: '[]',
      freezerJson: const {'fish', 'shrimp', 'seafood'}.contains(protein) ? '{"freezable":true}' : '{}', // raw seafood freezes flat (R3-U2)
      safetyJson: '{}',
      tagsJson: jsonEncode(tags),
      serviceJson: service,
      kcalPerPortion: kcal,
    );

PlanEntry entryFx(String id, DateTime day, String? dishId,
        {String slot = 'dinner', String status = 'planned', String? note}) =>
    PlanEntry(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      day: day,
      slot: slot,
      dishId: dishId,
      carbDay: false,
      status: status,
      note: note,
    );

Future<void> addComponent(
  AppDatabase db,
  String id, {
  String role = 'sauce',
  int keeps = 7,
  bool freezable = false,
  int? freezerDays,
  double yieldQty = 200,
  List<Map<String, dynamic>> ingredients = const [],
  Map<String, dynamic>? prep,
  List<Map<String, dynamic>> finish = const [],
}) =>
    db.into(db.components).insert(ComponentsCompanion.insert(
          id: id,
          name: id,
          role: role,
          keepsDays: Value(keeps),
          freezable: Value(freezable),
          freezerDays: Value(freezerDays),
          yieldQty: Value(yieldQty),
          yieldUnit: const Value('g'),
          ingredientsJson: Value(jsonEncode(ingredients)),
          finishJson: Value(jsonEncode(finish)),
          prepJson: Value(jsonEncode(prep ?? {'activeMin': 10, 'passiveMin': 0, 'resource': 'hands', 'who': 'either'})),
        ));

Future<void> addAssemblyDish(
  AppDatabase db,
  String id, {
  List<Map<String, dynamic>> comps = const [],
  List<Map<String, dynamic>> ingredients = const [],
  String mealType = 'dinner',
  List<String> tags = const ['assembly'],
  String? protein,
}) =>
    db.into(db.dishes).insert(DishesCompanion.insert(
          id: id,
          name: id,
          mealType: mealType,
          proteinType: Value(protein),
          source: const Value('sprint01'),
          componentsJson: Value(jsonEncode(comps)),
          ingredientsJson: Value(jsonEncode(ingredients)),
          tagsJson: Value(jsonEncode(tags)),
        ));

Future<void> addEntry(AppDatabase db, String id, DateTime day, String dishId,
        {String slot = 'dinner', String? note, String status = 'planned'}) =>
    db.into(db.planEntries).insert(PlanEntriesCompanion.insert(
          id: id,
          day: day,
          slot: slot,
          dishId: Value(dishId),
          note: Value(note),
          status: Value(status),
        ));
