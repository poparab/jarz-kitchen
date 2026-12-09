// Biometric app lock (Android). Off by default, hidden on web, and every plugin call is guarded so a
// missing plugin (tests, unsupported device) simply means "no lock".
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sync/settings_repo.dart';
import '../../core/theme/app_theme.dart';

const biometricSettingKey = 'security.biometric';

/// Lock again after the app was in the background for longer than this.
const lockAfterBackground = Duration(minutes: 2);

/// True when this device can authenticate with biometrics or its PIN/pattern. Never throws.
Future<bool> deviceSupportsLock() async {
  if (kIsWeb) return false;
  try {
    return await LocalAuthentication().isDeviceSupported();
  } catch (_) {
    return false;
  }
}

/// Shows the system prompt (biometrics, device PIN as fallback). Never throws.
Future<bool> authenticateUser(String reason) async {
  if (kIsWeb) return false;
  try {
    return await LocalAuthentication().authenticate(localizedReason: reason, biometricOnly: false);
  } catch (_) {
    return false;
  }
}

final lockSupportedProvider = FutureProvider<bool>((ref) => deviceSupportsLock());

/// Covers the app with a lock screen at cold start and after a long time in the background.
class AppLock extends ConsumerStatefulWidget {
  const AppLock({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLock> createState() => _AppLockState();
}

class _AppLockState extends ConsumerState<AppLock> with WidgetsBindingObserver {
  // Starts locked on a real device until the setting is read; web never locks.
  bool _locked = !kIsWeb;
  bool _authenticating = false;
  bool _startupChecked = false;
  DateTime? _pausedAt;

  bool get _enabled => ref.read(settingValueProvider(biometricSettingKey)).value == 'true';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb || _authenticating) return;
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final at = _pausedAt;
      _pausedAt = null;
      if (at != null && _enabled && DateTime.now().difference(at) > lockAfterBackground) {
        setState(() => _locked = true);
        _prompt();
      }
    }
  }

  Future<void> _prompt() async {
    if (_authenticating || !mounted) return;
    _authenticating = true;
    final reason = context.tr('Unlock Jarz Kitchen', 'افتح Jarz Kitchen');
    final ok = await authenticateUser(reason);
    // Let the resume event caused by the system dialog pass before listening again.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _authenticating = false;
    if (!mounted) return;
    if (ok) {
      setState(() => _locked = false);
    } else if (!await deviceSupportsLock()) {
      // The device lock was removed: do not trap the user out of the app.
      await ref.read(settingsRepoProvider).set(biometricSettingKey, 'false');
      if (mounted) setState(() => _locked = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(settingValueProvider(biometricSettingKey));
    if (!kIsWeb && !_startupChecked && !setting.isLoading) {
      _startupChecked = true;
      if (setting.value == 'true') {
        WidgetsBinding.instance.addPostFrameCallback((_) => _prompt());
      } else {
        _locked = false;
      }
    }
    // Turning the lock off while locked (should not happen) or on web never leaves a cover up.
    final locked = _locked && !kIsWeb && (setting.isLoading || setting.value == 'true');
    return Stack(children: [
      Positioned.fill(child: IgnorePointer(ignoring: locked, child: widget.child)),
      if (locked) Positioned.fill(child: _LockScreen(loading: setting.isLoading, onUnlock: _prompt)),
    ]);
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.loading, required this.onUnlock});
  final bool loading;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cream,
      child: SafeArea(
        child: Center(
          child: loading
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.lock_outline, size: 72, color: AppColors.charcoal),
                    const SizedBox(height: AppSpace.m),
                    Text('Jarz Kitchen', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: AppColors.charcoal)),
                    const SizedBox(height: AppSpace.l),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(220, 64)),
                      onPressed: onUnlock,
                      icon: const Icon(Icons.fingerprint),
                      label: Text(context.tr('Unlock', 'افتح')),
                    ),
                  ]),
                ),
        ),
      ),
    );
  }
}
