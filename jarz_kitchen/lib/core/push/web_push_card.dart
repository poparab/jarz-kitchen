// Settings card "Reminders on this device (web)": web-push reminders for the browser / iPhone Home Screen app.
// Shown only on the web build. The VAPID key is fetched when the card opens so the Enable tap can call the
// browser straight away (iPhone only shows the permission prompt for a call made directly from a tap).
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/fmt.dart';
import '../l10n/l10n.dart';
import '../sync/backend.dart';
import '../theme/app_theme.dart';
import 'push_api.dart';
import 'push_kinds.dart';
import 'push_stub.dart' if (dart.library.js_interop) 'push_web.dart';

class WebPushCard extends ConsumerStatefulWidget {
  const WebPushCard({super.key});
  @override
  ConsumerState<WebPushCard> createState() => _WebPushCardState();
}

class _WebPushCardState extends ConsumerState<WebPushCard> {
  PushEnv _env = const PushEnv();
  bool _loading = true;
  bool _busy = false;
  String? _vapid;
  String? _error;
  List<String> _kinds = const [];
  String? _savedLang;
  PushApi? _api;
  bool _signedIn = false;

  String get _lang => context.isArabic ? 'ar' : 'en';

  PushApi? _apiOrNull() {
    final c = ref.read(backendControllerProvider.notifier).client;
    if (c == null) return null;
    return _api ??= PushApi(c);
  }

