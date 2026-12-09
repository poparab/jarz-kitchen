// Arabic wording for the Train screens (English constants stay in train_models.dart).
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import 'train_models.dart';

String doctorNotice(BuildContext c) => c.tr(
    kDoctorNotice,
    'استشير دكتورك قبل ما تبدأ، خصوصا لو عندك ضغط عالي أو مقدمات سكر أو مشكلة في القلب أو المفاصل أو التنفس. '
        'ابدأ بسهولة: لازم تقدر تتكلم طول التمرين، ومتوصلش لحد الفشل أبدا.');

String stopRules(BuildContext c) => c.tr(
    kStopRules,
    'وقّف وارتاح فورا لو حسيت بألم أو ضغط في الصدر أو دوخة أو إغماء أو ضيق نفس غير عادي أو ألم في مفصل أو خفقان. '
        'ولو مهداش بسرعة اطلب رعاية طبية.');

String exhaleCue(BuildContext c) => c.tr(kExhaleCue, 'اطلع النفس مع المجهود. متحبسش نفسك أبدا.');

String modeLabelTr(BuildContext c, String m) => c.tr(modeLabel(m), switch (m) { 'home' => 'البيت', 'gym' => 'الجيم', 'swim' => 'سباحة', 'rest' => 'راحة', _ => m });

String equipLabel(BuildContext c, String item) => c.tr(
    item.isEmpty ? item : item[0].toUpperCase() + item.substring(1),
    const {'band': 'استك مقاومة', 'dumbbell': 'دمبل', 'bench': 'بنش', 'bodyweight': 'وزن الجسم', 'chair': 'كرسي', 'wall': 'حيطة', 'mat': 'مرتبة تمرين'}[item] ?? item);

String weekdayShort(BuildContext c, int d) => DateFormat('E', Localizations.localeOf(c).toLanguageTag()).format(DateTime(2024, 1, d));

/// Exercise name in the app language (Arabic when available), [fallback] if [e] is null.
String exName(BuildContext c, Exercise? e, [String fallback = '']) {
  if (e == null) return fallback;
  return c.isArabic && (e.nameAr?.isNotEmpty ?? false) ? e.nameAr! : e.name;
}
