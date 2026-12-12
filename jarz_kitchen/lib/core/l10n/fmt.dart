// SHARED CONTRACT (interface I4) — numbers, dates, lists and quantities in the app language.
//
// House rule (E22): Latin digits everywhere (the household reads Latin), Arabic month and day
// names, Arabic unit words, '، ' between list items in Arabic.
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'l10n.dart';

export 'person_names.dart' show personLabel, personLabelById;

const _lrm = '‎';

/// A whole number with thousands separators and Latin digits ("1,282"); rounds to the nearest.
String fmtInt(BuildContext context, num n) => NumberFormat('#,##0', 'en').format(n.round());

String _num(num n) {
  final r = n.round();
  final whole = (n - r).abs() < 0.05;
  final f = NumberFormat(whole ? '0' : '0.#', 'en');
  return f.format(whole ? r : n);
}

/// Date formatted with the app language (weekday and month names in Arabic, Latin digits).
/// A pattern with a month but no year gets the year appended when [d] is not in the current year.
String fmtDate(BuildContext context, String pattern, DateTime d, {DateTime? now}) {
  final withYear = pattern.contains('M') && !pattern.contains('y') && d.year != (now ?? DateTime.now()).year;
  final tag = Localizations.localeOf(context).languageCode == 'ar' ? 'ar' : 'en_US';
  final s = DateFormat(withYear ? '$pattern y' : pattern, tag).format(d);
  return _latinDigits(s);
}

/// Time of day, 24-hour ("19:30"), Latin digits.
String fmtTime(BuildContext context, DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Joins items with ', ' (English) or '، ' (Arabic).
String fmtList(BuildContext context, Iterable<String> items) => items.join(context.isArabic ? '، ' : ', ');

const _unitsAr = <String, String>{
  'g': 'ج',
  'kg': 'كجم',
  'ml': 'مل',
  'l': 'لتر',
  'pc': 'حبة',
  'piece': 'حبة',
  'tsp': 'معلقة صغيرة',
  'tbsp': 'معلقة كبيرة',
  'clove': 'فص',
  'cloves': 'فص',
  'bunch': 'ربطة',
  'cup': 'كوب',
  'can': 'علبة',
  'pack': 'عبوة',
  'min': 'د',
};

/// "250 g" / "٢٥٠" never: Latin digits, and in Arabic the unit word ("250 ج"), wrapped in
/// left-to-right marks so the number and the unit stay in order inside right-to-left text.
String fmtQty(BuildContext context, num qty, String unit) {
  final n = _num(qty);
  final u = unit.trim();
  if (!context.isArabic) return u.isEmpty ? n : '$n $u';
  final key = u.toLowerCase();
  final word = _unitsAr[key] ?? u;
  return word.isEmpty ? '$_lrm$n$_lrm' : '$_lrm$n $word$_lrm';
}

String _latinDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final i = ar.indexOf(c);
    b.write(i >= 0 ? '$i' : c);
  }
  return b.toString();
}
