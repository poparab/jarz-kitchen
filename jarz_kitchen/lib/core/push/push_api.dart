// Calls the push-subscribe edge function with the signed-in user's session (supabase_flutter adds the JWT).
import 'package:supabase_flutter/supabase_flutter.dart';

import 'push_kinds.dart';

/// A subscription row of this account as the server stores it.
class RemoteSub {
  const RemoteSub(this.endpoint, this.kinds, this.lang);
  final String endpoint;
  final List<String> kinds;
  final String lang;
}

class PushApiException implements Exception {
  const PushApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PushApi {
  PushApi(this._client);
  final SupabaseClient _client;

  Future<Map<String, dynamic>> _call(String path, {Object? body, HttpMethod method = HttpMethod.post}) async {
    try {
      final res = await _client.functions.invoke('push-subscribe$path', body: body, method: method);
      final d = res.data;
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } on FunctionException catch (e) {
      final det = e.details;
      final err = det is Map ? det['error'] : null;
      final msg = err is Map ? err['message']?.toString() : null;
      throw PushApiException(msg ?? 'Request failed (${e.status})');
    }
  }

  Future<String> vapidKey() async {
    final d = await _call('/vapid', method: HttpMethod.get);
    final k = d['publicKey']?.toString() ?? '';
    if (k.isEmpty) throw const PushApiException('The server has no VAPID key yet.');
    return k;
  }

  Future<List<RemoteSub>> mine() async {
    final d = await _call('', method: HttpMethod.get);
    final list = d['subscriptions'];
    if (list is! List) return const [];
    return [
      for (final r in list.whereType<Map>())
        RemoteSub(r['endpoint']?.toString() ?? '', cleanPushKinds((r['kinds'] as List?) ?? const []), r['lang']?.toString() ?? 'en'),
    ];
  }

  Future<void> save(PushSubscriptionData sub, {required Iterable<String> kinds, required String lang}) =>
      _call('', body: sub.toRequest(kinds: kinds, lang: lang));

  Future<void> remove(String endpoint) => _call('/unsubscribe', body: {'endpoint': endpoint});

  /// Sends a test push to this device now; returns how many were delivered.
  Future<int> test(String endpoint) async {
    final d = await _call('/test', body: {'endpoint': endpoint});
    return (d['sent'] as num?)?.toInt() ?? 0;
  }
}
