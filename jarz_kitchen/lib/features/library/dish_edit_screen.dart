import '../../core/data/dish_edit_marks.dart';
import '../../core/nav.dart';
import '../../core/l10n/person_names.dart' show personLabelById;
import 'dart:convert';

import 'package:drift/drift.dart' hide Column, Component;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/tap_guard.dart';
import '../planner/rules/household_rules.dart';
import 'library_repository.dart';
import 'library_widgets.dart';
import 'nutrition.dart';

/// The saved JSON of one object: a copy of the ORIGINAL with only the fields the editor owns ([editable]) replaced
/// by the edited values (a field the edit left empty is removed). Everything else in the original survives, so a field
/// the editor does not show, or one added to the model later, is never dropped (R4-B2).
Map<String, dynamic> overlayJson(Map<String, dynamic>? orig, Map<String, dynamic> edited, Iterable<String> editable) {
  final out = Map<String, dynamic>.from(orig ?? const {});
  for (final k in editable) {
    out.remove(k);
    if (edited.containsKey(k) && edited[k] != null) out[k] = edited[k];
  }
  return out;
}

Map<String, dynamic>? _rawAt(List<Map<String, dynamic>> raw, int i) => i < raw.length ? raw[i] : null;

List<Map<String, dynamic>> rawMaps(String? json) {
  if (json == null || json.isEmpty) return const [];
  try {
    final d = jsonDecode(json);
    return d is List ? [for (final m in d) if (m is Map) Map<String, dynamic>.from(m)] : const [];
  } catch (_) {
    return const [];
  }
}

const _lineKeys = ['ingredientId', 'name', 'nameAr', 'qty', 'unit', 'note', 'group', 'finisher'];
const _stepKeys = ['text', 'textAr', 'minutes', 'timerLabelAr', 'tempC'];
const _taskKeys = ['id', 'title', 'titleAr', 'who', 'when', 'kind', 'minutes', 'dependsOn', 'maxWaitMin'];
const _safetyKeys = ['herTargetTempC', 'note'];
const _freezerKeys = ['freezable', 'acidAtThaw', 'labelNote', 'keepsDaysFridge'];

/// The saved freezer JSON: the original with the editor's fields on top. The Arabic note (`labelNoteAr`) stays only
/// while the English note is unchanged, so an edited note never shows the old Arabic text (R5-B5, the R4-B3 rule).
Map<String, dynamic> freezerOverlay(Map<String, dynamic>? orig, Map<String, dynamic> edited) {
  final out = overlayJson(orig, edited, _freezerKeys);
  final before = (orig?['labelNote'] as String?)?.trim() ?? '';
  final after = (edited['labelNote'] as String?)?.trim() ?? '';
  if (before != after) out.remove('labelNoteAr');
  return out;
}

class _IngRow {
  String? ingredientId;
  final name = TextEditingController();
  final qty = TextEditingController();
  final note = TextEditingController();
  final group = TextEditingController();
  String? unit = 'g';
  bool finisher = false;

  /// The line this row was made from: fields the editor does not show (Arabic name) are kept (R3-B3).
  final IngredientLine? src;
  final Map<String, dynamic>? raw;
  _IngRow([IngredientLine? l, this.raw]) : src = l {
    if (l != null) {
      ingredientId = l.ingredientId;
      name.text = l.name;
      qty.text = l.qty == null ? '' : fmtNum(l.qty!);
      note.text = l.note ?? '';
      group.text = l.group ?? '';
      unit = l.unit ?? 'g';
      finisher = l.finisher;
    }
  }
  /// The saved line: the original JSON with the edited fields on top (R4-B2). Its Arabic name stays only while the
  /// English name and the ingredient are unchanged, so Arabic never shows an ingredient that was replaced (R4-B3).
  Map<String, dynamic>? toJsonMap() {
    final l = toLine();
    return l == null ? null : overlayJson(raw, l.toJson(), _lineKeys);
  }

  IngredientLine? toLine() {
    final n = name.text.trim();
    if (n.isEmpty) return null;
    final same = src != null && src!.name == n && src!.ingredientId == ingredientId;
    return IngredientLine(
      ingredientId: ingredientId,
      name: n,
      nameAr: same ? src?.nameAr : null,
      qty: double.tryParse(qty.text.trim()),
      unit: unit,
      note: note.text.trim().isEmpty ? null : note.text.trim(),
      group: group.text.trim().isEmpty ? null : group.text.trim(),
      finisher: finisher,
    );
  }

