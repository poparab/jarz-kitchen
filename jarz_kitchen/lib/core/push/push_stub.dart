// Non-web builds (Android app, flutter test): web push does not exist here.
Future<String> jkPushState() async => '{"supported":false}';
Future<String> jkPushSubscribe(String vapidKey) async => throw UnsupportedError('Web push is only available in the web app.');
Future<String> jkPushUnsubscribe() async => '';
