// Arabic wording for messages that are produced without a BuildContext (errors, import warnings).
import 'package:flutter/widgets.dart';

import '../../core/l10n/l10n.dart';

/// Translate a known backend/import message to Arabic; unknown text is returned as is.
String localizedMessage(BuildContext c, String msg) {
  if (!c.isArabic) return msg;
  const exact = {
    'The backend returned no recipe.': 'السيرفر مرجّعش وصفة.',
    'That does not look like a web address.': 'ده شكله مش عنوان موقع.',
    'No recipe data found on that page. Connect backend in Settings to read it with AI.': 'مفيش بيانات وصفة في الصفحة دي. اربط السيرفر من الإعدادات علشان يقراها بالذكاء الاصطناعي.',
    'Could not find an "Ingredients" heading. Connect backend in Settings to read free text with AI.': 'مش لاقي عنوان "المكونات". اربط السيرفر من الإعدادات علشان يقرا النص الحر بالذكاء الاصطناعي.',
    'Connect backend in Settings': 'اربط السيرفر من الإعدادات',
    'Connect backend in Settings to read photos.': 'اربط السيرفر من الإعدادات علشان يقرا الصور.',
    'Connect backend in Settings to read this kind of input.': 'اربط السيرفر من الإعدادات علشان يقرا النوع ده من المدخلات.',
  };
  final hit = exact[msg];
  if (hit != null) return hit;
  var m = RegExp(r'^The site answered (\d+)\.$').firstMatch(msg);
  if (m != null) return 'الموقع رد بالكود ${m.group(1)}.';
  m = RegExp(r'^Contains (.+) \((.+)\): not for this household$').firstMatch(msg);
  if (m != null) return 'فيه ${m.group(1)} (${m.group(2)}): مش مناسب للبيت';
  m = RegExp(r'^Quantities are as written in the source \((.*)\)\. Scale to 3 portions\.$').firstMatch(msg);
  if (m != null) return 'الكميات زي ما هي مكتوبة في المصدر (${m.group(1)}). حوّلها لـ 3 حصص.';
  if (msg == '1 ingredient line is not in the pantry yet.') return 'سطر مكونات واحد مش في المخزن لسه.';
  m = RegExp(r'^(\d+) ingredient lines are not in the pantry yet\.$').firstMatch(msg);
  if (m != null) {
    final n = int.parse(m.group(1)!);
    return n == 2 ? 'سطرين مكونات مش في المخزن لسه.' : '$n ${n <= 10 ? 'سطور' : 'سطر'} مكونات مش في المخزن لسه.';
  }
  m = RegExp(r'^Coach unavailable: (.*)$').firstMatch(msg);
  if (m != null) return 'المدرب مش متاح: ${m.group(1)}';
  return msg;
}

/// Job status shown in the recent imports list.
String importStatus(BuildContext c, String s) => c.tr(s, switch (s) { 'ready' => 'جاهز', 'failed' => 'فشل', 'queued' => 'في الانتظار', 'processing' => 'بيتعالج', _ => s });
