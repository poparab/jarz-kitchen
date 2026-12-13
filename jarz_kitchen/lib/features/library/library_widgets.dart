// Small shared widgets + formatting for the library and planner screens.
import 'package:flutter/material.dart';

import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/media/media.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../planner/rules/household_rules.dart';

const mealTypes = ['dinner', 'breakfast', 'snack', 'soup', 'side', 'drink'];
const proteinTypes = ['chicken', 'beef', 'lamb', 'fish', 'shrimp', 'seafood', 'eggs', 'legumes', 'dairy', 'mixed', 'veg'];
const difficulties = ['easy', 'medium', 'hard'];
const dishStatuses = ['active', 'keep', 'tweak', 'drop', 'want_to_try'];
const units = ['g', 'ml', 'pc', 'tbsp', 'tsp', 'to_taste'];

String label(String s) {
  final t = s.replaceAll('_', ' ');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

const _arLabels = <String, String>{
  'dinner': 'عشا', 'breakfast': 'فطار', 'lunch': 'غدا', 'snack': 'سناك', 'soup': 'شوربة', 'side': 'طبق جانبي', 'drink': 'مشروب',
  'chicken': 'فراخ', 'beef': 'لحمة', 'lamb': 'ضاني', 'fish': 'سمك', 'shrimp': 'جمبري', 'seafood': 'مأكولات بحرية',
  'eggs': 'بيض', 'legumes': 'بقوليات', 'dairy': 'ألبان', 'mixed': 'مشكل', 'veg': 'خضار',
  'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب',
  'active': 'نشط', 'keep': 'نحتفظ به', 'tweak': 'يحتاج تعديل', 'drop': 'مستبعد', 'want_to_try': 'عايزين نجربه',
  'planned': 'مخطط', 'cooked': 'اتطبخ', 'skipped': 'اتخطى', 'eaten_out': 'أكل برة',
  'him': 'عبد الرحمن', 'her': 'ريم', 'either': 'أي حد', 'friday': 'الجمعة', 'saturday': 'السبت', 'day_before': 'اليوم اللي قبله',
  'cook_day': 'يوم الطبخ', 'at_thaw': 'وقت التسييح', 'hands': 'بإيدك', 'oven': 'فرن', 'burner': 'على النار', 'passive': 'من غير مجهود',
  'sauce': 'صوص', 'dressing': 'دريسنج', 'pickle': 'مخلل', 'rub': 'تتبيلة جافة', 'crunch': 'مقرمشات', 'oil': 'زيت', 'base': 'أساس', 'marinade': 'متبل', 'garnish': 'تزيين', 'salad': 'سلطة', 'protein': 'بروتين',
  'g': 'جم', 'ml': 'مل', 'pc': 'حبة', 'tbsp': 'معلقة كبيرة', 'tsp': 'معلقة صغيرة', 'to_taste': 'على الذوق',
};

/// Like [label] but in Arabic when the app language is Arabic.
String tlabel(BuildContext c, String s) => s == 'him' || s == 'her' ? personLabelById(c, s) : (c.isArabic ? (_arLabels[s] ?? label(s)) : label(s));

/// Lowercase-friendly variant used inside sentences ("Mark cooked").
String tword(BuildContext c, String s) => s == 'him' || s == 'her' ? personLabelById(c, s) : (c.isArabic ? (_arLabels[s] ?? label(s).toLowerCase()) : label(s).toLowerCase());

/// Dish name in the app language (Arabic name when present).
String dishTitle(BuildContext c, Dish d) => c.isArabic && (d.nameAr?.isNotEmpty ?? false) ? d.nameAr! : d.name;

/// Rule issue text in the app language.
String issueText(BuildContext c, RuleIssue i) => c.isArabic ? (i.messageAr ?? i.message) : i.message;

String fmtNum(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(1);
}

/// One ingredient quantity in the app language (Arabic unit words, Latin digits).
String lineQty(BuildContext c, double? q, String? unit) {
  if (q == null) return unit == 'to_taste' ? c.tr('to taste', 'على الذوق') : '';
  if (unit == null || unit == 'to_taste' || unit.isEmpty) return fmtNum(q);
  return fmtQty(c, q, unit);
}

Color statusColor(String s) => switch (s) {
      'keep' => AppColors.herb,
      'tweak' => AppColors.saffron,
      'drop' => AppColors.chili,
      'want_to_try' => AppColors.him,
      _ => Colors.blueGrey,
    };

Color severityColor(Severity s) => switch (s) {
      Severity.block => AppColors.chili,
      Severity.warn => AppColors.saffron,
      Severity.info => Colors.blueGrey,
    };

IconData severityIcon(Severity s) => switch (s) {
      Severity.block => Icons.block,
      Severity.warn => Icons.warning_amber_rounded,
      Severity.info => Icons.info_outline,
    };

class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: c)),
      child: Text(tlabel(context, status), style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class HeatIcons extends StatelessWidget {
  final int heat;
  const HeatIcons(this.heat, {super.key});
  @override
  Widget build(BuildContext context) {
    if (heat <= 0) return Text(context.tr('mild', 'خفيف'), style: const TextStyle(fontSize: 12));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < heat.clamp(1, 3); i++) const Icon(Icons.local_fire_department, size: 16, color: AppColors.ember),
    ]);
  }
}

