// R3-A1 / R3-B9 / R3-B5: a spare bag made by a plan edit goes back to its dinner; a bag is never re-linked to a
// past day or to a day beyond its fridge life. R3-A5: the night-before reminder leaves out cook-day steps.
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';

FreezerBag bag(String id, {String dish = 'x', DateTime? cookDay, bool buffer = false, String location = 'freezer', String status = 'frozen', DateTime? useBy, int packed = 11}) => FreezerBag(
      id: id,
      updatedAt: DateTime(2026, 12, 1),
      deleted: false,
      label: 'Chicken',
      treatment: 'Dish $dish',
      dishId: dish,
      cookDay: cookDay,
      packedOn: DateTime(2026, 12, packed),
      useBy: useBy,
      location: location,
      status: status,
      emergencyBuffer: buffer,
    );

PlanEntry dinner(DateTime day, String dish, {String status = 'planned'}) => PlanEntry(
    id: 'e-$dish-$day', updatedAt: DateTime(2026, 12, 1), deleted: false, day: day, slot: 'dinner', dishId: dish, carbDay: false, status: status);

void main() {
  final tue = DateTime(2026, 12, 22), wed = DateTime(2026, 12, 23);
  final today = DateTime(2026, 12, 19);

  group('R3-A1 a spare goes back to its dinner', () {
    test('spare made from Tue comes back when the dinner returns to Tue (not a buffer any more)', () {
      final fixes = planBagFixes([bag('b1', buffer: true)], [dinner(tue, 'x')], today: today, spareFrom: {'b1': tue});
      expect(fixes.map((f) => (f.bagId, f.newCookDay, f.fromSpare)), [('b1', tue, true)]);
    });

    test('the bag that was originally that day\'s is preferred', () {
      final bags = [bag('b1', buffer: true, packed: 10), bag('b2', buffer: true, packed: 11)];
      final fixes = planBagFixes(bags, [dinner(tue, 'x')], today: today, spareFrom: {'b1': wed, 'b2': tue});
      expect(fixes.map((f) => f.bagId), ['b2']);
    });

    test('a spare of the same dish also serves the dinner on another day', () {
      final fixes = planBagFixes([bag('b1', buffer: true)], [dinner(wed, 'x')], today: today, spareFrom: {'b1': tue});
      expect(fixes.single.newCookDay, wed);
    });

    test('a buffer bag nobody made from a plan edit is never taken', () {
      final fixes = planBagFixes([bag('b1', buffer: true)], [dinner(tue, 'x')], today: today);
      expect(fixes, isEmpty);
    });

    test('a spare of another dish is not taken', () {
      final fixes = planBagFixes([bag('b1', dish: 'y', buffer: true)], [dinner(tue, 'x')], today: today, spareFrom: {'b1': tue});
      expect(fixes, isEmpty);
    });

    test('a dinner that already has its bag does not take the spare', () {
      final fixes = planBagFixes([bag('b1', buffer: true), bag('b2', cookDay: tue)], [dinner(tue, 'x')], today: today, spareFrom: {'b1': tue});
      expect(fixes, isEmpty);
    });
  });

  group('R3-B5 re-link only to a future day inside the bag\'s life', () {
    test('a past planned dinner never takes a bag (the bag becomes a spare)', () {
      final past = DateTime(2026, 12, 17);
      final fixes = planBagFixes([bag('b1', cookDay: tue)], [dinner(past, 'x'), dinner(tue, 'z')], today: today);
      expect(fixes.single.isSpare, isTrue);
      final spare = planBagFixes([bag('b1', buffer: true)], [dinner(past, 'x')], today: today, spareFrom: {'b1': tue});
      expect(spare, isEmpty);
    });

    test('a fridge bag is not moved to a day after its use-by; a frozen one may go any later day', () {
      final far = DateTime(2026, 12, 30);
      final fridge = bag('b1', cookDay: tue, location: 'fridge', status: 'thawing', useBy: DateTime(2026, 12, 24));
      expect(planBagFixes([fridge], [dinner(far, 'x'), dinner(tue, 'z')], today: today).single.isSpare, isTrue);
      expect(planBagFixes([fridge], [dinner(wed, 'x'), dinner(tue, 'z')], today: today).single.newCookDay, wed);
      expect(planBagFixes([bag('b1', cookDay: tue)], [dinner(far, 'x'), dinner(tue, 'z')], today: today).single.newCookDay, far);
    });

    test('bagServesDay', () {
      final b = bag('b1', location: 'fridge', status: 'thawing', useBy: DateTime(2026, 12, 24));
      expect(bagServesDay(b, DateTime(2026, 12, 24), today), isTrue);
      expect(bagServesDay(b, DateTime(2026, 12, 25), today), isFalse);
      expect(bagServesDay(b, DateTime(2026, 12, 18), today), isFalse);
    });
  });

  group('R3-A5 night-before reminder', () {
    test('uses the night note instead of the stored at-thaw text (the cook-day citrus is left out)', () {
      final b = bag('b1', cookDay: DateTime(2026, 12, 22)).copyWith(atThaw: const Value('On the day, 2-4 h before cooking: add 50 ml orange juice'));
      final now = DateTime(2026, 12, 21, 12);
      final plain = planThawReminders([b], now).single.body;
      expect(plain, contains('orange juice'));
      final night = planThawReminders([b], now, nightNotes: const {'b1': ''}).single.body;
      expect(night, isNot(contains('orange')));
      expect(night, isNot(contains('before cooking')));
    });
  });
}
