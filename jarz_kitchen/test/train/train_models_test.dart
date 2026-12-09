import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/train/train_models.dart';
import 'package:jarz_kitchen/features/train/train_repository.dart';

Exercise ex(String id, String muscle, List<String> equip, {bool home = true, bool gym = true, bool low = true, String measure = 'reps', List<String> reg = const [], List<String> prog = const []}) => Exercise(
      id: id,
      updatedAt: DateTime(2026),
      deleted: false,
      name: id,
      muscle: muscle,
      equipmentJson: jsonEncode(equip),
      homeOk: home,
      gymOk: gym,
      lowImpact: low,
      measure: measure,
      regressionsJson: jsonEncode(reg),
      progressionsJson: jsonEncode(prog),
    );

void main() {
  test('schedule keeps the exact JSON shape the planner reads', () {
    const s = TrainSchedule(swimDays: [3], gymDays: [1, 5], homeDays: []);
    final j = jsonDecode(s.encode()) as Map<String, dynamic>;
    expect(j.keys.toSet(), {'swimDays', 'gymDays', 'homeDays'});
    expect(j['gymDays'], [1, 5]);
    final back = TrainSchedule.fromJsonString(s.encode());
    expect(back.swimDays, [3]);
    expect(back.modeFor(5), 'gym');
    expect(back.modeFor(2), isNull);
    expect(s.withDay('swim', 6, true).swimDays, [3, 6]);
  });

  test('equipment profile round-trips and always has bodyweight, chair, wall', () {
    final p = EquipmentProfile.fromJsonString('{"dumbbellStepKg":2,"maxDumbbellKg":20,"home":["band"]}');
    expect(p.steps.maxDumbbellKg, 20);
    expect(p.home, containsAll(['band', 'bodyweight', 'chair', 'wall']));
    expect(p.home.contains('dumbbell'), isFalse);
    expect(EquipmentProfile.fromJsonString('garbage').steps.dumbbellStepKg, 2);
    final again = EquipmentProfile.fromJsonString(p.encode());
    expect(again.home, p.home);
  });

  group('swaps respect equipment and impact', () {
    final squat = ex('ex-box-squat', 'legs', ['chair'], reg: ['ex-sit'], prog: ['ex-goblet']);
    final sit = ex('ex-sit', 'legs', ['chair']);
    final goblet = ex('ex-goblet', 'legs', ['dumbbell']);
    final press = ex('ex-press', 'legs', ['machine'], home: false);
    final jump = ex('ex-jump', 'legs', ['bodyweight'], low: false);
    final chest = ex('ex-wall', 'chest', ['wall']);
    final all = [squat, sit, goblet, press, jump, chest];

    test('home without dumbbells', () {
      final c = swapCandidates(squat, all, 'home', {'bodyweight', 'chair', 'wall'});
      expect(c.map((e) => e.id), ['ex-sit']);
    });
    test('home with dumbbells puts regressions first', () {
      final c = swapCandidates(squat, all, 'home', {'bodyweight', 'chair', 'wall', 'dumbbell'});
      expect(c.map((e) => e.id), ['ex-sit', 'ex-goblet']);
    });
    test('gym allows machines but never high impact or other muscles', () {
      final c = swapCandidates(squat, all, 'gym', {'bodyweight'});
      expect(c.map((e) => e.id).toSet(), {'ex-sit', 'ex-goblet', 'ex-press'});
    });
    test('stored swap is ignored if it is no longer allowed', () {
      final byId = {for (final e in all) e.id: e};
      expect(resolveSwap('ex-box-squat', {'ex-box-squat': 'ex-goblet'}, byId, 'home', {'bodyweight', 'chair'}), 'ex-box-squat');
      expect(resolveSwap('ex-box-squat', {'ex-box-squat': 'ex-goblet'}, byId, 'home', {'dumbbell'}), 'ex-goblet');
      expect(resolveSwap('ex-box-squat', {'ex-box-squat': 'ex-jump'}, byId, 'gym', {}), 'ex-box-squat');
    });
  });

  test('swim exercises are only in swim mode', () {
    final w = ex('ex-w', 'swim', ['pool'], home: false, measure: 'time');
    expect(exerciseAvailable(w, 'swim', {}), isTrue);
    expect(exerciseAvailable(w, 'gym', {}), isFalse);
    expect(exerciseAvailable(w, 'home', {'pool'}), isFalse);
  });

  group('database', () {
    late AppDatabase db;
    late TrainRepository repo;
    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = TrainRepository(db);
    });
    tearDown(() => db.close());

    test('session, sets, history and summary', () async {
      final id = await repo.createSession(person: 'him', mode: 'home', programId: 'p', dayIndex: 0);
      await repo.addSet(sessionId: id, exerciseId: 'ex-a', setIndex: 0, reps: 10, weightKg: 10, rir: 2);
      await repo.addSet(sessionId: id, exerciseId: 'ex-a', setIndex: 1, reps: 12, weightKg: 12, rir: 2);
      expect(await repo.historyFor('him', 'ex-a'), isEmpty); // unfinished sessions don't count
      await repo.finishSession(id, rpe: 6, note: 'ok');
      final h = await repo.historyFor('him', 'ex-a');
      expect(h.length, 1);
      expect(h.first.length, 2);
      expect(topSet(await db.select(db.workoutSets).get())?.weightKg, 12);

      final sessions = await db.select(db.workoutSessions).get();
      final sets = await db.select(db.workoutSets).get();
      final sum = summarizeWeek(mondayOf(DateTime.now()), sessions, sets);
      expect(sum.sessions, 1);
      expect(sum.volumeKg, 10 * 10 + 12 * 12);
      expect(nextDayIndex(3, sessions), 1);
      expect(exercisePoints(sessions, sets, 'ex-a').single.value, 12);
    });

    test('swim history records skipped sets as planned but not done', () async {
      final id = await repo.createSession(person: 'him', mode: 'swim');
      await repo.addSet(sessionId: id, exerciseId: 'ex-s', setIndex: 0, meters: 25);
      await repo.addSet(sessionId: id, exerciseId: 'ex-s', setIndex: 1, meters: 25);
      await repo.addSet(sessionId: id, exerciseId: 'ex-s', setIndex: 2, meters: 25, completed: false);
      await repo.finishSession(id);
      final h = await repo.swimHistory('him', 'ex-s');
      expect(h.single.plannedMeters, 75);
      expect(h.single.doneMeters, 50);
      expect(h.single.allCompleted, isFalse);
    });

    test('only one active program per person', () async {
      for (final (pid, who) in [('a', 'him'), ('b', 'him'), ('c', 'her')]) {
        await db.into(db.programs).insert(ProgramsCompanion.insert(id: pid, name: pid, mode: 'home', person: Value(who), active: Value(pid != 'b')));
      }
      await repo.setActiveProgram('him', 'b');
      final all = await db.select(db.programs).get();
      expect(all.where((p) => p.active).map((p) => p.id).toSet(), {'b', 'c'});
    });

    test('settings are stored and watched', () async {
      await repo.setSetting(kSettingSchedule, const TrainSchedule(swimDays: [2]).encode());
      expect(TrainSchedule.fromJsonString(await repo.getSetting(kSettingSchedule)).swimDays, [2]);
    });
  });

  test('seed files: parse and every referenced exercise exists', () {
    final ex = jsonDecode(File('assets/seed/exercises.json').readAsStringSync()) as List;
    final pr = jsonDecode(File('assets/seed/programs.json').readAsStringSync()) as List;
    final ids = {for (final e in ex) (e as Map)['id'] as String};
    expect(ids.length, ex.length);
    expect(ex.length, greaterThanOrEqualTo(70));
    for (final e in ex.cast<Map>()) {
      for (final r in [...(e['regressions'] as List), ...(e['progressions'] as List)]) {
        expect(ids, contains(r), reason: '${e['id']} -> $r');
      }
      expect(e['lowImpact'], isTrue);
    }
    for (final id in ['ex-water-walking', 'ex-kickboard-kicks', 'ex-pull-buoy-arms', 'ex-freestyle-laps', 'ex-breaststroke-laps', 'ex-aqua-jogging']) {
      expect(ids, contains(id));
    }
    for (final p in pr.cast<Map>()) {
      for (final d in (p['days'] as List).cast<Map>()) {
        for (final it in (d['items'] as List).cast<Map>()) {
          expect(ids, contains(it['exerciseId']), reason: '${p['id']} ${d['name']}');
        }
      }
    }
    for (final person in ['him', 'her']) {
      expect(pr.where((p) => (p as Map)['person'] == person && p['active'] == true).length, 1);
    }
  });
}
