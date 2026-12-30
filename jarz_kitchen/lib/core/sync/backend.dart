// Supabase configuration, auth and household lookup. Supabase is initialised lazily and only
// when a URL + anon key exist (Settings `supabase.url` / `supabase.anonKey`, or --dart-define).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'settings_repo.dart';

/// The two household sign-in accounts. Emails stay out of the UI.
enum HouseholdAccount {
  abdelrahman('abdelrahman', 'abdelrahman@kitchen.orderjarz.com', 'him'),
  reem('reem', 'reem@kitchen.orderjarz.com', 'her');

  const HouseholdAccount(this.key, this.email, this.person);
  final String key;
  final String email;
  final String person;
}

/// Sign-in problem with a stable code the UI turns into en/ar text.
class AuthFailure implements Exception {
  const AuthFailure(this.code, [this.detail]);
  static const notConfigured = 'not_configured';
  static const offline = 'offline';
  static const wrongPassword = 'wrong_password';
  static const alreadyClaimed = 'already_claimed';
  static const weak = 'weak';
  static const other = 'other';
  final String code;
  final String? detail;
}

String authFailureCode(Object e) {
  if (e is AuthFailure) return e.code;
  if (e is AuthApiException) {
    if (e.code == 'invalid_credentials' || e.statusCode == '400' || e.message.toLowerCase().contains('invalid login')) {
      return AuthFailure.wrongPassword;
    }
    return AuthFailure.other;
  }
  final t = e.toString();
  if (t.contains('SocketException') || t.contains('ClientException') || t.contains('Failed host lookup') || t.contains('XMLHttpRequest') || t.contains('AuthRetryableFetchException') || t.contains('TimeoutException')) {
    return AuthFailure.offline;
  }
  return AuthFailure.other;
}

enum BackendStatus { notConfigured, signedOut, ready, error }

class BackendConfig {
  const BackendConfig(this.url, this.anonKey);
  final String url;
  final String anonKey;
  bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}

const _defUrl = String.fromEnvironment('SUPABASE_URL');
const _defKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<BackendConfig> loadBackendConfig(SettingsRepo s) async {
  final url = (await s.get('supabase.url'))?.trim();
  final key = (await s.get('supabase.anonKey'))?.trim();
  return BackendConfig((url == null || url.isEmpty) ? _defUrl : url, (key == null || key.isEmpty) ? _defKey : key);
}

class BackendState {
  const BackendState({
    this.status = BackendStatus.notConfigured,
    this.checking = true,
    this.message,
    this.email,
    this.householdId,
    this.person,
    this.permanent = false,
  });
  final BackendStatus status;
  final bool checking;
  final String? message;
  final String? email;
  final String? householdId;
  final String? person;

  /// An error that retrying cannot fix (settings changed, account not in a household).
  final bool permanent;

  bool get ready => status == BackendStatus.ready;
}

String? _initializedWith;

const householdUserKey = 'supabase.householdUser';
const householdPersonKey = 'supabase.householdPerson';

/// The household resolved earlier for [userId], or null when it was never resolved or belongs to another account.
Future<({String householdId, String? person})?> cachedHousehold(SettingsRepo s, String userId) async {
  if (await s.get(householdUserKey) != userId) return null;
  final hid = await s.get('supabase.householdId');
  if (hid == null || hid.isEmpty) return null;
  final p = await s.get(householdPersonKey);
  return (householdId: hid, person: p == null || p.isEmpty ? null : p);
}

class BackendController extends Notifier<BackendState> {
  @override
  BackendState build() {
    Future.microtask(refresh);
    return const BackendState();
  }

  SettingsRepo get _settings => ref.read(settingsRepoProvider);

  /// The live Supabase client, or null when not initialised.
  SupabaseClient? get client {
    if (_initializedWith == null) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveConfig(String url, String anonKey) async {
    await _settings.set('supabase.url', url.trim());
    await _settings.set('supabase.anonKey', anonKey.trim());
    await refresh();
  }

  Future<void> _chain = Future.value();

  /// Re-reads config, initialises Supabase if needed and resolves session + household.
  /// Calls run one after the other (a retry can coincide with a sign-in or a resume).
  Future<void> refresh() => _chain = _chain.then((_) => _refresh());

  Future<void> _refresh() async {
    state = BackendState(status: state.status, checking: true, email: state.email, householdId: state.householdId, person: state.person);
    try {
      final cfg = await loadBackendConfig(_settings);
      if (!cfg.isConfigured) {
        state = const BackendState(status: BackendStatus.notConfigured, checking: false);
        return;
      }
      final sig = '${cfg.url}|${cfg.anonKey}';
      if (_initializedWith == null) {
        await Supabase.initialize(url: cfg.url, anonKey: cfg.anonKey);
        _initializedWith = sig;
      } else if (_initializedWith != sig) {
        state = const BackendState(
            status: BackendStatus.error,
            checking: false,
            permanent: true,
            message: 'Backend settings changed. Restart the app to apply them.');
        return;
      }
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        state = const BackendState(status: BackendStatus.signedOut, checking: false);
        return;
      }
      try {
        await _resolveHousehold(user);
      } catch (e) {
        // Offline start: reuse the household resolved earlier, but only for the very same account.
        if (authFailureCode(e) != AuthFailure.offline) rethrow;
        final cached = await cachedHousehold(_settings, user.id);
        if (cached == null) rethrow;
        state = BackendState(
            status: BackendStatus.ready, checking: false, email: user.email, householdId: cached.householdId, person: cached.person);
      }
    } catch (e) {
      state = BackendState(status: BackendStatus.error, checking: false, message: e.toString());
    }
  }

