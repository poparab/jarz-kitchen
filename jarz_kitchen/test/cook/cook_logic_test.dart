import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/cook_repository.dart';
import 'package:jarz_kitchen/features/cook/cook_timer.dart';
import 'package:jarz_kitchen/features/cook/doneness.dart';
import 'package:jarz_kitchen/features/cook/step_ingredients.dart';

Dish dish({String? protein, String name = 'Dish', String safety = '{}'}) => Dish(
      id: 'd1',
      updatedAt: DateTime(2026),
      deleted: false,
      name: name,
      mealType: 'dinner',
      proteinType: protein,
      heat: 1,
      difficulty: 'easy',
      status: 'active',
      source: 'manual',
      componentsJson: '[]',
      ingredientsJson: '[]',
      stepsJson: '[]',
      prepTasksJson: '[]',
      freezerJson: '{}',
      safetyJson: safety,
      tagsJson: '[]',
    );

void main() {
  group('step ingredient matching', () {
    const lines = [
      IngredientLine(name: 'Beef tenderloin', qty: 750, unit: 'g'),
      IngredientLine(name: 'Olive oil', qty: 30, unit: 'ml', finisher: true),
      IngredientLine(name: 'Garlic cloves', qty: 6, unit: 'pc'),
      IngredientLine(name: 'Lemon (juice)', qty: 2, unit: 'pc'),
      IngredientLine(name: 'Cumin, ground', qty: 2, unit: 'tsp'),
      IngredientLine(name: 'Chicken thigh fillets', qty: 750, unit: 'g'),
    ];
    List<String> m(String t) => matchStepIngredients(t, lines).map((l) => l.name).toList();

    test('full names, singular/plural and partials', () {
      expect(m('Rub the beef tenderloin with olive oil and sear.'), ['Beef tenderloin', 'Olive oil']);
      expect(m('Crush the garlic and squeeze the lemons.'), ['Garlic cloves', 'Lemon (juice)']);
      expect(m('Toast the cumin for 30 seconds.'), ['Cumin, ground']);
      expect(m('Grill the chicken thigh until charred.'), ['Chicken thigh fillets']);
    });
    test('no false hits', () {
      expect(m('Rest for 5 minutes.'), isEmpty);
      expect(m('Heat the pan.'), isEmpty);
    });
  });

  group('timer model', () {
    final t0 = DateTime(2026, 12, 8, 19);
    test('countdown, pause, resume, +1 min, done', () {
      var t = CookTimer.start(1600, 'Rest', 120, t0);
      expect(t.remainingSec(t0.add(const Duration(seconds: 30))), 90);
      t = t.pause(t0.add(const Duration(seconds: 30)));
      expect(t.paused, isTrue);
      expect(t.remainingSec(t0.add(const Duration(minutes: 10))), 90);
      t = t.resume(t0.add(const Duration(minutes: 10)));
      expect(t.remainingSec(t0.add(const Duration(minutes: 10, seconds: 10))), 80);
      t = t.addSeconds(60, t0.add(const Duration(minutes: 10, seconds: 10)));
      expect(t.remainingSec(t0.add(const Duration(minutes: 10, seconds: 10))), 140);
      expect(t.isDone(t0.add(const Duration(minutes: 20))), isTrue);
      final extended = t.addSeconds(60, t0.add(const Duration(minutes: 20)));
      expect(extended.remainingSec(t0.add(const Duration(minutes: 20))), 60);
      expect(extended.alerted, isFalse);
    });
    test('notification ids stay in 1600-1699', () {
      expect(nextTimerId([]), 1600);
      expect(nextTimerId([1600, 1601]), 1602);
      expect(nextTimerId([for (var i = 1600; i <= 1699; i++) i]), isNull);
    });
    test('format', () {
      expect(formatCountdown(65), '1:05');
      expect(formatCountdown(3725), '1:02:05');
    });
  });

  group('doneness and voice', () {
    test('whole beef cut gets the pull-earlier note, mince and chicken do not', () {
      final steak = donenessFor(dish(protein: 'beef', name: 'Tenderloin steak', safety: '{"herTargetTempC":63}'))!;
      expect(steak.wholeCut, isTrue);
      expect(steak.text, contains('Pull hers at 63'));
      expect(steak.text, contains('his can come off earlier'));
      final kofta = donenessFor(dish(protein: 'beef', name: 'Beef kofta', safety: '{"herTargetTempC":71}'))!;
      expect(kofta.wholeCut, isFalse);
      expect(kofta.text, isNot(contains('earlier')));
      final chicken = donenessFor(dish(protein: 'chicken', safety: '{"herTargetTempC":74}'))!;
      expect(chicken.text, contains('same for both'));
      expect(donenessFor(dish(protein: 'chicken')), isNull);
    });
    test('voice commands', () {
      expect(parseVoiceCommand('Next'), VoiceCommand.next);
      expect(parseVoiceCommand('go back please'), VoiceCommand.back);
      expect(parseVoiceCommand('repeat that'), VoiceCommand.repeat);
      expect(parseVoiceCommand('start timer'), VoiceCommand.startTimer);
      expect(parseVoiceCommand('banana'), isNull);
    });
  });

  group('ratings', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.into(db.dishes).insert(DishesCompanion.insert(id: 'd1', name: 'A', mealType: 'dinner', tweakNotes: const Value('old')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e1', day: DateTime(2026, 12, 8), slot: 'dinner', dishId: const Value('d1')));
      await db.into(db.planEntries).insert(PlanEntriesCompanion.insert(id: 'e2', day: DateTime(2026, 12, 9), slot: 'dinner', dishId: const Value('d1')));
    });
    tearDown(() => db.close());

    test('writes ratings, appends tweak note, marks today cooked', () async {
      await CookRepository(db).submitRatings(
        'd1',
        {'him': const PersonVerdict('keep'), 'her': const PersonVerdict('tweak', 'less salt')},
        now: DateTime(2026, 12, 8, 21),
      );
      final r = await db.select(db.ratings).get();
      expect(r.length, 2);
      expect(r.firstWhere((x) => x.person == 'her').verdict, 'tweak');
      expect(r.firstWhere((x) => x.person == 'her').note, 'less salt');
      final d = await db.select(db.dishes).getSingle();
      expect(d.tweakNotes, 'old\n2026-12-08 her: less salt');
      final e = await db.select(db.planEntries).get();
      expect(e.firstWhere((x) => x.id == 'e1').status, 'cooked');
      expect(e.firstWhere((x) => x.id == 'e2').status, 'planned');
    });
  });
}
