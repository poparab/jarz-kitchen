import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/l10n/fmt.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/push/push_kinds.dart';
import 'package:jarz_kitchen/core/rules/portions.dart';
import 'package:jarz_kitchen/core/serial_queue.dart';
import 'package:jarz_kitchen/core/widgets/tap_guard.dart';

class _FakeClock extends ClockNotifier {
  _FakeClock(this.t);
  DateTime t;
  @override
  DateTime now() => t;
}

Widget _app(Locale l, Widget child) => MaterialApp(
      locale: l,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    );

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  group('OnceGuard', () {
    test('second call is ignored while the first runs', () async {
      final g = OnceGuard();
      var n = 0;
      final gate = Completer<void>();
      final first = g.run(() async {
        n++;
        await gate.future;
      });
      expect(g.running, isTrue);
      await g.run(() async => n++);
      expect(n, 1);
      gate.complete();
      await first;
      expect(g.running, isFalse);
      await g.run(() async => n++);
      expect(n, 2);
    });

    test('opens again after a throw', () async {
      final g = OnceGuard();
      await expectLater(g.run(() async => throw StateError('x')), throwsStateError);
      expect(g.running, isFalse);
    });
  });

  group('CoalescingGuard', () {
    test('a call during a pass is re-run once after it, not dropped', () async {
      final g = CoalescingGuard();
      var n = 0;
      final gate = Completer<void>();
      final first = g.run(() async {
        n++;
        if (n == 1) await gate.future;
      });
      final b = g.run(() async => n++);
      final c = g.run(() async => n++); // coalesces with b
      expect(n, 1);
      gate.complete();
      await Future.wait([first, b, c]);
      expect(n, 2);
      expect(g.running, isFalse);
    });
  });

  testWidgets('popOnce pops one route on a double tap', (t) async {
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: key, home: const Text('root')));
    key.currentState!.push(MaterialPageRoute<void>(
      builder: (c) => Scaffold(body: TextButton(onPressed: () => popOnce(c), child: const Text('close'))),
    ));
    await t.pumpAndSettle();
    final ctx = t.element(find.text('close'));
    popOnce(ctx);
    popOnce(ctx); // second tap before the route animation finished
    await t.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
    expect(key.currentState!.canPop(), isFalse);
  });

  test('SerialQueue runs jobs in order and survives an error', () async {
    final q = SerialQueue();
    final log = <String>[];
    final a = q.run(() async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      log.add('a');
      return 1;
    });
    final b = q.run<int>(() async {
      log.add('b');
      throw StateError('boom');
    });
    final c = q.run(() async {
      log.add('c');
      return 3;
    });
    expect(await a, 1);
    await expectLater(b, throwsStateError);
    expect(await c, 3);
    expect(log, ['a', 'b', 'c']);
  });

  group('clock', () {
    test('ticker refreshes each minute and the day rolls over', () {
      fakeAsync((fa) {
        final clock = _FakeClock(DateTime(2026, 12, 9, 23, 59));
        final c = ProviderContainer(overrides: [clockProvider.overrideWith(() => clock)]);
        addTearDown(c.dispose);
        final days = <DateTime>[];
        c.listen(todayProvider, (_, n) => days.add(n), fireImmediately: true);
        final ticker = ClockTicker(c.read(clockProvider.notifier))..start();
        addTearDown(ticker.stop);
        expect(c.read(clockProvider), DateTime(2026, 12, 9, 23, 59));
        clock.t = DateTime(2026, 12, 10, 0, 0);
        fa.elapse(const Duration(minutes: 1));
        expect(c.read(clockProvider), DateTime(2026, 12, 10, 0, 0));
        expect(days, [DateTime(2026, 12, 9), DateTime(2026, 12, 10)]);
        // same day: no new notification
        clock.t = DateTime(2026, 12, 10, 8, 0);
        fa.elapse(const Duration(minutes: 1));
        expect(days.length, 2);
      });
    });

    test('refresh (app resume) updates at once', () {
      final clock = _FakeClock(DateTime(2026, 12, 9, 10, 0));
      final c = ProviderContainer(overrides: [clockProvider.overrideWith(() => clock)]);
      addTearDown(c.dispose);
      expect(c.read(clockProvider).hour, 10);
      clock.t = DateTime(2026, 12, 9, 15, 30);
      c.read(clockProvider.notifier).refresh();
      expect(c.read(clockProvider), DateTime(2026, 12, 9, 15, 30));
    });

  });

  group('fmt', () {
    testWidgets('fmtQty Arabic words, Latin digits, LRM wrapped', (t) async {
      late BuildContext ctx;
      await t.pumpWidget(_app(const Locale('ar'), Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      expect(fmtQty(ctx, 250, 'g'), '‎250 ج‎');
      expect(fmtQty(ctx, 2.5, 'tbsp'), '‎2.5 معلقة كبيرة‎');
      expect(fmtQty(ctx, 3, 'pc'), '‎3 حبة‎');
      expect(fmtList(ctx, ['a', 'b']), 'a، b');
      expect(fmtInt(ctx, 1282.2), '1,282');
      expect(fmtDate(ctx, 'EEE d MMM', DateTime(2026, 12, 11), now: DateTime(2026, 12, 12)), isNot(matches(RegExp('[٠-٩]'))));
      expect(fmtTime(ctx, DateTime(2026, 1, 1, 7, 5)), '07:05');
    });

    testWidgets('fmtQty English', (t) async {
      late BuildContext ctx;
      await t.pumpWidget(_app(const Locale('en'), Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      expect(fmtQty(ctx, 250, 'g'), '250 g');
      expect(fmtList(ctx, ['a', 'b']), 'a, b');
      expect(fmtDate(ctx, 'd MMM', DateTime(2025, 1, 2), now: DateTime(2026, 12, 12)), '2 Jan 2025');
    });
  });

  test('ComponentPrep.session round-trips and is absent by default', () {
    final p = ComponentPrep.fromJson({'session': 'saturday'});
    expect(p.session, 'saturday');
    expect(p.toJson()['session'], 'saturday');
    expect(const ComponentPrep().toJson().containsKey('session'), isFalse);
    expect(ComponentPrep.parse('{}').session, isNull);
  });

  test('newId stays unique', () => expect(newId() == newId(), isFalse));

  test('constants replace literals: carb-day cap and reminder times (W4-23)', () {
    expect(minCarbDays, 2);
    expect(maxCarbDays, 3);
    expect(pushTimeText('dinner_setout'), '17:00');
    expect(pushTimeText('thaw'), '21:00');
    expect(pushTimeText('plan_week'), '19:00');
    expect(pushPrepLeadMin, 30);
  });
}