  void dispose() {
    name.dispose();
    qty.dispose();
    note.dispose();
    group.dispose();
  }
}

class _StepRow {
  final text = TextEditingController();
  final minutes = TextEditingController();
  final temp = TextEditingController();

  /// The step this row was made from: Arabic text, timer labels and the make-link are kept (R3-B3).
  final CookStep? src;
  final Map<String, dynamic>? raw;
  _StepRow([CookStep? s, this.raw]) : src = s {
    if (s != null) {
      text.text = s.text;
      minutes.text = s.minutes?.toString() ?? '';
      temp.text = s.tempC?.toString() ?? '';
    }
  }
  Map<String, dynamic>? toJsonMap() {
    final s = toStep();
    return s == null ? null : overlayJson(raw, s.toJson(), _stepKeys);
  }

  /// Arabic text and the Arabic timer name stay only while the English text is unchanged (R4-B3).
  CookStep? toStep() => text.text.trim().isEmpty
      ? null
      : CookStep(
          text: text.text.trim(),
          textAr: src != null && src!.text == text.text.trim() ? src?.textAr : null,
          minutes: int.tryParse(minutes.text.trim()),
          timerLabel: src?.timerLabel,
          timerLabelAr: src != null && src!.text == text.text.trim() ? src?.timerLabelAr : null,
          tempC: int.tryParse(temp.text.trim()),
          makesComponentId: src?.makesComponentId,
        );
  void dispose() {
    text.dispose();
    minutes.dispose();
    temp.dispose();
  }
}

class _PrepRow {
  String id;
  final title = TextEditingController();
  final minutes = TextEditingController(text: '10');
  String who = 'either', when = 'friday', kind = 'hands';
  List<String> dependsOn = const [];
  int? maxWaitMin;
  final PrepTask? src; // keeps titleAr while the title is unchanged (R3-B3, R4-B3)
  final Map<String, dynamic>? raw;
  _PrepRow(this.id, [PrepTask? t, this.raw]) : src = t {
    if (t != null) {
      title.text = t.title;
      minutes.text = '${t.minutes}';
      who = t.who;
      when = t.when;
      kind = t.kind;
      dependsOn = t.dependsOn;
      maxWaitMin = t.maxWaitMin;
    }
  }
  Map<String, dynamic>? toJsonMap() {
    final t = toTask();
    if (t == null) return null;
    final m = overlayJson(raw, t.toJson(), _taskKeys);
    // the editor has no UI for the method: the saved steps stay as they are (raw), or come from the model
    if (raw == null && t.steps.isNotEmpty) m['steps'] = t.toJson()['steps'];
    // an explicit empty list in the data stays as written
    if (t.dependsOn.isEmpty && raw?['dependsOn'] is List) m['dependsOn'] = <String>[];
    return m;
  }

  PrepTask? toTask() => title.text.trim().isEmpty
      ? null
      : PrepTask(id: id, title: title.text.trim(), titleAr: src != null && src!.title == title.text.trim() ? src?.titleAr : null, who: who, when: when, kind: kind, minutes: int.tryParse(minutes.text) ?? 10, dependsOn: dependsOn, maxWaitMin: maxWaitMin, steps: src?.steps ?? const []);
  void dispose() {
    title.dispose();
    minutes.dispose();
  }
}

Map<String, dynamic>? _origMap(String? json) {
  if (json == null || json.isEmpty) return null;
  try {
    final d = jsonDecode(json);
    return d is Map ? Map<String, dynamic>.from(d) : null;
  } catch (_) {
    return null;
  }
}

class DishEditScreen extends ConsumerStatefulWidget {
  final String id;
  const DishEditScreen({super.key, required this.id});
  @override
  ConsumerState<DishEditScreen> createState() => _DishEditScreenState();
}

