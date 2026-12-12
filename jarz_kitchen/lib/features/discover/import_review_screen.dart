import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import 'discover_i18n.dart';
import 'discover_repository.dart';
import 'import_draft.dart';

/// Review and fix an imported / scouted draft, then save it as "want to try".
class ImportReviewScreen extends ConsumerStatefulWidget {
  const ImportReviewScreen({super.key, required this.draft, this.jobId, this.source = 'imported'});
  final ImportDraft draft;
  final String? jobId;
  final String source;

  @override
  ConsumerState<ImportReviewScreen> createState() => _ImportReviewScreenState();
}

class _ImportReviewScreenState extends ConsumerState<ImportReviewScreen> {
  late final ImportDraft d = widget.draft;
  late final TextEditingController _name = TextEditingController(text: d.name);
  late final TextEditingController _steps = TextEditingController(text: d.steps.join('\n'));
  List<IngredientRef> _pantry = const [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(discoverRepositoryProvider).pantry().then((p) {
      if (mounted) setState(() => _pantry = p);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _steps.dispose();
    super.dispose();
  }

  void _sync() {
    d.name = _name.text;
    d.steps = _steps.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    d.warnings = const [];
    d.refresh(_pantry);
  }

  Future<void> _editLine(int i) async {
    final cur = d.lines[i].line;
    final name = TextEditingController(text: cur.name);
    final qty = TextEditingController(text: cur.qty == null ? '' : '${cur.qty}');
    final unit = TextEditingController(text: cur.unit ?? '');
    String? pantryId = cur.ingredientId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('Ingredient', 'المكوّن')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: InputDecoration(labelText: context.tr('Name', 'الاسم'))),
            Row(children: [
              Expanded(child: TextField(controller: qty, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('Quantity', 'الكمية')))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: unit, decoration: InputDecoration(labelText: context.tr('Unit (g, ml, pc...)', 'الوحدة (جم، مل، حبة...)')))),
            ]),
            const SizedBox(height: 12),
            Autocomplete<IngredientRef>(
              displayStringForOption: (o) => o.nameEn,
              optionsBuilder: (v) {
                final q = v.text.toLowerCase();
                if (q.isEmpty) return const Iterable<IngredientRef>.empty();
                return _pantry.where((p) => p.nameEn.toLowerCase().contains(q) || (p.nameAr ?? '').contains(q)).take(8);
              },
              onSelected: (o) => pantryId = o.id,
              fieldViewBuilder: (c, ctrl, focus, _) {
                if (ctrl.text.isEmpty && pantryId != null) {
                  final m = _pantry.where((p) => p.id == pantryId);
                  if (m.isNotEmpty) ctrl.text = m.first.nameEn;
                }
                return TextField(controller: ctrl, focusNode: focus, decoration: InputDecoration(labelText: context.tr('Pantry item (type to match)', 'مكوّن من المخزن (اكتب علشان يتطابق)')));
              },
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => popOnce(c, false), child: Text(context.tr('Cancel', 'إلغاء'))),
          FilledButton(onPressed: () => popOnce(c, true), child: Text(context.tr('Done', 'تم'))),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        d.lines[i].line = copyLine(cur, name: name.text.trim(), qty: double.tryParse(qty.text), unit: unit.text.trim().isEmpty ? null : unit.text.trim(), ingredientId: pantryId);
        _sync();
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    _sync();
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final text = context.tr('Saved "${d.name}" to Want to try', 'اتحفظ "${d.name}" في عايزين نجرب');
    try {
      await ref.read(discoverRepositoryProvider).saveDraft(d, jobId: widget.jobId, source: widget.source);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      rethrow;
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(text)));
    popOnce(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Review recipe', 'راجع الوصفة'))),
      body: ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
        TextField(controller: _name, decoration: InputDecoration(labelText: context.tr('Dish name', 'اسم الطبق')), onChanged: (_) => setState(_sync)),
        const SizedBox(height: 12),
        if (d.warnings.isNotEmpty)
          Card(
            color: cs.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Icon(Icons.warning_amber, color: cs.onErrorContainer), const SizedBox(width: 8), Text(context.tr('Check before saving', 'راجع قبل ما تحفظ'), style: TextStyle(fontWeight: FontWeight.w700, color: cs.onErrorContainer))]),
                for (final w in d.warnings) Padding(padding: const EdgeInsetsDirectional.only(top: 4), child: Text('• ${localizedMessage(context, w)}', style: TextStyle(color: cs.onErrorContainer))),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Text(context.tr('Ingredients', 'المكونات'), style: Theme.of(context).textTheme.titleMedium),
        if (d.lines.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(context.tr('No ingredient lines found.', 'مفيش سطور مكونات.'))),
        for (var i = 0; i < d.lines.length; i++)
          ListTile(
            minVerticalPadding: 12,
            leading: Icon(d.lines[i].matched ? Icons.check_circle : Icons.help_outline, color: d.lines[i].matched ? cs.primary : cs.error),
            title: Text(d.lines[i].line.name),
            subtitle: Text([
              if (d.lines[i].line.qty != null) '${_fmt(d.lines[i].line.qty!)} ${d.lines[i].line.unit ?? ''}'.trim(),
              if (d.lines[i].line.note != null) d.lines[i].line.note!,
              if (!d.lines[i].matched) context.tr('Not in pantry', 'مش في المخزن'),
            ].join(' · ')),
            trailing: IconButton(
              tooltip: context.tr('Remove', 'شيل'),
              icon: const Icon(Icons.close),
              onPressed: () => setState(() {
                d.lines.removeAt(i);
                _sync();
              }),
            ),
            onTap: () => _editLine(i),
          ),
        TextButton.icon(
          onPressed: () => setState(() {
            d.lines.add(DraftLine(const IngredientLine(name: 'New ingredient')));
            _editLine(d.lines.length - 1);
          }),
          icon: const Icon(Icons.add),
          label: Text(context.tr('Add ingredient', 'ضيف مكوّن')),
        ),
        const SizedBox(height: 8),
        Text(context.tr('Steps (one per line)', 'الخطوات (واحدة في كل سطر)'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(controller: _steps, minLines: 5, maxLines: 20, onChanged: (_) => setState(_sync), decoration: const InputDecoration(border: OutlineInputBorder())),
        if (d.sourceUrl != null) Padding(padding: const EdgeInsetsDirectional.only(top: 12), child: Text(context.tr('Source: ${d.sourceUrl}', 'المصدر: ${d.sourceUrl}'), style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(height: 24),
        SizedBox(
          height: 56,
          child: FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.bookmark_add_outlined), label: Text(context.tr('Save as want to try', 'احفظ في عايزين نجرب'))),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }

  String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
