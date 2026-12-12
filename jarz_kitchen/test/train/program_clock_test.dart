import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/train/train_models.dart';
import 'package:jarz_kitchen/features/train/train_repository.dart' show defaultMode;

void main() {
  final start = DateTime(2026, 9, 15);

  test('default start is the sprint start; bad values fall back to it', () {
    expect(kDefaultProgramStart, DateTime(2026, 9, 15));
    expect(parseProgramStart(null), kDefaultProgramStart);
    expect(parseProgramStart('nonsense'), kDefaultProgramStart);
    expect(parseProgramStart('2026-10-01'), DateTime(2026, 10, 1));
    expect(formatProgramStart(DateTime(2026, 9, 5)), '2026-09-05');
  });

  test('day 1 is the start date: week 1, month 1, home phase', () {
    final c = programClock(start, DateTime(2026, 9, 15, 23, 30));
    expect((c.day, c.week, c.month, c.phase), (1, 1, 1, TrainPhase.home));
  });

  test('the home month runs to the 14th of the next month (anniversary); the 15th starts month 2 = gym + swim', () {
    final d29 = programClock(start, DateTime(2026, 10, 13));
    expect((d29.day, d29.week, d29.month, d29.phase), (29, 5, 1, TrainPhase.home));
    final d30 = programClock(start, DateTime(2026, 10, 14));
    expect((d30.day, d30.month, d30.phase), (30, 1, TrainPhase.home));
    final m2 = programClock(start, DateTime(2026, 10, 15));
    expect((m2.day, m2.week, m2.month, m2.phase), (31, 5, 2, TrainPhase.gymSwim));
  });

  test('12 Dec 2026 is week 13 month 3; 15 Dec is week 14 month 4 (W3-11)', () {
    final c = programClock(start, DateTime(2026, 12, 12));
    expect((c.day, c.week, c.month, c.phase), (89, 13, 3, TrainPhase.gymSwim));
    final d = programClock(start, DateTime(2026, 12, 15));
    expect((d.week, d.month), (14, 4));
    // Sprint 02 starts on the 16th: the start is still the first sprint's, so the week keeps counting.
    expect(programClock(start, DateTime(2026, 12, 16)).week, 14);
    expect(programClock(start, DateTime(2026, 12, 11)).day, 88);
  });

  test('before the start date counts as day 1 and a custom start moves the phase', () {
    expect(programClock(start, DateTime(2026, 9, 1)).day, 1);
    final late = programClock(DateTime(2026, 11, 1), DateTime(2026, 12, 12));
    expect((late.week, late.phase), (6, TrainPhase.gymSwim));
    expect(programClock(DateTime(2026, 12, 1), DateTime(2026, 12, 12)).phase, TrainPhase.home);
  });

  group('default mode follows the phase', () {
    Program prog(String id, String mode, {bool active = false}) =>
        Program(id: id, updatedAt: DateTime(2026), deleted: false, name: id, mode: mode, person: 'him', daysJson: '[]', active: active);
    final all = [prog('h', 'home', active: true), prog('g', 'gym'), prog('s', 'swim')];
    final sun = DateTime(2026, 12, 13); // a scheduled home day in the default schedule (weekday 7)

    test('month 1: the active home program', () {
      expect(defaultMode(all, 'him', TrainSchedule.defaults, sun, phase: TrainPhase.home), 'home');
    });
    test('month 2+: swim, even though the untouched default schedule says home', () {
      expect(defaultMode(all, 'him', TrainSchedule.defaults, sun, phase: TrainPhase.gymSwim), 'swim');
    });
    test('month 2+ with a swim schedule: the scheduled mode wins', () {
      const sched = TrainSchedule(swimDays: [7], gymDays: [2]);
      expect(defaultMode(all, 'him', sched, sun, phase: TrainPhase.gymSwim), 'swim');
      expect(defaultMode(all, 'him', sched, DateTime(2026, 12, 15), phase: TrainPhase.gymSwim), 'gym');
    });
    test('her (home program only) stays on home in month 2+', () {
      final her = [Program(id: 'hh', updatedAt: DateTime(2026), deleted: false, name: 'hh', mode: 'home', person: 'her', daysJson: '[]', active: true)];
      expect(defaultMode(her, 'her', TrainSchedule.defaults, sun, phase: TrainPhase.gymSwim), 'home');
    });
    test('without a phase it behaves as before', () {
      expect(defaultMode(all, 'him', TrainSchedule.defaults, sun), 'home');
    });
  });
}
