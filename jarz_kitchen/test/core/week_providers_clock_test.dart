import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/features/planner/plan_repository.dart';
import 'package:jarz_kitchen/features/shop/shop_repository.dart';

class _FakeClock extends ClockNotifier {
  _FakeClock(this.t);
  DateTime t;
  @override
  DateTime now() => t;
}

void main() {
  test(
    'plan and shop week jump to next week on Thursday without a restart',
    () {
      fakeAsync((fa) {
        final clock = _FakeClock(DateTime(2026, 12, 9, 23, 59)); // Wednesday
        final c = ProviderContainer(
          overrides: [clockProvider.overrideWith(() => clock)],
        );
        addTearDown(c.dispose);
        final ticker = ClockTicker(c.read(clockProvider.notifier))..start();
        addTearDown(ticker.stop);
        c.listen(planWeekProvider, (_, __) {});
        c.listen(shopWeekProvider, (_, __) {});
        expect(c.read(planWeekProvider), DateTime(2026, 12, 4));
        expect(c.read(shopWeekProvider), DateTime(2026, 12, 4));
        clock.t = DateTime(2026, 12, 10, 0, 0); // Thursday
        fa.elapse(const Duration(minutes: 1));
        expect(c.read(planWeekProvider), DateTime(2026, 12, 11));
        expect(c.read(shopWeekProvider), DateTime(2026, 12, 11));
      });
    },
  );
}