  @override
  void initState() {
    super.initState();
    _kinds = defaultPushKinds(ref.read(backendControllerProvider).person);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The app language changed: tell the server so texts arrive in the new language.
    if (!_loading && _env.subscribed && _savedLang != null && _savedLang != _lang) _saveKinds(silent: true);
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final b = ref.read(backendControllerProvider);
    _signedIn = b.ready;
    final env = PushEnv.parse(await jkPushState());
    String? vapid;
    var kinds = _kinds;
    String? savedLang = _savedLang;
    String? err;
    final api = _signedIn ? _apiOrNull() : null;
    final avail = availabilityOf(env, isWeb: kIsWeb);
    if (api != null && (avail == PushAvailability.ready || avail == PushAvailability.subscribed)) {
      try {
        vapid = await api.vapidKey();
        if (env.subscribed) {
          final mine = await api.mine();
          final here = mine.where((s) => s.endpoint == env.endpoint);
          if (here.isNotEmpty) {
            kinds = here.first.kinds;
            savedLang = here.first.lang;
          }
        }
      } catch (e) {
        err = e.toString();
      }
    }
    if (!mounted) return;
    setState(() {
      _env = env;
      _vapid = vapid;
      _kinds = kinds;
      _savedLang = savedLang;
      _error = err;
      _loading = false;
    });
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Enable: the browser call is made first, synchronously inside the tap.
  Future<void> _enable() async {
    final key = _vapid;
    final api = _apiOrNull();
    if (key == null || api == null) return;
    final lang = _lang;
    final kinds = _kinds;
    final pending = jkPushSubscribe(key); // must stay the first thing the tap does
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sub = PushSubscriptionData.parse(await pending);
      if (sub == null) throw const PushApiException('The browser returned no subscription.');
      await api.save(sub, kinds: kinds, lang: lang);
      _savedLang = lang;
      if (mounted) _snack(context.tr('Reminders are on for this device.', 'التذكيرات اتفعّلت على الجهاز ده.'));
    } catch (e) {
      if (!mounted) return;
      final denied = e.toString().contains('denied');
      _error = denied
          ? context.tr('Notifications were not allowed.', 'الإشعارات مش مسموحة.')
          : context.tr('Could not turn reminders on: $e', 'ماقدرناش نفعّل التذكيرات: $e');
    }
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  Future<void> _saveKinds({bool silent = false}) async {
    final api = _apiOrNull();
    final env = _env;
    if (api == null || !env.subscribed) return;
    final lang = _lang;
    try {
      // Re-send the subscription (the server upserts by endpoint); reading it back needs no new permission prompt.
      final sub = PushSubscriptionData.parse(await jkPushSubscribe(_vapid ?? await api.vapidKey()));
      if (sub != null) {
        await api.save(sub, kinds: _kinds, lang: lang);
        _savedLang = lang;
      }
    } catch (e) {
      if (!silent && mounted) _snack(context.tr('Could not save: $e', 'ماقدرناش نحفظ: $e'));
    }
  }

  Future<void> _toggle(String kind, bool on) async {
    final next = {..._kinds};
    on ? next.add(kind) : next.remove(kind);
    setState(() => _kinds = cleanPushKinds(next));
    await _saveKinds();
  }

  Future<void> _test() async {
    final api = _apiOrNull();
    if (api == null) return;
    setState(() => _busy = true);
    try {
      final sent = await api.test(_env.endpoint);
      if (mounted) {
        _snack(sent > 0
            ? context.tr('Test sent. It should arrive in a few seconds.', 'اتبعت اختبار. المفروض يوصل في ثواني.')
            : context.tr('The push service did not accept the test. Try Disable, then Enable.', 'خدمة الإشعارات ماقبلتش الاختبار. جرّب إيقاف ثم تفعيل.'));
      }
    } catch (e) {
      if (mounted) _snack(context.tr('Test failed: $e', 'الاختبار فشل: $e'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _disable() async {
    final api = _apiOrNull();
    setState(() => _busy = true);
    try {
      final endpoint = await jkPushUnsubscribe();
      if (api != null && endpoint.isNotEmpty) await api.remove(endpoint);
      if (mounted) _snack(context.tr('Reminders are off for this device.', 'التذكيرات اتقفلت على الجهاز ده.'));
    } catch (e) {
      if (mounted) _snack(context.tr('Could not turn off: $e', 'ماقدرناش نقفل: $e'));
    }
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  String _kindLabel(String k) {
    final t = pushTimeText(k);
    final lead = fmtInt(context, pushPrepLeadMin);
    return switch (k) {
      'dinner_setout' => context.tr("Tonight's dinner set-out ($t)", 'تجهيز عشا النهاردة ($t)'),
      'thaw' => context.tr('Move frozen bags to the fridge ($t)', 'نقل الأكياس المجمّدة للتلاجة ($t)'),
      'breakfast' => context.tr("Tomorrow's breakfast steps ($t)", 'خطوات فطار بكرة ($t)'),
      'prep_start' => context.tr('Prep starts in $lead min', 'التحضير يبدأ بعد $lead دقيقة'),
      _ => context.tr('Plan next week (Thursday $t)', 'تخطيط الأسبوع الجاي (الخميس $t)'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final avail = availabilityOf(_env, isWeb: kIsWeb);
    if (avail == PushAvailability.notWeb) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final children = <Widget>[];

    if (_loading) {
      children.add(const LinearProgressIndicator());
    } else if (!_signedIn) {
      children.add(Text(context.tr('Sign in first (Backend card above), then turn reminders on.', 'سجّل الدخول الأول (كارت الخادم فوق)، وبعدين فعّل التذكيرات.')));
    } else {
      switch (avail) {
        case PushAvailability.needsInstall:
          children.add(Text(context.tr('On iPhone, reminders only work from the Home Screen app:', 'على الآيفون، التذكيرات بتشتغل بس من أيقونة الشاشة الرئيسية:')));
          children.add(const SizedBox(height: 6));
          children.add(Text(context.tr(
              '1. In Safari tap Share.\n2. Choose Add to Home Screen.\n3. Open the app from its new icon and come back here.',
              '1. في سفاري دوس مشاركة (Share).\n2. اختار إضافة إلى الشاشة الرئيسية (Add to Home Screen).\n3. افتح التطبيق من الأيقونة الجديدة وارجع هنا.')));
        case PushAvailability.unsupported:
          children.add(Text(context.tr('This browser cannot receive web push. On iPhone you need iOS 16.4 or newer.', 'المتصفح ده مايقدرش يستقبل إشعارات الويب. على الآيفون محتاج iOS 16.4 أو أحدث.')));
        case PushAvailability.denied:
          children.add(Text(context.tr(
              'Notifications are blocked for this app. Allow them in the iPhone Settings app under Notifications > Jarz Kitchen (or the browser site settings), then reopen the app.',
              'الإشعارات متقفلة للتطبيق ده. اسمح بيها من إعدادات الآيفون > الإشعارات > Jarz Kitchen (أو إعدادات الموقع في المتصفح)، وافتح التطبيق تاني.')));
        case PushAvailability.ready:
          children.add(Text(context.tr('Get a nudge for tonight\'s set-out, thawing, tomorrow\'s breakfast and prep time.', 'خد تنبيه لتجهيز العشا، وتخرّيج الأكل من الفريزر، وفطار بكرة، وميعاد التحضير.')));
          children.add(const SizedBox(height: 8));
          children.addAll(_kindBoxes(enabled: !_busy));
          children.add(const SizedBox(height: 8));
          children.add(FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: (_busy || _vapid == null) ? null : _enable,
            icon: const Icon(Icons.notifications_active_outlined),
            label: Text(context.tr('Enable reminders', 'فعّل التذكيرات')),
          ));
        case PushAvailability.subscribed:
          children.add(Text(context.tr('Reminders are on for this device.', 'التذكيرات شغّالة على الجهاز ده.')));
          children.add(const SizedBox(height: 4));
          children.addAll(_kindBoxes(enabled: !_busy));
          children.add(const SizedBox(height: 8));
          children.add(Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _busy ? null : _test,
              icon: const Icon(Icons.send_outlined),
              label: Text(context.tr('Send a test', 'ابعت اختبار')),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _busy ? null : _disable,
              icon: const Icon(Icons.notifications_off_outlined),
              label: Text(context.tr('Disable', 'إيقاف')),
            ),
          ]));
        case PushAvailability.notWeb:
          break;
      }
    }
    if (_error != null) {
      children.add(const SizedBox(height: 8));
      children.add(Text(_error!, style: TextStyle(color: theme.colorScheme.error)));
      children.add(TextButton(onPressed: _loading ? null : _load, child: Text(context.tr('Try again', 'حاول تاني'))));
    }
    if (_busy) children.add(const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()));

    return Card(
      margin: const EdgeInsetsDirectional.only(bottom: AppSpace.m),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined),
            const SizedBox(width: 8),
            Flexible(
              child: Text(context.tr('Reminders on this device (web)', 'تذكيرات على الجهاز ده (ويب)'), style: theme.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );
  }

  List<Widget> _kindBoxes({required bool enabled}) => [
        for (final k in pushKinds)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: false,
            title: Text(_kindLabel(k)),
            value: _kinds.contains(k),
            onChanged: enabled ? (v) => _toggleOrStage(k, v ?? false) : null,
          ),
      ];

  /// Before subscribing the boxes only stage the choice; once subscribed they save to the server.
  void _toggleOrStage(String kind, bool on) {
    if (_env.subscribed) {
      _toggle(kind, on);
    } else {
      final next = {..._kinds};
      on ? next.add(kind) : next.remove(kind);
      setState(() => _kinds = cleanPushKinds(next));
    }
  }
}
