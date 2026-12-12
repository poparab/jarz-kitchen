// Web build: talks to the `window.jkPush` bridge defined in web/index.html (dart:js_interop, no packages).
import 'dart:js_interop';

@JS('jkPush.state')
external JSPromise<JSString> _state();
@JS('jkPush.subscribe')
external JSPromise<JSString> _subscribe(JSString vapidKey);
@JS('jkPush.unsubscribe')
external JSPromise<JSString> _unsubscribe();

/// JSON of {supported, standalone, ios, permission, subscribed, endpoint}.
Future<String> jkPushState() async {
  try {
    return (await _state().toDart).toDart;
  } catch (_) {
    return '{"supported":false}';
  }
}

/// Asks for notification permission and subscribes; resolves to PushSubscription.toJSON() as text.
/// Call it straight from a button handler (before any `await`): iPhone only allows the permission prompt from a tap.
/// Throws when the user denies ('denied') or the browser refuses.
Future<String> jkPushSubscribe(String vapidKey) async => (await _subscribe(vapidKey.toJS).toDart).toDart;

/// Removes the browser subscription; resolves to its endpoint ('' when there was none).
Future<String> jkPushUnsubscribe() async => (await _unsubscribe().toDart).toDart;
