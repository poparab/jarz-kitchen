import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/push/push_kinds.dart';

void main() {
  test('defaults: Reem has no weekly planning nudge, him has everything', () {
    expect(defaultPushKinds('her'), ['dinner_setout', 'thaw', 'breakfast', 'prep_start']);
    expect(defaultPushKinds('him'), pushKinds);
    expect(defaultPushKinds(null), pushKinds);
  });

  test('cleanPushKinds drops unknown kinds and duplicates, keeps display order', () {
    expect(cleanPushKinds(['plan_week', 'x', 'thaw', 'thaw', 3, null]), ['thaw', 'plan_week']);
    expect(cleanPushKinds(const []), isEmpty);
  });

  test('PushEnv.parse is tolerant', () {
    final e = PushEnv.parse('{"supported":true,"standalone":true,"ios":true,"permission":"granted","subscribed":true,"endpoint":"https://x"}');
    expect([e.supported, e.standalone, e.ios, e.permission, e.subscribed, e.endpoint], [true, true, true, 'granted', true, 'https://x']);
    expect(PushEnv.parse('not json').supported, false);
    expect(PushEnv.parse('[]').permission, 'unsupported');
    expect(PushEnv.parse(null).subscribed, false);
  });

  test('availability: iPhone tab needs install, then permission and subscription states', () {
    PushAvailability a(PushEnv e, {bool web = true}) => availabilityOf(e, isWeb: web);
    expect(a(const PushEnv(), web: false), PushAvailability.notWeb);
    expect(a(const PushEnv(ios: true, standalone: false)), PushAvailability.needsInstall);
    expect(a(const PushEnv(ios: false, supported: false)), PushAvailability.unsupported);
    expect(a(const PushEnv(ios: true, standalone: true, supported: true, permission: 'denied')), PushAvailability.denied);
    expect(a(const PushEnv(ios: true, standalone: true, supported: true, permission: 'default')), PushAvailability.ready);
    expect(a(const PushEnv(supported: true, permission: 'granted', subscribed: true)), PushAvailability.subscribed);
    expect(a(const PushEnv(supported: true, permission: 'granted', subscribed: false)), PushAvailability.ready);
  });

  test('PushSubscriptionData parses PushSubscription.toJSON and builds the request', () {
    final s = PushSubscriptionData.parse('{"endpoint":"https://web.push.apple.com/x","expirationTime":null,"keys":{"p256dh":"P","auth":"A"}}')!;
    expect(s.toRequest(kinds: ['thaw', 'nope', 'dinner_setout'], lang: 'ar'), {
      'endpoint': 'https://web.push.apple.com/x',
      'keys': {'p256dh': 'P', 'auth': 'A'},
      'kinds': ['dinner_setout', 'thaw'],
      'lang': 'ar',
    });
    expect(s.toRequest(kinds: const [], lang: 'fr')['lang'], 'en');
    expect(PushSubscriptionData.parse('{"endpoint":"https://x","keys":{}}'), isNull);
    expect(PushSubscriptionData.parse('oops'), isNull);
    expect(PushSubscriptionData.parse(''), isNull);
  });
}
