// Sign in by name: Abdelrahman or Reem, then a password (or first-time "create your password").
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sync/backend.dart';
import '../../core/theme/app_theme.dart';

String accountName(BuildContext c, HouseholdAccount a) =>
    a == HouseholdAccount.abdelrahman ? c.tr('Abdelrahman', 'عبد الرحمن') : c.tr('Reem', 'ريم');

String authErrorText(BuildContext c, String code) => switch (code) {
      AuthFailure.notConfigured => c.tr('The server is not set up yet. Check Settings, Backend and sync.', 'السيرفر لسه متظبطش. شوف الإعدادات، الخادم والمزامنة.'),
      AuthFailure.offline => c.tr('No connection to the server. Check the internet and try again.', 'مفيش اتصال بالسيرفر. اتأكد من الإنترنت وجرب تاني.'),
      AuthFailure.wrongPassword => c.tr('Wrong password. Try again.', 'كلمة المرور غلط. جرب تاني.'),
      AuthFailure.alreadyClaimed => c.tr('This account already has a password. Go back and sign in.', 'الحساب ده ليه كلمة مرور بالفعل. ارجع وسجّل الدخول.'),
      AuthFailure.weak => c.tr('Use 8 to 72 characters for the password.', 'كلمة المرور لازم تكون من 8 لـ 72 حرف.'),
      _ => c.tr('Something went wrong. Try again.', 'حصلت مشكلة. جرب تاني.'),
    };

/// Bottom sheet with the sign-in panel. Closes itself when sign-in works.
Future<void> showSignInSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.m, 0, AppSpace.m, AppSpace.l),
          child: SignInPanel(onDone: () => Navigator.of(c).pop()),
        ),
      ),
    );

class SignInPanel extends ConsumerStatefulWidget {
  const SignInPanel({super.key, this.onDone});
  final VoidCallback? onDone;

  @override
  ConsumerState<SignInPanel> createState() => _SignInPanelState();
}

class _SignInPanelState extends ConsumerState<SignInPanel> {
  HouseholdAccount? _account;
  bool? _claimed; // null while checking
  bool _busy = false;
  String? _error;
  final _pass = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _choose(HouseholdAccount a) async {
    setState(() {
      _account = a;
      _claimed = null;
      _error = null;
      _pass.clear();
      _confirm.clear();
    });
    try {
      final claimed = await ref.read(backendControllerProvider.notifier).accountClaimed(a);
      if (!mounted || _account != a) return;
      setState(() => _claimed = claimed);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _account = null;
        _error = authFailureCode(e);
      });
    }
  }

  Future<void> _submit() async {
    final a = _account;
    if (a == null || _claimed == null) return;
    final pw = _pass.text;
    if (!_claimed!) {
      if (pw.length < 8 || pw.length > 72) {
        setState(() => _error = AuthFailure.weak);
        return;
      }
      if (pw != _confirm.text) {
        setState(() => _error = 'mismatch');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final c = ref.read(backendControllerProvider.notifier);
    final err = _claimed! ? await c.signInAs(a, pw) : await c.claimAndSignIn(a, pw);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final a = _account;
    final err = _error;
    final errText = err == null ? null : (err == 'mismatch' ? context.tr('The two passwords do not match.', 'كلمتا المرور مش متطابقتين.') : authErrorText(context, err));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(a == null ? context.tr('Who are you?', 'مين حضرتك؟') : (_claimed == false ? context.tr('Create your password', 'اعمل كلمة المرور بتاعتك') : context.tr('Password', 'كلمة المرور')), style: t.titleLarge),
      const SizedBox(height: AppSpace.s),
      if (a == null)
        Row(children: [
          for (final acc in HouseholdAccount.values) ...[
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(72),
                  backgroundColor: acc == HouseholdAccount.abdelrahman ? AppColors.him : AppColors.her,
                ),
                onPressed: () => _choose(acc),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(accountName(context, acc), maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700), textAlign: TextAlign.center)),
              ),
            ),
            if (acc == HouseholdAccount.abdelrahman) const SizedBox(width: AppSpace.s),
          ],
        ])
      else ...[
        Row(children: [
          const Icon(Icons.person),
          const SizedBox(width: 8),
          Expanded(child: Text(accountName(context, a), style: t.titleMedium)),
          TextButton(onPressed: _busy ? null : () => setState(() { _account = null; _error = null; }), child: Text(context.tr('Change', 'غيّر'))),
        ]),
        if (_claimed == null)
          const Padding(padding: EdgeInsets.all(AppSpace.m), child: Center(child: CircularProgressIndicator()))
        else ...[
          if (_claimed == false)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 8),
              child: Text(context.tr('First time here. Choose a password (at least 8 characters).', 'أول مرة هنا. اختار كلمة مرور (8 حروف على الأقل).')),
            ),
          TextField(
            controller: _pass,
            obscureText: true,
            autofocus: true,
            textInputAction: _claimed! ? TextInputAction.done : TextInputAction.next,
            onSubmitted: _claimed! ? (_) => _submit() : null,
            decoration: InputDecoration(labelText: context.tr('Password', 'كلمة المرور')),
          ),
          if (_claimed == false)
            TextField(
              controller: _confirm,
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(labelText: context.tr('Confirm password', 'تأكيد كلمة المرور')),
            ),
          const SizedBox(height: AppSpace.s),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_claimed! ? context.tr('Sign in', 'تسجيل الدخول') : context.tr('Save password and sign in', 'احفظ كلمة المرور وسجّل الدخول')),
          ),
        ],
      ],
      if (errText != null)
        Padding(padding: const EdgeInsets.only(top: AppSpace.s), child: Text(errText, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    ]);
  }
}
