import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/seeder.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/router.dart';
import 'package:jarz_kitchen/features/freezer/freezer_logic.dart';
import 'package:jarz_kitchen/features/freezer/freezer_repository.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart';
import 'package:jarz_kitchen/features/prep/prep_repository.dart';
import 'package:jarz_kitchen/features/track/track_repository.dart';
import 'package:jarz_kitchen/features/train/train_repository.dart' show TrainRepository;
import 'package:jarz_kitchen/core/l10n/l10n.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';

void _log(String m) => File('build/smoke.log').writeAsStringSync('$m\n', mode: FileMode.append);

Future<void> _populate(AppDatabase db, String lang) async {
  _log('populate start');
  await seedIfEmpty(db);
  final fri = prepWeekStart(today());
  _log('seeded');
  final draft = await draftWeek(db, fri);
  await PlanRepository(db).applyDraft(draft);
  for (var i = 0; i < 6; i++) {
    await saveWeighIn(db, 'him', 148 - i * 0.7, waistCm: 140.0 - i, day: dateOnly(DateTime.now().subtract(Duration(days: 7 * (5 - i)))));
    await saveWeighIn(db, 'her', 74 - i * 0.3, day: dateOnly(DateTime.now().subtract(Duration(days: 7 * (5 - i)))));
  }
  final dishes = await db.select(db.dishes).get();
  final dinners = dishes.where((d) => d.mealType == 'dinner').take(4).toList();
  for (final d in dinners) {
    await saveRating(db, d.id, 'him', d == dinners.first ? 'drop' : 'keep');
    await saveRating(db, d.id, 'her', 'tweak', note: 'less salt');
  }
  final tomorrow = dateOnly(DateTime.now().add(const Duration(days: 1)));
  await FreezerRepository(db).insertNew(NewBag(
    dishId: dinners.first.id,
    label: dinners.first.name,
    protein: 'chicken',
    treatment: 'tandoori',
    split: '500/250',
    atThaw: 'lemon',
    cookDay: tomorrow,
    packedOn: dateOnly(DateTime.now()),
    useBy: tomorrow.add(const Duration(days: 60)),
    location: 'freezer',
    status: 'frozen',
  ));
  _log('plan+rate+freezer done');
  final repo = PrepRepository(db);
  await repo.buildAndSave(weekStart: fri, kind: 'friday', reminders: false);
  await repo.buildAndSave(weekStart: fri, kind: 'saturday', reminders: false);
  await repo.buildAndSave(weekStart: fri, kind: 'midweek', reminders: false);
  await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
        id: 'smoke-batch',
        componentId: 'cmp-smoke',
        name: 'Smoke chimichurri base',
        madeOn: dateOnly(DateTime.now()),
        useBy: dateOnly(DateTime.now()).add(const Duration(days: 1)),
        qty: 300,
        qtyLeft: 220,
      ));
  _log('prep done');
  final tr = TrainRepository(db);
  final sid = await tr.createSession(person: 'him', mode: 'home', programId: 'prog-him-home', dayIndex: 0);
  final ex = await db.select(db.exercises).get();
  for (var i = 0; i < 3 && i < ex.length; i++) {
    await tr.addSet(sessionId: sid, exerciseId: ex[i].id, setIndex: i, reps: 10, weightKg: 8, rir: 2);
  }
  await tr.finishSession(sid, rpe: 6);
  await setSetting(db, 'device.person', 'him');
  await setSetting(db, 'train.schedule', '{"swimDays":[2,5],"gymDays":[1],"homeDays":[3,7]}');
  await setSetting(db, appLanguageKeyForTest, lang);
}

class _TestApp extends ConsumerWidget {
  const _TestApp();
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        routerConfig: appRouter,
        locale: ref.watch(appLocaleProvider),
        supportedLocales: supportedAppLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

const appLanguageKeyForTest = 'app.language';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sizes = {'phone': const Size(390, 844), 'tablet': const Size(1280, 800)};
  for (final lang in ['en', 'ar']) {
    for (final e in sizes.entries) {
      testWidgets('all screens ${e.key} $lang', timeout: const Timeout(Duration(minutes: 3)), (tester) async {
        tester.view.physicalSize = e.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        late AppDatabase db;
        late String dinnerId;
        await tester.runAsync(() async {
          db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
          await _populate(db, lang);
          dinnerId = (await (db.select(db.dishes)..where((d) => d.mealType.equals('dinner'))).get()).first.id;
        });

        final errors = <String>[];
        final oldHandler = FlutterError.onError;
        var current = '';
        FlutterError.onError = (d) {
          final loc = d.toString().split(String.fromCharCode(10)).where((l) => l.contains('/lib/')).take(2).join(' | ');
          final s = '${d.exceptionAsString().split('\n').first} @ $loc';
          errors.add('[$current ${e.key} $lang] ${s.length > 700 ? s.substring(0, 700) : s}');
        };

        await tester.pumpWidget(ProviderScope(
          overrides: [dbProvider.overrideWithValue(db)],
          child: const _TestApp(),
        ));
        await _settle(tester);
        _log('app pumped');

        final routes = [
          '/',
          '/plan',
          '/kitchen',
          '/train',
          '/track',
          '/library',
          '/library/dish/$dinnerId',
          '/library/edit/new',
          '/library/edit/$dinnerId',
          '/shop',
          '/cook/$dinnerId',
          '/prep',
          '/freezer',
          '/prep-fridge',
          '/train/session/new?mode=home',
          '/train/session/new?mode=gym',
          '/train/session/new?mode=swim',
          '/discover',
          '/coach',
          '/settings',
        ];
        for (final r in routes) {
          current = r;
          _log('route $r');
          try {
            appRouter.go(r);
            await _settle(tester);
          } catch (ex) {
            errors.add('[$r ${e.key} $lang] THROWN $ex');
          }
          Object? t;
          while ((t = tester.takeException()) != null) {
            errors.add('[$r ${e.key} $lang] $t'.split('\n').first);
          }
        }

        appRouter.go('/');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.runAsync(() => db.close());
        FlutterError.onError = oldHandler;
        File('build/smoke_errors_${e.key}_$lang.txt').writeAsStringSync(errors.toSet().join('\n'));
        expect(errors.toSet().toList(), isEmpty, reason: errors.toSet().join('\n'));
      });
    }
  }
}
