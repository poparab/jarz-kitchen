// Supabase configuration, auth and household lookup. Supabase is initialised lazily and only
// when a URL + anon key exist (Settings `supabase.url` / `supabase.anonKey`, or --dart-define).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'settings_repo.dart';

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
  });
  final BackendStatus status;
  final bool checking;
  final String? message;
  final String? email;
  final String? householdId;
  final String? person;

  bool get ready => status == BackendStatus.ready;
}

String? _initializedWith;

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

  /// Re-reads config, initialises Supabase if needed and resolves session + household.
  Future<void> refresh() async {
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
            status: BackendStatus.error, checking: false, message: 'Backend settings changed. Restart the app to apply them.');
        return;
      }
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        state = const BackendState(status: BackendStatus.signedOut, checking: false);
        return;
      }
      await _resolveHousehold(user);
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
          email: user.email,
          message: 'Signed in, but this account is not in a household yet. Ask the project owner to add it.');
      return;
    }
    final m = Map<String, dynamic>.from(list.first as Map);
    final hid = m['household_id'].toString();
    final person = m['person']?.toString();
    await _settings.set('supabase.householdId', hid);
    if (person != null && (await _settings.get('device.person')) == null) {
      await _settings.set('device.person', person);
    }
    state = BackendState(status: BackendStatus.ready, checking: false, email: user.email, householdId: hid, person: person);
  }

  Future<String?> signIn(String email, String password) async {
    try {
      await Supabase.instance.client.auth.signInWithPassword(email: email.trim(), password: password);
      await refresh();
      return null;
    } catch (e) {
      return _friendly(e);
    }
  }

  Future<String?> signUp(String email, String password) async {
    try {
      final res = await Supabase.instance.client.auth.signUp(email: email.trim(), password: password);
      if (res.session == null) return 'Account created. Confirm the email, then sign in.';
      await refresh();
      return null;
    } catch (e) {
      return _friendly(e);
    }
  }

  Future<void> signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    await refresh();
  }

  String _friendly(Object e) => e is AuthException ? e.message : e.toString();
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

