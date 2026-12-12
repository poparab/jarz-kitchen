// Pure W3 rules: rating moments (E11), night-before steps, at-thaw windows, weigh-in jumps, sprint days.
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/coach/sprint.dart';
import 'package:jarz_kitchen/features/today/today_logic.dart';
import 'package:jarz_kitchen/features/track/track_widgets.dart' show weighInNeedsConfirm;

void main() {
  test('rate tonight: cooked, or from 20:30 (the 20:29 / 20:30 edge)', () {
    expect(tonightRatable(status: 'planned', now: DateTime(2026, 12, 12, 20, 29)), isFalse);
    expect(tonightRatable(status: 'planned', now: DateTime(2026, 12, 12, 20, 30)), isTrue);
    expect(tonightRatable(status: 'cooked', now: DateTime(2026, 12, 12, 7)), isTrue);
  });

  test('rate last night only for a cooked dinner; a never-marked one asks first', () {
    expect(lastNightKind('cooked'), LastNightKind.rate);
    expect(lastNightKind('planned'), LastNightKind.askCooked);
    expect(lastNightKind('skipped'), LastNightKind.none);
    expect(lastNightKind('eaten_out'), LastNightKind.none);
  });

  test('partner', () {
    expect(partnerOf('him'), 'her');
    expect(partnerOf('her'), 'him');
  });

  test('"Move 2 burritos from the freezer" is dropped when nothing is stocked', () {
    const steps = [BiText('Move 2 burritos from the freezer to the fridge'), BiText('Peel 2 boiled eggs for him')];
    expect(nightBeforeSteps(steps, hasFrozenStock: true).length, 2);
    expect(nightBeforeSteps(steps, hasFrozenStock: false).map((s) => s.text), ['Peel 2 boiled eggs for him']);
    expect(nightBeforeSteps([const BiText('انقل البوريتو من الفريزر', 'انقل البوريتو من الفريزر')], hasFrozenStock: false), isEmpty);
  });

  test('at-thaw card: today until cooked, tomorrow from 17:00, no dead window', () {
    expect(atThawCardDays(DateTime(2026, 12, 14, 8)), (showToday: true, showTomorrow: false));
    expect(atThawCardDays(DateTime(2026, 12, 14, 16)), (showToday: true, showTomorrow: false));
    expect(atThawCardDays(DateTime(2026, 12, 14, 17)), (showToday: true, showTomorrow: true));
    expect(atThawCardDays(DateTime(2026, 12, 14, 18, 30)), (showToday: true, showTomorrow: true));
  });

  test('weigh-in: 252.5 after 148 asks, 147.5 does not; start weight stands in for no history', () {
    expect(weighInNeedsConfirm(252.5, 148), isTrue);
    expect(weighInNeedsConfirm(147.5, 148), isFalse);
    expect(weighInNeedsConfirm(143, 148), isFalse); // exactly 5 kg is allowed
    expect(weighInNeedsConfirm(142.9, 148), isTrue);
    expect(weighInNeedsConfirm(250, null), isFalse); // nothing to compare with
  });

  group('sprint days (inclusive)', () {
    final s = Sprint(id: 's01', name: 'Sprint 01', start: DateTime(2026, 9, 15), end: DateTime(2026, 12, 15));
    test('15 Sep to 15 Dec is 92 days (inclusive); 15 Dec is day 92 of 92; 16 Dec is outside', () {
      expect(sprintDays(s), 92);
      expect(sprintDayNumber(s, DateTime(2026, 9, 15)), 1);
      expect(sprintDayNumber(s, DateTime(2026, 12, 15, 23, 30)), 92);
      expect(sprintDayNumber(s, DateTime(2026, 12, 16)), isNull);
    });
    test('the active sprint follows the date and falls back to the last one that started', () {
      final s2 = Sprint(id: 's02', name: 'Sprint 02', start: DateTime(2026, 12, 16), end: DateTime(2027, 3, 16));
      expect(activeSprint([s, s2], DateTime(2026, 12, 15))!.id, 's01');
      expect(activeSprint([s, s2], DateTime(2026, 12, 16))!.id, 's02');
      expect(activeSprint([s], DateTime(2027, 1, 1))!.id, 's01');
      expect(activeSprint(const [], DateTime(2027, 1, 1)), isNull);
    });
  });
}
