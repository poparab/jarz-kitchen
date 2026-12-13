// Pure formatting: quantities, share text (English / Arabic), spend summary.
import '../../core/db/database.dart';
import 'shopping_generator.dart' show normName, isAddedAfterShopping;
import '../../core/providers.dart' show addDays;

const shopLabelsEn = {
  'butcher': 'Butcher',
  'chicken_shop': 'Chicken shop',
  'fish_shop': 'Fish shop',
  'grocery': 'Grocery (Seoudi / Amazon Now)',
};
const shopLabelsAr = {
  'butcher': 'الجزار',
  'chicken_shop': 'محل الفراخ',
  'fish_shop': 'محل السمك',
  'grocery': 'السوبر ماركت (سعودي / أمازون ناو)',
};
const shopShortEn = {'butcher': 'Butcher', 'chicken_shop': 'Chicken', 'fish_shop': 'Fish', 'grocery': 'Grocery'};
const shopShortAr = {'butcher': 'جزار', 'chicken_shop': 'فراخ', 'fish_shop': 'سمك', 'grocery': 'سوبر ماركت'};

String _num(double v) {
  final r = (v * 100).round() / 100;
  if (r == r.roundToDouble()) return r.toInt().toString();
  var s = r.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  return s;
}

/// "1.5 kg", "750 g", "3 pcs". Arabic uses كجم / جم / حبة. Empty when no quantity.
String formatQty(double? qty, String? unit, {bool arabic = false}) {
  if (qty == null) return '';
  final u = (unit ?? '').toLowerCase();
  switch (u) {
    case 'g':
      if (qty >= 1000) return '${_num(qty / 1000)} ${arabic ? 'كجم' : 'kg'}';
      return '${_num(qty)} ${arabic ? 'ج' : 'g'}';
    case 'kg':
      return '${_num(qty)} ${arabic ? 'كجم' : 'kg'}';
    case 'ml':
      if (qty >= 1000) return '${_num(qty / 1000)} ${arabic ? 'لتر' : 'L'}';
      return '${_num(qty)} ${arabic ? 'مل' : 'ml'}';
    case 'l':
      return '${_num(qty)} ${arabic ? 'لتر' : 'L'}';
    case 'pc':
      return arabic ? '${_num(qty)} حبة' : '${_num(qty)} ${qty == 1 ? 'pc' : 'pcs'}';
    case 'tbsp':
      return arabic ? '${_num(qty)} معلقة كبيرة' : '${_num(qty)} tbsp';
    case 'tsp':
      return arabic ? '${_num(qty)} معلقة صغيرة' : '${_num(qty)} tsp';
    case '':
      return _num(qty);
    default:
      return '${_num(qty)} $u';
  }
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String weekLabel(DateTime weekStart, {bool arabic = false}) {
  if (arabic) return '${weekStart.day}/${weekStart.month}';
  return '${_days[weekStart.weekday - 1]} ${weekStart.day} ${_months[weekStart.month - 1]}';
}

String rangeLabel(DateTime weekStart) {
  final end = addDays(weekStart, 6);
  return '${weekLabel(weekStart)} - ${weekLabel(end)}';
}

/// Arabic name of an item: by ingredientId, else by normalized English name (keys `n:<norm>`).
String? arabicNameFor(ShoppingItem i, Map<String, String> namesAr) =>
    (i.ingredientId != null ? namesAr[i.ingredientId] : null) ?? namesAr['n:${normName(i.name)}'];

String _noteText(ShoppingItem i, bool ar) {
  if (isAddedAfterShopping(i)) return ar ? ' (اتضاف بعد الشراء)' : ' (added after shopping)';
  return (i.note ?? '').isEmpty ? '' : ' (${i.note})';
}

/// WhatsApp-ready text for one shop. Unchecked items only (what is still to buy).
String buildShareText({
  required String shop,
  required List<ShoppingItem> items,
  required DateTime weekStart,
  bool arabic = false,
  Map<String, String> namesAr = const {},
  bool includeChecked = false,
}) {
  final list = items.where((i) => includeChecked || !i.checked).toList();
  if (list.isEmpty) return '';
  final b = StringBuffer();
  if (arabic) {
    b.writeln('\u200F${shopLabelsAr[shop] ?? shop} - قائمة المشتريات (${weekLabel(weekStart, arabic: true)})');
    for (final i in list) {
      final name = arabicNameFor(i, namesAr) ?? i.name;
      final q = formatQty(i.qty, i.unit, arabic: true);
      b.writeln('\u200F• $name${q.isEmpty ? '' : ' - $q'}${_noteText(i, true)}');
    }
  } else {
    b.writeln('${shopLabelsEn[shop] ?? shop} - shopping list (${weekLabel(weekStart)})');
    for (final i in list) {
      final q = formatQty(i.qty, i.unit);
      b.writeln('- ${i.name}${q.isEmpty ? '' : ': $q'}${_noteText(i, false)}');
    }
  }
  return b.toString().trimRight();
}

/// All shops in one message.
String buildShareAll({
  required Map<String, List<ShoppingItem>> byShop,
  required DateTime weekStart,
  bool arabic = false,
  Map<String, String> namesAr = const {},
}) {
  final parts = <String>[];
  for (final e in byShop.entries) {
    final t = buildShareText(shop: e.key, items: e.value, weekStart: weekStart, arabic: arabic, namesAr: namesAr);
    if (t.isNotEmpty) parts.add(t);
  }
  return parts.join('\n\n');
}

class SpendSummary {
  final double thisWeek;
  final double lastWeek;
  final int pricedCount;
  final int totalCount;
  final Map<String, double> perShop;
  const SpendSummary({
    required this.thisWeek,
    required this.lastWeek,
    required this.pricedCount,
    required this.totalCount,
    required this.perShop,
  });
  double get delta => thisWeek - lastWeek;
}

SpendSummary spendSummary(List<ShoppingItem> thisWeek, List<ShoppingItem> lastWeek) {
  double sum(List<ShoppingItem> l) => l.where((i) => !i.deleted).fold(0.0, (a, i) => a + (i.priceEgp ?? 0));
  final live = thisWeek.where((i) => !i.deleted).toList();
  final per = <String, double>{};
  for (final i in live) {
    if (i.priceEgp != null) per[i.shop] = (per[i.shop] ?? 0) + i.priceEgp!;
  }
  return SpendSummary(
    thisWeek: sum(thisWeek),
    lastWeek: sum(lastWeek),
    pricedCount: live.where((i) => i.priceEgp != null).length,
    totalCount: live.length,
    perShop: per,
  );
}