class _DishEditScreenState extends ConsumerState<DishEditScreen> {
  final _form = GlobalKey<FormState>();
  bool _loaded = false;
  Dish? _orig;
  /// One id for a new dish for the whole life of this screen, so Save and the page it opens agree.
  late final String _newId = newId();
  final _saveGuard = OnceGuard();
  final name = TextEditingController(), nameAr = TextEditingController(), tradition = TextEditingController();
  final summary = TextEditingController(), equipment = TextEditingController(), splitNote = TextEditingController();
  final carbSide = TextEditingController(), tweakNotes = TextEditingController(), tags = TextEditingController();
  final activeMin = TextEditingController(), totalMin = TextEditingController();
  final kcal = TextEditingController(), protein = TextEditingController(), carbs = TextEditingController(), fiber = TextEditingController();
  final herTemp = TextEditingController(), safetyNote = TextEditingController();
  final freezerNote = TextEditingController(), fridgeDays = TextEditingController();
  String mealType = 'dinner', difficulty = 'easy', status = 'active';
  String? proteinType;
  int heat = 1;
  bool freezable = false, acidAtThaw = false;
  List<DishComponentRef> compRefs = [];
  final ingRows = <_IngRow>[];
  final stepRows = <_StepRow>[];
  final prepRows = <_PrepRow>[];
  List<RuleIssue> issues = const [];