  Future<void> _resolveHousehold(User user) async {
    final c = Supabase.instance.client;
    final rows = await c.from('household_members').select('household_id, person').eq('user_id', user.id).limit(1);
    final list = rows as List;
    if (list.isEmpty) {
      state = BackendState(
          status: BackendStatus.error,
          checking: false,
          permanent: true,
          email: user.email,
          message: 'Signed in, but this account is not in a household yet. Ask the project owner to add it.');
      return;
    }
    final m = Map<String, dynamic>.from(list.first as Map);
    final hid = m['household_id'].toString();
    final person = m['person']?.toString();
    await _settings.set('supabase.householdId', hid);
    await _settings.set(householdUserKey, user.id);
    await _settings.set(householdPersonKey, person ?? '');
    if (person != null && (person == 'him' || person == 'her')) {
      // Signed in as a named person: this phone belongs to them.
      await _settings.set('device.person', person);
    }
    state = BackendState(status: BackendStatus.ready, checking: false, email: user.email, householdId: hid, person: person);
  }

  /// Whether a named account already has its password. Throws [AuthFailure] on problems.
  Future<bool> accountClaimed(HouseholdAccount account) async {
    final res = await _callClaim({'account': account.key, 'action': 'status'});
    return res['claimed'] == true;
  }

  /// First-time password setup, then signs in. Returns null on success or an [AuthFailure] code.
  Future<String?> claimAndSignIn(HouseholdAccount account, String password) async {
    try {
      await _callClaim({'account': account.key, 'action': 'set_password', 'password': password});
    } on AuthFailure catch (e) {
      return e.code;
    }
    return signInAs(account, password);
  }

  /// Signs in with a named account. Returns null on success or an [AuthFailure] code.
  Future<String?> signInAs(HouseholdAccount account, String password) async {
    final c = client;
    if (c == null) return AuthFailure.notConfigured;
    try {
      await c.auth.signInWithPassword(email: account.email, password: password);
      await refresh();
      return null;
    } catch (e) {
      return authFailureCode(e);
    }
  }

  Future<Map<String, dynamic>> _callClaim(Map<String, dynamic> body) async {
    final c = client;
    if (c == null) throw const AuthFailure(AuthFailure.notConfigured);
    try {
      final res = await c.functions.invoke('claim-account', body: body);
      final d = res.data;
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } on FunctionException catch (e) {
      if (e.status == 409) throw const AuthFailure(AuthFailure.alreadyClaimed);
      if (e.status == 400) throw const AuthFailure(AuthFailure.weak);
      throw AuthFailure(AuthFailure.other, e.details?.toString());
    } catch (e) {
      throw AuthFailure(authFailureCode(e));
    }
  }

  Future<void> signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    await refresh();
  }

}

final backendControllerProvider = NotifierProvider<BackendController, BackendState>(BackendController.new);

/// notConfigured / signedOut / ready / error.
final backendStatusProvider = Provider<BackendStatus>((ref) => ref.watch(backendControllerProvider).status);

/// Calls an Edge Function and returns its JSON body (throws on failure).
Future<Map<String, dynamic>> invokeFunction(Ref ref, String name, Map<String, dynamic> body) async {
  final c = ref.read(backendControllerProvider.notifier).client;
  if (c == null) throw StateError('Connect backend in Settings');
  final FunctionResponse res;
  try {
    res = await c.functions.invoke(name, body: body);
  } on FunctionException catch (e) {
    final details = e.details;
    final err = details is Map ? details['error'] : null;
    final msg = err is Map ? err['message']?.toString() : null;
    if (e.status == 402) throw StateError(msg ?? 'This month\'s AI budget is used up. It resets next month.');
    throw StateError(msg ?? 'Request failed (${e.status})');
  }
  final data = res.data;
  if (data is Map) return Map<String, dynamic>.from(data);
  throw StateError('Unexpected reply from $name');
}

