// SHARED CONTRACT — app language (English / Arabic) and right-to-left layout.
//
// Usage in any widget:   Text(context.tr('Shopping list', 'قائمة التسوق'))
// Keep both strings side by side at the call site (no separate key files), so
// screens can be translated independently. Egyptian-friendly Modern Standard
// Arabic, short labels. Numbers, units (g, kg, °C) and dish names stay as stored.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/settings_repo.dart';

/// Settings key holding 'en' or 'ar'.
const appLanguageKey = 'app.language';

const supportedAppLocales = [Locale('en'), Locale('ar')];

/// The chosen app locale (defaults to English).
final appLocaleProvider = Provider<Locale>((ref) {
  final v = ref.watch(settingProvider(appLanguageKey)).value;
  return v == 'ar' ? const Locale('ar') : const Locale('en');
});

extension TrContext on BuildContext {
  bool get isArabic => Localizations.localeOf(this).languageCode == 'ar';

  /// Pick the English or Arabic string for the current app language.
  String tr(String en, String ar) => isArabic ? ar : en;
}