  bool get isNew => widget.id == 'new';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(dbProvider);
    Dish? d;
    if (!isNew) d = await (db.select(db.dishes)..where((t) => t.id.equals(widget.id))).getSingleOrNull();
    if (!mounted) return;
    setState(() {
      _orig = d;
      if (d != null) {
        name.text = d.name;
        nameAr.text = d.nameAr ?? '';
        tradition.text = d.tradition ?? '';
        summary.text = d.summary ?? '';
        equipment.text = d.equipment ?? '';
        splitNote.text = d.splitNote ?? '';
        carbSide.text = d.carbSide ?? '';
        tweakNotes.text = d.tweakNotes ?? '';
        tags.text = decodeStrings(d.tagsJson).join(', ');
        activeMin.text = d.activeMin?.toString() ?? '';
        totalMin.text = d.totalMin?.toString() ?? '';
        kcal.text = d.kcalPerPortion?.round().toString() ?? '';
        protein.text = d.proteinPerPortion?.round().toString() ?? '';
        carbs.text = d.carbsPerPortion?.round().toString() ?? '';
        fiber.text = d.fiberPerPortion?.round().toString() ?? '';
        mealType = d.mealType;
        proteinType = d.proteinType;
        difficulty = d.difficulty;
        status = d.status;
        heat = d.heat;
        final s = SafetyInfo.parse(d.safetyJson);
        herTemp.text = s.herTargetTempC?.toString() ?? '';
        safetyNote.text = s.note ?? '';
        final f = FreezerInfo.parse(d.freezerJson);
        freezable = f.freezable;
        acidAtThaw = f.acidAtThaw;
        freezerNote.text = f.labelNote ?? '';
        fridgeDays.text = f.keepsDaysFridge?.toString() ?? '';
        compRefs = decodeList(d.componentsJson, DishComponentRef.fromJson);
        final ri = rawMaps(d.ingredientsJson), rs = rawMaps(d.stepsJson), rp = rawMaps(d.prepTasksJson);
        final li = decodeList(d.ingredientsJson, IngredientLine.fromJson), ls = decodeList(d.stepsJson, CookStep.fromJson), lp = decodeList(d.prepTasksJson, PrepTask.fromJson);
        // the raw maps line up with the models only when nothing was skipped while decoding
        ingRows.addAll([for (var i = 0; i < li.length; i++) _IngRow(li[i], li.length == ri.length ? _rawAt(ri, i) : null)]);
        stepRows.addAll([for (var i = 0; i < ls.length; i++) _StepRow(ls[i], ls.length == rs.length ? _rawAt(rs, i) : null)]);
        prepRows.addAll([for (var i = 0; i < lp.length; i++) _PrepRow(lp[i].id, lp[i], lp.length == rp.length ? _rawAt(rp, i) : null)]);
      }
      _loaded = true;
    });
    _recheck();
  }

  @override
  void dispose() {
    for (final c in [name, nameAr, tradition, summary, equipment, splitNote, carbSide, tweakNotes, tags, activeMin, totalMin, kcal, protein, carbs, fiber, herTemp, safetyNote, freezerNote, fridgeDays]) {
      c.dispose();
    }
    for (final r in ingRows) {
      r.dispose();
    }
    for (final r in stepRows) {
      r.dispose();
    }
    for (final r in prepRows) {
      r.dispose();
    }
    super.dispose();
  }

  DishesCompanion _companion() {
    final lines = ingRows.map((r) => r.toJsonMap()).whereType<Map<String, dynamic>>().toList();
    final steps = stepRows.map((r) => r.toJsonMap()).whereType<Map<String, dynamic>>().toList();
    final prep = prepRows.map((r) => r.toJsonMap()).whereType<Map<String, dynamic>>().toList();
    final tagList = tags.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    String? nn(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    double? dd(TextEditingController c) => double.tryParse(c.text.trim());
    return DishesCompanion(
      id: Value(_orig?.id ?? _newId),
      name: Value(name.text.trim()),
      nameAr: Value(nn(nameAr)),
      mealType: Value(mealType),
      proteinType: Value(proteinType),
      tradition: Value(nn(tradition)),
      heat: Value(heat),
      difficulty: Value(difficulty),
      activeMin: Value(int.tryParse(activeMin.text.trim())),
      totalMin: Value(int.tryParse(totalMin.text.trim())),
      status: Value(status),
      source: Value(_orig?.source ?? 'manual'),
      sourceUrl: Value(_orig?.sourceUrl),
      equipment: Value(nn(equipment)),
      summary: Value(nn(summary)),
      componentsJson: Value(encodeList(compRefs)),
      ingredientsJson: Value(jsonEncode(lines)),
      stepsJson: Value(jsonEncode(steps)),
      prepTasksJson: Value(jsonEncode(prep)),
      freezerJson: Value(jsonEncode(freezerOverlay(_origMap(_orig?.freezerJson),
          FreezerInfo(freezable: freezable, acidAtThaw: acidAtThaw, labelNote: nn(freezerNote), keepsDaysFridge: int.tryParse(fridgeDays.text.trim())).toJson()))),
      safetyJson: Value(jsonEncode(overlayJson(_origMap(_orig?.safetyJson),
          SafetyInfo(herTargetTempC: int.tryParse(herTemp.text.trim()), note: nn(safetyNote)).toJson(), _safetyKeys))),
      splitNote: Value(nn(splitNote)),
      carbSide: Value(nn(carbSide)),
      kcalPerPortion: Value(dd(kcal)),
      proteinPerPortion: Value(dd(protein)),
      carbsPerPortion: Value(dd(carbs)),
      fiberPerPortion: Value(dd(fiber)),
      costNote: Value(_orig?.costNote),
      photoUrl: Value(_orig?.photoUrl),
      tagsJson: Value(jsonEncode(tagList)),
      tweakNotes: Value(nn(tweakNotes)),
      // R7-B5/B10: an edited dish is marked (a seed refresh keeps it) and loses the Arabic of any English text that changed
      serviceJson: _orig == null
          ? const Value.absent()
          : Value(serviceJsonAfterEdit(_orig!.serviceJson,
              origSummary: _orig!.summary,
              newSummary: nn(summary),
              origSplitNote: _orig!.splitNote,
              newSplitNote: nn(splitNote),
              origCarbSide: _orig!.carbSide,
              newCarbSide: nn(carbSide))),
      updatedAt: Value(DateTime.now()),
    );
  }

  void _recheck() {
    final c = _companion();
    final tmp = Dish(
      id: c.id.value,
      updatedAt: DateTime.now(),
      deleted: false,
      name: c.name.value,
      nameAr: c.nameAr.value,
      mealType: c.mealType.value,
      proteinType: c.proteinType.value,
      tradition: c.tradition.value,
      heat: c.heat.value,
      difficulty: c.difficulty.value,
      activeMin: c.activeMin.value,
      totalMin: c.totalMin.value,
      status: c.status.value,
      source: c.source.value,
      equipment: c.equipment.value,
      summary: c.summary.value,
      componentsJson: c.componentsJson.value,
      ingredientsJson: c.ingredientsJson.value,
      stepsJson: c.stepsJson.value,
      prepTasksJson: c.prepTasksJson.value,
      freezerJson: c.freezerJson.value,
      safetyJson: c.safetyJson.value,
      tagsJson: c.tagsJson.value,
    );
    final people = ref.read(peopleProvider).value ?? const <Person>[];
    final r = checkDish(tmp, people: people, ingredients: ref.read(ingredientMapProvider), components: ref.read(componentMapProvider));
    if (mounted) setState(() => issues = r);
  }

  Future<void> _onSavePressed() async {
    final f = _save();
    setState(() {}); // grey the button while the save runs
    await f;
    if (mounted) setState(() {});
  }

  Future<void> _save() => _saveGuard.run(_saveNow);

  Future<void> _saveNow() async {
    if (!_form.currentState!.validate()) return;
    _recheck();
    final blocks = issues.where((i) => i.isBlock).toList();
    if (blocks.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(context.tr('This dish breaks a household rule', 'الطبق ده بيخالف قاعدة من قواعد البيت')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [for (final b in blocks) Text('- ${issueText(context, b)}')]),
          actions: [
            TextButton(onPressed: () => popOnce(c, false), child: Text(context.tr('Fix it', 'هصلحه'))),
            TextButton(onPressed: () => popOnce(c, true), child: Text(context.tr('Save anyway', 'احفظ برضه'))),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    final companion = _companion();
    await ref.read(libraryRepositoryProvider).saveDish(companion);
    if (mounted) {
      final id = companion.id.value;
      if (isNew) {
        context.pushReplacement('/library/dish/$id');
      } else {
        popOrGo(context, '/library/dish/$id');
      }
    }
  }

  void _estimate() {
    final lines = ingRows.map((r) => r.toLine()).whereType<IngredientLine>().toList();
    final est = estimatePerPortion(lines, ref.read(ingredientMapProvider));
    setState(() {
      kcal.text = est.kcal.round().toString();
      protein.text = est.protein.round().toString();
      carbs.text = est.carbs.round().toString();
      fiber.text = est.fiber.round().toString();
    });
    if (est.missing > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('${est.missing} line(s) without nutrition data were not counted', '${est.missing} سطر من غير بيانات تغذية ومتحسبوش'))));
    }
  }

  Widget _num(TextEditingController c, String label, {bool decimal = false}) => TextFormField(
        controller: c,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        onChanged: (_) => _recheck(),
      );

  Widget _drop(String label, String? value, List<String> items, void Function(String?) set, {bool allowNull = false}) => DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: value,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: [
          if (allowNull) DropdownMenuItem(value: null, child: Text(context.tr('None', 'مفيش'))),
          for (final i in items) DropdownMenuItem(value: i, child: Text(label_(i), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) {
          set(v);
          _recheck();
        },
      );

  String label_(String s) => tlabel(context, s);

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return Scaffold(appBar: AppBar(leading: deepLinkBack(context, '/library'), title: Text(context.tr('Edit dish', 'تعديل الطبق'))), body: Center(child: CircularProgressIndicator()));
    if (!isNew && _orig == null) return Scaffold(appBar: AppBar(leading: deepLinkBack(context, '/library'), title: Text(context.tr('Edit dish', 'تعديل الطبق'))), body: Center(child: Text(context.tr('Dish not found', 'الطبق مش موجود'))));
    final t = Theme.of(context).textTheme;
    final ingredients = ref.watch(ingredientsProvider).value ?? const <Ingredient>[];
    final comps = ref.watch(componentsProvider).value ?? const <Component>[];
    const gap = SizedBox(height: 12);

    return Scaffold(
      appBar: AppBar(
        leading: deepLinkBack(context, '/library'),
        title: Text(isNew ? context.tr('New dish', 'طبق جديد') : context.tr('Edit dish', 'تعديل الطبق')),
        actions: [TextButton.icon(onPressed: _saveGuard.running ? null : _onSavePressed, icon: const Icon(Icons.check), label: Text(context.tr('Save', 'حفظ')))],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (issues.where((i) => i.severity != Severity.info).isNotEmpty)
            Card(
              color: issues.any((i) => i.isBlock) ? Colors.red.withValues(alpha: 0.08) : Colors.amber.withValues(alpha: 0.12),
              child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [for (final i in issues.where((i) => i.severity != Severity.info)) IssueTile(i)])),
            ),
          TextFormField(
            controller: name,
            decoration: InputDecoration(labelText: context.tr('Name', 'الاسم'), border: OutlineInputBorder()),
            validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('Give the dish a name', 'اكتب اسم للطبق') : null,
            onChanged: (_) => _recheck(),
          ),
          gap,
          TextFormField(controller: nameAr, textDirection: TextDirection.rtl, decoration: InputDecoration(labelText: context.tr('Arabic name', 'الاسم بالعربي'), border: OutlineInputBorder())),
          gap,
          Row(children: [
            Expanded(child: _drop(context.tr('Meal type', 'نوع الوجبة'), mealType, mealTypes, (v) => setState(() => mealType = v ?? mealType))),
            const SizedBox(width: 12),
            Expanded(child: _drop(context.tr('Protein', 'البروتين'), proteinType, proteinTypes, (v) => setState(() => proteinType = v), allowNull: true)),
          ]),
          gap,
          Row(children: [
            Expanded(child: TextFormField(controller: tradition, decoration: InputDecoration(labelText: context.tr('Tradition', 'المطبخ'), border: OutlineInputBorder()))),
            const SizedBox(width: 12),
            Expanded(child: _drop(context.tr('Difficulty', 'الصعوبة'), difficulty, difficulties, (v) => setState(() => difficulty = v ?? difficulty))),
          ]),
          gap,
          Row(children: [
            Expanded(child: _num(activeMin, context.tr('Active min', 'دقايق الشغل الفعلي'))),
            const SizedBox(width: 12),
            Expanded(child: _num(totalMin, context.tr('Total min', 'إجمالي الدقايق'))),
          ]),
          gap,
          Text(context.tr('Heat: ${heat == 0 ? 'mild' : heat}', 'الحرارة: ${heat == 0 ? 'خفيف' : heat}'), style: t.titleSmall),
          Slider(value: heat.toDouble(), min: 0, max: 3, divisions: 3, label: '$heat', onChanged: (v) => setState(() => heat = v.round())),
          _drop(context.tr('Status', 'الحالة'), status, dishStatuses, (v) => setState(() => status = v ?? status)),
          gap,
          TextFormField(controller: summary, maxLines: 3, decoration: InputDecoration(labelText: context.tr('Summary', 'الوصف'), border: OutlineInputBorder())),
          gap,
          TextFormField(controller: equipment, decoration: InputDecoration(labelText: context.tr('Equipment (grill, oven, pan...)', 'الأدوات (شواية، فرن، طاسة...)'), border: OutlineInputBorder())),
          gap,
          TextFormField(controller: tags, decoration: InputDecoration(labelText: context.tr('Tags (comma separated: oven, office, home...)', 'الوسوم (بينها فاصلة: فرن، مكتب، بيت...)'), border: OutlineInputBorder())),
          gap,
          TextFormField(controller: splitNote, decoration: InputDecoration(labelText: context.tr('Split note (500 g ${personLabelById(context, 'him')} / 250 g ${personLabelById(context, 'her')})', 'ملاحظة التقسيم (500 جم ${personLabelById(context, 'him')} / 250 جم ${personLabelById(context, 'her')})'), border: OutlineInputBorder())),
          gap,
          TextFormField(controller: carbSide, decoration: InputDecoration(labelText: context.tr('Measured carb side', 'طبق النشويات المحسوب'), border: OutlineInputBorder())),
          gap,
          TextFormField(controller: tweakNotes, maxLines: 2, decoration: InputDecoration(labelText: context.tr('Tweak notes', 'ملاحظات التعديل'), border: OutlineInputBorder())),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text(context.tr('Components', 'المكونات الأساسية'), style: t.titleMedium)),
            PopupMenuButton<Component>(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: context.tr('Add component', 'ضيف مكوّن أساسي'),
              itemBuilder: (_) => [for (final c in comps) PopupMenuItem(value: c, child: Text('${c.name} (${tlabel(context, c.role)})'))],
              onSelected: (c) => setState(() {
                compRefs = [...compRefs, DishComponentRef(role: c.role, componentId: c.id)];
                _recheck();
              }),
            ),
          ]),
          Wrap(spacing: 8, children: [
            for (final r in compRefs)
              InputChip(
                label: Text(comps.where((c) => c.id == r.componentId).map((c) => c.name).firstOrNull ?? r.componentId),
                onDeleted: () => setState(() {
                  compRefs = compRefs.where((x) => x != r).toList();
                  _recheck();
                }),
              ),
          ]),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text(context.tr('Ingredients (full table, 3 portions)', 'المكونات (للسفرة، 3 حصص)'), style: t.titleMedium)),
            IconButton(tooltip: context.tr('Add ingredient', 'ضيف مكوّن'), icon: const Icon(Icons.add_circle_outline), onPressed: () => setState(() => ingRows.add(_IngRow()))),
          ]),
          for (var i = 0; i < ingRows.length; i++) _ingEditor(i, ingredients),
          if (ingRows.isEmpty) Text(context.tr('No ingredients yet', 'مفيش مكونات لسه')),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text(context.tr('Steps', 'الخطوات'), style: t.titleMedium)),
            IconButton(tooltip: context.tr('Add step', 'ضيف خطوة'), icon: const Icon(Icons.add_circle_outline), onPressed: () => setState(() => stepRows.add(_StepRow()))),
          ]),
          for (var i = 0; i < stepRows.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  Row(children: [
                    CircleAvatar(radius: 12, child: Text('${i + 1}')),
                    const SizedBox(width: 8),
                    Expanded(child: TextFormField(controller: stepRows[i].text, maxLines: null, decoration: InputDecoration(labelText: context.tr('Step', 'الخطوة')))),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => stepRows.removeAt(i).dispose())),
                  ]),
                  Row(children: [
                    Expanded(child: TextFormField(controller: stepRows[i].minutes, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('Minutes (timer)', 'الدقايق (مؤقت)')))),
                    const SizedBox(width: 12),
                    Expanded(child: TextFormField(controller: stepRows[i].temp, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('Temp C', 'الحرارة °C')))),
                  ]),
                ]),
              ),
            ),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text(context.tr('Prep tasks', 'مهام التحضير'), style: t.titleMedium)),
            IconButton(tooltip: context.tr('Add prep task', 'ضيف مهمة تحضير'), icon: const Icon(Icons.add_circle_outline), onPressed: () => setState(() => prepRows.add(_PrepRow('t${prepRows.length + 1}')))),
          ]),
          for (var i = 0; i < prepRows.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: TextFormField(controller: prepRows[i].title, decoration: InputDecoration(labelText: context.tr('Task', 'المهمة')))),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => prepRows.removeAt(i).dispose())),
                  ]),
                  Row(children: [
                    Expanded(child: _small(context.tr('Who', 'مين'), prepRows[i].who, const ['him', 'her', 'either'], (v) => setState(() => prepRows[i].who = v))),
                    const SizedBox(width: 8),
                    Expanded(child: _small(context.tr('When', 'امتى'), prepRows[i].when, const ['friday', 'saturday', 'day_before', 'cook_day', 'at_thaw'], (v) => setState(() => prepRows[i].when = v))),
                  ]),
                  Row(children: [
                    Expanded(child: _small(context.tr('Kind', 'النوع'), prepRows[i].kind, const ['hands', 'oven', 'burner', 'passive'], (v) => setState(() => prepRows[i].kind = v))),
                    const SizedBox(width: 8),
                    Expanded(child: TextFormField(controller: prepRows[i].minutes, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('Minutes', 'الدقايق')))),
                  ]),
                ]),
              ),
            ),
          const Divider(height: 32),
          Text(context.tr('Freezer', 'الفريزر'), style: t.titleMedium),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(context.tr('Freezes well', 'بيتجمد كويس')), value: freezable, onChanged: (v) => setState(() => freezable = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(context.tr('Add the acid at thaw', 'ضيف الحموضة وقت التسييح')), value: acidAtThaw, onChanged: (v) => setState(() => acidAtThaw = v)),
          TextFormField(controller: freezerNote, decoration: InputDecoration(labelText: context.tr('Label note', 'ملاحظة الملصق'), border: OutlineInputBorder())),
          gap,
          _num(fridgeDays, context.tr('Keeps in fridge (days)', 'بيتحفظ في التلاجة (أيام)')),
          const Divider(height: 32),
          Text(context.tr('Safety for her', 'الأمان ليها'), style: t.titleMedium),
          gap,
          _num(herTemp, context.tr('Target temperature C', 'درجة الحرارة المستهدفة °C')),
          gap,
          TextFormField(controller: safetyNote, decoration: InputDecoration(labelText: context.tr('Safety note', 'ملاحظة الأمان'), border: OutlineInputBorder())),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text(context.tr('Nutrition per portion', 'التغذية للحصة'), style: t.titleMedium)),
            TextButton(onPressed: _estimate, child: Text(context.tr('Estimate from ingredients', 'احسب من المكونات'))),
          ]),
          Row(children: [
            Expanded(child: _num(kcal, 'kcal')),
            const SizedBox(width: 8),
            Expanded(child: _num(protein, context.tr('Protein g', 'بروتين جم'))),
            const SizedBox(width: 8),
            Expanded(child: _num(carbs, context.tr('Carbs g', 'كارب جم'))),
            const SizedBox(width: 8),
            Expanded(child: _num(fiber, context.tr('Fiber g', 'ألياف جم'))),
          ]),
          if (issues.where((i) => i.severity == Severity.info).isNotEmpty) ...[
            const Divider(height: 32),
            Text(context.tr('Notes for her portions', 'ملاحظات لحصصها'), style: t.titleMedium),
            for (final i in issues.where((i) => i.severity == Severity.info)) IssueTile(i),
          ],
          const SizedBox(height: 80),
        ]),
      ),
    );
  }

  Widget _small(String label, String value, List<String> items, void Function(String) set) => DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [for (final i in items) DropdownMenuItem(value: i, child: Text(label_(i)))],
        onChanged: (v) => set(v ?? value),
      );

  Widget _ingEditor(int i, List<Ingredient> ingredients) {
    final row = ingRows[i];
    return Card(
      key: ObjectKey(row),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Autocomplete<Ingredient>(
                displayStringForOption: (o) => o.nameEn,
                initialValue: TextEditingValue(text: row.name.text),
                optionsBuilder: (v) {
                  final q = v.text.trim().toLowerCase();
                  if (q.isEmpty) return const Iterable<Ingredient>.empty();
                  return ingredients.where((x) => x.nameEn.toLowerCase().contains(q) || (x.nameAr ?? '').contains(q)).take(8);
                },
                optionsViewBuilder: (ctx, onSel, opts) => Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Material(
                    elevation: 4,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280, maxWidth: 420),
                      child: ListView(shrinkWrap: true, children: [
                        for (final o in opts) ListTile(dense: true, title: Text(o.nameEn), subtitle: o.nameAr == null ? null : Text(o.nameAr!), onTap: () => onSel(o)),
                      ]),
                    ),
                  ),
                ),
                onSelected: (o) {
                  row.ingredientId = o.id;
                  row.name.text = o.nameEn;
                  if (const ['g', 'ml', 'pc'].contains(o.unit)) row.unit = o.unit;
                  setState(() {});
                  _recheck();
                },
                fieldViewBuilder: (ctx, c, focus, _) => TextField(
                  controller: c,
                  focusNode: focus,
                  decoration: InputDecoration(labelText: context.tr('Ingredient (pick or type)', 'المكوّن (اختار أو اكتب)')),
                  onChanged: (v) {
                    row.name.text = v;
                    row.ingredientId = null; // free text until a pantry item is picked
                    _recheck();
                  },
                ),
              ),
            ),
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => ingRows.removeAt(i).dispose())),
          ]),
          if (row.ingredientId != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(ingredients.where((x) => x.id == row.ingredientId).map((x) => x.nameAr ?? '').firstOrNull ?? '', style: const TextStyle(fontSize: 12)),
            ),
          Row(children: [
            Expanded(child: TextFormField(controller: row.qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: context.tr('Qty', 'الكمية')))),
            const SizedBox(width: 8),
            Expanded(child: _small(context.tr('Unit', 'الوحدة'), row.unit ?? 'g', units, (v) => setState(() => row.unit = v))),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: row.group, decoration: InputDecoration(labelText: context.tr('Group', 'المجموعة')))),
          ]),
          Row(children: [
            Expanded(child: TextFormField(controller: row.note, decoration: InputDecoration(labelText: context.tr('Note', 'ملاحظة')))),
            Checkbox(value: row.finisher, onChanged: (v) => setState(() => row.finisher = v ?? false)),
            Text(context.tr('Finisher', 'تشطيب')),
          ]),
        ]),
      ),
    );
  }
}