class IssueTile extends StatelessWidget {
  final RuleIssue issue;

  /// Optional one-tap fix: a button at the end of the tile (e.g. "Add snack").
  final String? fixLabel;
  final VoidCallback? onFix;

  /// Small line under the message, e.g. "No fix left: add a snack".
  final String? note;
  const IssueTile(this.issue, {super.key, this.fixLabel, this.onFix, this.note});
  @override
  Widget build(BuildContext context) {
    final c = severityColor(issue.severity);
    final who = issue.personId == null ? '' : '  (${tlabel(context, issue.personId!)})';
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(severityIcon(issue.severity), color: c),
      title: Text('${issueText(context, issue)}$who'),
      subtitle: onFix == null || fixLabel == null
          ? (note == null ? null : Text(note!, style: const TextStyle(fontWeight: FontWeight.w600)))
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsetsDirectional.only(end: 12)),
                onPressed: onFix,
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: Text(fixLabel!, textAlign: TextAlign.start),
              ),
            ),
    );
  }
}

class StarsRow extends StatelessWidget {
  final double? avg;
  const StarsRow(this.avg, {super.key});
  @override
  Widget build(BuildContext context) {
    if (avg == null) return Text(context.tr('unrated', 'من غير تقييم'), style: const TextStyle(fontSize: 12, color: Colors.grey));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.star, size: 16, color: AppColors.saffron),
      Text(avg!.toStringAsFixed(1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ]);
  }
}

class DishCard extends StatelessWidget {
  final Dish dish;
  final double? avgStars;
  final VoidCallback onTap;
  final Widget? trailing;
  const DishCard({super.key, required this.dish, this.avgStars, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final minutes = dish.activeMin == null ? null : context.tr('${dish.activeMin} min active', '${dish.activeMin} دقيقة شغل فعلي');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: DishPhoto(dishId: dish.id, proteinType: dish.proteinType, size: 72),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(dishTitle(context, dish), style: Theme.of(context).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (context.isArabic ? dishTitle(context, dish) != dish.name : (dish.nameAr != null && dish.nameAr!.isNotEmpty))
                  Text(context.isArabic ? dish.name : dish.nameAr!,
                      style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusPill(dish.status),
                  HeatIcons(dish.heat),
                  if (minutes != null) Text(minutes, style: const TextStyle(fontSize: 12)),
                  if (dish.tradition != null) Text(dish.tradition!, style: const TextStyle(fontSize: 12)),
                  if (dish.proteinType != null) Text(tlabel(context, dish.proteinType!), style: const TextStyle(fontSize: 12)),
                  StarsRow(avgStars),
                ]),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

/// Count of grams for a line (for nutrition math).
double? lineGrams(IngredientLine l, Ingredient? ing) {
  final q = l.qty;
  if (q == null) return null;
  switch (l.unit) {
    case 'g':
    case 'ml':
    case null:
      return q;
    case 'tbsp':
      return q * 15;
    case 'tsp':
      return q * 5;
    case 'pc':
      final g = ing?.gramsPerPiece;
      return g == null ? null : q * g;
  }
  return null;
}
