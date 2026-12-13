import '../../core/nav.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/clock.dart';
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/rules/portions.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import '../shop/shop_format.dart';
import '../today/today_repository.dart' show planDayProvider;
import '../track/track_widgets.dart' show dishTitle, personLabelOf;
import '../shop/shop_repository.dart' show shopIngredientsProvider;
import 'cook_repository.dart';
import 'cook_timer.dart';
import 'cook_timers_provider.dart';
import 'cook_voice.dart';
import 'dish_status.dart';
import 'doneness.dart';
import 'service_tab.dart';
import 'service_widgets.dart' show StartTimerButton, timerLabelText;
import 'step_ingredients.dart';

class CookModeScreen extends ConsumerWidget {
  final String dishId;
  const CookModeScreen({super.key, required this.dishId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cookDishProvider(dishId));
    return async.when(
      skipLoadingOnReload: true,
      loading: () => Scaffold(appBar: AppBar(leading: deepLinkBack(context, '/'), title: Text(context.tr('Cook', 'الطبخ'))), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(leading: deepLinkBack(context, '/'), title: Text(context.tr('Cook', 'الطبخ'))), body: Center(child: Text(context.tr('Could not load dish: $e', 'تعذر تحميل الطبق: $e')))),
      data: (cd) => cd == null
          ? Scaffold(
              appBar: AppBar(leading: deepLinkBack(context, '/'), title: Text(context.tr('Cook', 'الطبخ'))),
              body: Center(child: Text(context.tr('This dish was not found.', 'الطبق ده مش موجود.'))),
            )
          : _CookBody(cd: cd),
    );
  }
}

class _CookBody extends ConsumerStatefulWidget {
  final CookDish cd;
  const _CookBody({required this.cd});

  @override
  ConsumerState<_CookBody> createState() => _CookBodyState();
}

class _CookBodyState extends ConsumerState<_CookBody> with SingleTickerProviderStateMixin {
  final _pages = PageController();
  final _voice = CookVoice();
  final _checked = ValueNotifier<Set<int>>({});
  int _page = 0;
  bool _tts = false;
  bool _mic = false;

  late final List<CookStep> _steps = widget.cd.steps;
  late final bool _hasCard = !widget.cd.card.isEmpty;
  // Built in initState, never lazily: a lazy late field would create its controller inside dispose()
  // for a dish with no service card.
  late final TabController _tabs;

  PreferredSizeWidget? _tabBar(BuildContext context) => _hasCard
      ? TabBar(controller: _tabs, tabs: [
          Tab(icon: const Icon(Icons.flash_on), text: context.tr('Service', 'التقديم')),
          Tab(icon: const Icon(Icons.menu_book_outlined), text: context.tr('Full recipe', 'الوصفة كاملة')),
        ])
      : null;

  /// Dishes with a service card open on the Service tab; the recipe stays on the second tab.
  Widget _wrap(Widget recipe) => _hasCard
      ? TabBarView(
          controller: _tabs,
          physics: const NeverScrollableScrollPhysics(),
          children: [ServiceTab(cd: widget.cd, namesAr: _namesAr()), recipe],
        )
      : recipe;
  int get _last => _steps.length; // the extra "finish" page

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _hasCard ? 2 : 1, vsync: this);
    _voice.onChanged = () {
      if (mounted) setState(() {});
    };
    _keepAwake(true);
  }

  Future<void> _keepAwake(bool on) async {
    try {
      on ? await WakelockPlus.enable() : await WakelockPlus.disable();
    } catch (_) {}
  }

  @override
  void dispose() {
    _keepAwake(false);
    _voice.dispose();
    _pages.dispose();
    _tabs.dispose();
    _checked.dispose();
    super.dispose();
  }

  void _go(int to) {
    final t = to.clamp(0, _last);
    if (_pages.hasClients) {
      _pages.animateToPage(t, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  void _onPage(int p) {
    setState(() => _page = p);
    if (_tts) _speakCurrent();
  }

  void _speakCurrent() {
    if (_page < _steps.length) _voice.speak(stepTextFor(_steps[_page], arabic: context.isArabic), arabic: context.isArabic);
  }

  String _stepTimerLabel(int index) {
    final s = _steps[index];
    if (s.timerLabel == null && (s.timerLabelAr ?? '').isEmpty) return '${_dishName(context)} - ${context.tr('step', 'خطوة')} ${index + 1}';
    return timerLabelText(context, label: s.timerLabel, labelAr: s.timerLabelAr, text: s.text, textAr: s.textAr);
  }

  void _startStepTimer(int index) {
    final s = _steps[index];
    if (s.minutes == null) return;
    final label = _stepTimerLabel(index);
    final timers = ref.read(cookTimersProvider);
    if (timers.any((t) => t.label == label)) return; // already running: a second start (voice, double tap) adds nothing
    final ok = ref.read(cookTimersProvider.notifier).start(label, s.minutes! * 60);
    if (!ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.tr('Too many timers running', 'مؤقتات كتير شغالة'))));
    }
  }

  String _dishName(BuildContext context) {
    final d = widget.cd.dish;
    return context.isArabic && (d.nameAr ?? '').isNotEmpty ? d.nameAr! : d.name;
  }

  Map<String, String> _namesAr() {
    final ings = ref.watch(shopIngredientsProvider).value ?? const <Ingredient>[];
    return {for (final i in ings) if (i.nameAr != null && i.nameAr!.isNotEmpty) i.id: i.nameAr!};
  }

  void _onVoice(VoiceCommand c) {
    if (!mounted) return;
    switch (c) {
      case VoiceCommand.next:
        _go(_page + 1);
      case VoiceCommand.back:
        _go(_page - 1);
      case VoiceCommand.repeat:
        _speakCurrent();
      case VoiceCommand.startTimer:
        if (_page < _steps.length) _startStepTimer(_page);
    }
  }

  Future<void> _toggleMic() async {
    if (_mic) {
      await _voice.stopListening();
      setState(() => _mic = false);
      return;
    }
    final ok = await _voice.startListening(_onVoice, arabic: context.isArabic);
    if (!mounted) return;
    setState(() => _mic = ok);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Voice commands are not available on this device', 'الأوامر الصوتية غير متاحة على الجهاز ده'))));
    }
  }

  void _toggleTts() {
    setState(() => _tts = !_tts);
    if (_tts) {
      _speakCurrent();
    } else {
      _voice.stopSpeaking();
    }
  }

  void _showChecklist() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: _Checklist(lines: widget.cd.lines, checked: _checked, namesAr: _namesAr()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dish = widget.cd.dish;
    final voiceOk = _voice.supported;
    final namesAr = _namesAr();
    return Scaffold(
      appBar: AppBar(
        leading: deepLinkBack(context, '/'),
        title: Text(_dishName(context), overflow: TextOverflow.ellipsis),
        bottom: _tabBar(context),
        actions: [
          if (voiceOk)
            IconButton(
              tooltip: _tts ? context.tr('Stop reading aloud', 'إيقاف القراءة بصوت عالٍ') : context.tr('Read steps aloud', 'قراءة الخطوات بصوت عالٍ'),
              iconSize: 28,
              onPressed: _toggleTts,
              icon: Icon(_tts ? Icons.volume_up : Icons.volume_off_outlined),
            ),
          if (voiceOk)
            IconButton(
              tooltip: _mic
                  ? context.tr('Turn voice commands off', 'إيقاف الأوامر الصوتية')
                  : context.tr('Voice commands: next, back, repeat, start timer', 'أوامر صوتية: التالي، رجوع، كرر، مؤقت'),
              iconSize: 28,
              onPressed: _toggleMic,
              icon: Icon(_mic ? Icons.mic : Icons.mic_none, color: _mic ? AppColors.chili : null),
            ),
          LayoutBuilder(builder: (context, _) {
            final wide = MediaQuery.of(context).size.width >= 840;
            return wide
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: context.tr('Ingredients checklist', 'قائمة المكونات'),
                    iconSize: 28,
                    onPressed: _showChecklist,
                    icon: const Icon(Icons.checklist),
                  );
          }),
        ],
      ),
      body: _wrap(LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 840;
        final main = Column(children: [
          const _TimerStrip(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.xs),
            child: Row(children: [
              Text(_page < _steps.length ? context.tr('Step ${_page + 1} of ${_steps.length}', 'الخطوة ${_page + 1} من ${_steps.length}') : context.tr('Done', 'تم'),
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: LinearProgressIndicator(
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  value: _steps.isEmpty ? 1 : (_page.clamp(0, _last)) / _last,
                ),
              ),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              onPageChanged: _onPage,
              itemCount: _last + 1,
              itemBuilder: (_, i) => i < _steps.length
                  ? _StepPage(
                      index: i,
                      step: _steps[i],
                      lines: widget.cd.stepLines,
                      dish: dish,
                      namesAr: namesAr,
                      timerLabel: _stepTimerLabel(i),
                    )
                  : _FinishPage(dish: dish, empty: _steps.isEmpty),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s),
              child: Row(children: [
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: OutlinedButton.icon(
                      onPressed: _page > 0 ? () => _go(_page - 1) : null,
                      icon: const Icon(Icons.arrow_back),
                      label: Text(context.tr('Back', 'رجوع'), style: const TextStyle(fontSize: 20)),
                    ),
                  ),
                ),
                // R6-P3: on the Done page there is no next step: no inert button
                if (_page < _last) ...[
                  const SizedBox(width: AppSpace.s),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 64,
                      child: FilledButton.icon(
                        key: const Key('cook-next'),
                        onPressed: () => _go(_page + 1),
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(_page == _last - 1 ? context.tr('Finish', 'إنهاء') : context.tr('Next', 'التالي'), style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ]);
        if (!wide) return main;
        return Row(children: [
          Expanded(child: main),
          const VerticalDivider(width: 1),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340, minWidth: 220), child: _Checklist(lines: widget.cd.lines, checked: _checked, namesAr: namesAr)),
        ]);
      })),
    );
  }
}

class _StepPage extends StatefulWidget {
  final int index;
  final CookStep step;
  final List<IngredientLine> lines;
  final Dish dish;
  final Map<String, String> namesAr;
  final String timerLabel;
  const _StepPage(
      {required this.index,
      required this.step,
      required this.lines,
      required this.dish,
      required this.namesAr,
      required this.timerLabel});

  @override
  State<_StepPage> createState() => _StepPageState();
}

class _StepPageState extends State<_StepPage> {
  final _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final step = widget.step;
    final matched = stepQuantityLines(step.text, widget.lines, stepTextAr: step.textAr);
    final done = step.tempC != null ? donenessFor(widget.dish) : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(stepTextFor(step, arabic: context.isArabic), style: theme.textTheme.headlineMedium?.copyWith(height: 1.3, fontWeight: FontWeight.w500)),
        if (step.tempC != null) ...[
          const SizedBox(height: AppSpace.s),
          Chip(avatar: const Icon(Icons.thermostat, size: 20), label: Text(context.isArabic ? '${step.tempC} °م' : '${step.tempC} °C', style: const TextStyle(fontSize: 18))),
        ],
        if (matched.isNotEmpty) ...[
          const SizedBox(height: AppSpace.m),
          for (final l in matched) _qtyCard(context, l),
        ],
        if (step.minutes != null) ...[
          const SizedBox(height: AppSpace.m),
          StartTimerButton(label: widget.timerLabel, minutes: step.minutes!, caption: context.isArabic ? step.timerLabelAr : step.timerLabel, height: 64, fontSize: 20),
        ],
        if (done != null) ...[
          const SizedBox(height: AppSpace.m),
          _DonenessCard(done: done),
        ],
      ]),
    );
  }

  Widget _qtyCard(BuildContext context, IngredientLine l) {
    final key = '${l.ingredientId ?? l.name}|${l.group ?? ''}';
    final open = _open.contains(key);
    final ar = context.isArabic;
    final table = formatQty(l.qty, l.unit, arabic: ar);
    final himQ = plateQty(l, him);
    final herQ = plateQty(l, her);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        onTap: l.qty == null ? null : () => setState(() => open ? _open.remove(key) : _open.add(key)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(children: [
                Expanded(child: Text(l.nameIn(ar, widget.namesAr), style: const TextStyle(fontSize: 20))),
                Text(table.isEmpty ? (l.unit == 'to_taste' ? context.tr('to taste', 'على الذوق') : '') : table,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              ]),
              if (open && himQ != null && herQ != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  child: Row(children: [
                    Text('${personLabelOf(context, him)} ${formatQty(himQ, l.unit, arabic: ar)}',
                        style: const TextStyle(fontSize: 18, color: AppColors.him, fontWeight: FontWeight.w600)),
                    const SizedBox(width: AppSpace.m),
                    Text('${personLabelOf(context, her)} ${formatQty(herQ, l.unit, arabic: ar)}',
                        style: const TextStyle(fontSize: 18, color: AppColors.her, fontWeight: FontWeight.w600)),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DonenessCard extends StatelessWidget {
  final Doneness done;
  const _DonenessCard({required this.done});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.saffron.withValues(alpha: 0.2),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Row(children: [
          const Icon(Icons.thermostat, size: 32, color: AppColors.her),
          const SizedBox(width: AppSpace.m),
          Expanded(child: Text(done.textFor(arabic: context.isArabic), style: const TextStyle(fontSize: 20))),
        ]),
      ),
    );
  }
}

class _FinishPage extends ConsumerStatefulWidget {
  final Dish dish;
  final bool empty;
  const _FinishPage({required this.dish, required this.empty});

  @override
  ConsumerState<_FinishPage> createState() => _FinishPageState();
}

class _FinishPageState extends ConsumerState<_FinishPage> {
  /// Starts empty: a verdict nobody chose is not a rating (W3-09).
  final _verdict = <String, String>{};
  final _notes = {him: TextEditingController(), her: TextEditingController()};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _notes.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    var left = false; // the screen is closing: keep the button locked while the route animates out (R2-C8)
    try {
      final db = ref.read(dbProvider);
      if (_verdict.isNotEmpty && await wouldDropDish(db, widget.dish.id, Map.of(_verdict))) {
        if (!mounted) return;
        if (!await confirmDropDialog(context, dishTitle(context, widget.dish))) return;
      }
      final repo = ref.read(cookRepositoryProvider);
      var ate = false;
      if (await repo.hasAwayDinner(widget.dish.id)) {
        if (!mounted) return;
        // R8-U1: the dinner was marked skipped or eaten out: finishing marks it cooked, so ask first.
        ate = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text(c.tr('Mark it as cooked?', 'نعلّمه اتطبخ؟')),
                content: Text(c.tr('Tonight\'s dinner was marked as not cooked. Finishing marks it as cooked.', 'عشاء النهارده كان متعلّم إنه مااتطبخش. الإنهاء هيعلّمه اتطبخ.')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.tr('Keep rating only', 'تقييم بس'))),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(c.tr('Yes, cooked', 'أيوه، اتطبخ'))),
                ],
              ),
            ) ??
            false;
      }
      final cooked = await repo.submitRatings(widget.dish.id, {
        for (final e in _verdict.entries) e.key: PersonVerdict(e.value, _notes[e.key]!.text),
      }, markSkipped: ate);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(cooked ? context.tr('Saved. Dinner marked as cooked.', 'تم الحفظ. العشاء اتحسب مطبوخ.') : context.tr('Rating saved.', 'تم حفظ التقييم.'))));
      if (context.canPop()) {
        popOnce(context);
        left = true;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Could not save: $e', 'تعذر الحفظ: $e'))));
      }
    } finally {
      if (mounted && !left) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = donenessFor(widget.dish);
    final tonight = (ref.watch(planDayProvider(ref.watch(todayProvider))).value ?? const <PlanEntry>[])
        .any((e) => e.slot == 'dinner' && e.dishId == widget.dish.id);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.empty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.m),
            child: Text(context.tr('This dish has no steps yet. You can still rate it below.', 'الطبق ده لسه ملوش خطوات. تقدر تقيّمه تحت.'), style: theme.textTheme.bodyLarge),
          ),
        if (done != null) ...[_DonenessCard(done: done), const SizedBox(height: AppSpace.m)],
        Text(tonight ? context.tr("Rate tonight's dinner", 'قيّم عشاء النهاردة') : context.tr('Rate this dish', 'قيّم الأكلة دي'), style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpace.s),
        for (final p in [him, her]) _personRow(context, p),
        const SizedBox(height: AppSpace.m),
        SizedBox(
          height: 64,
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_verdict.isEmpty ? context.tr('Skip rating', 'من غير تقييم') : context.tr('Save ratings', 'حفظ التقييم'), style: const TextStyle(fontSize: 20)),
          ),
        ),
      ]),
    );
  }

  Widget _personRow(BuildContext context, String p) {
    final color = p == him ? AppColors.him : AppColors.her;
    final v = _verdict[p];
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(personLabelOf(context, p), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: AppSpace.s),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 56))),
              segments: [
                ButtonSegment(value: 'keep', label: Text(context.tr('Keep', 'يفضل')), icon: const Icon(Icons.favorite_outline)),
                ButtonSegment(value: 'tweak', label: Text(context.tr('Tweak', 'نعدّل')), icon: const Icon(Icons.tune)),
                ButtonSegment(value: 'drop', label: Text(context.tr('Drop', 'نشيله')), icon: const Icon(Icons.thumb_down_outlined)),
              ],
              emptySelectionAllowed: true,
              selected: {if (v != null) v},
              onSelectionChanged: (s) => setState(() => s.isEmpty ? _verdict.remove(p) : _verdict[p] = s.first),
            ),
          ),
          if (v == 'tweak')
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s),
              child: TextField(
                controller: _notes[p],
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(labelText: context.tr('What to change (more heat, less salt...)', 'إيه اللي يتغير (حرارة أكتر، ملح أقل...)')),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  final List<IngredientLine> lines;
  final ValueNotifier<Set<int>> checked;
  final Map<String, String> namesAr;
  const _Checklist({required this.lines, required this.checked, required this.namesAr});

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(AppSpace.l), child: Text(context.tr('No ingredients listed for this dish.', 'مفيش مكونات مسجلة للطبق ده.'))));
    }
    return ValueListenableBuilder<Set<int>>(
      valueListenable: checked,
      builder: (context, set, _) => ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
        itemCount: lines.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.m, AppSpace.s, AppSpace.m, AppSpace.xs),
              child: Text(context.tr('Ingredients (${set.length}/${lines.length} ready)', 'المكونات (${set.length}/${lines.length} جاهز)'), style: Theme.of(context).textTheme.titleMedium),
            );
          }
          final k = i - 1;
          final l = lines[k];
          final q = formatQty(l.qty, l.unit, arabic: context.isArabic);
          return CheckboxListTile(
            value: set.contains(k),
            onChanged: (v) {
              final n = {...set};
              v == true ? n.add(k) : n.remove(k);
              checked.value = n;
            },
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l.nameIn(context.isArabic, namesAr), style: TextStyle(decoration: set.contains(k) ? TextDecoration.lineThrough : null)),
            subtitle: (l.note ?? '').isEmpty ? null : Text(l.note!),
            secondary: Text(q.isEmpty && l.unit == 'to_taste' ? context.tr('to taste', 'على الذوق') : q, style: const TextStyle(fontSize: 16)),
          );
        },
      ),
    );
  }
}

/// Persistent strip of running timers (also shown on the cook screen only; the timers
/// themselves live in [cookTimersProvider]).
class _TimerStrip extends ConsumerStatefulWidget {
  const _TimerStrip();

  @override
  ConsumerState<_TimerStrip> createState() => _TimerStripState();
}

class _TimerStripState extends ConsumerState<_TimerStrip> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(cookTimersProvider).isNotEmpty) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timers = ref.watch(cookTimersProvider);
    if (timers.isEmpty) return const SizedBox.shrink();
    final n = ref.read(cookTimersProvider.notifier);
    final now = ref.read(clockProvider.notifier).now();
    return SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s, vertical: AppSpace.xs),
        children: [
          for (final t in timers)
            Card(
              color: t.isDone(now) ? AppColors.chili.withValues(alpha: 0.2) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
                child: Row(children: [
                  Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 120,
                      child: Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                    ),
                    Text(t.isDone(now) ? context.tr('Done!', 'خلص!') : formatCountdown(t.remainingSec(now)),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                  ]),
                  IconButton(
                    tooltip: t.paused ? context.tr('Resume', 'استكمال') : context.tr('Pause', 'إيقاف مؤقت'),
                    onPressed: t.isDone(now) ? null : () => n.togglePause(t.id),
                    icon: Icon(t.paused ? Icons.play_arrow : Icons.pause),
                  ),
                  IconButton(tooltip: context.tr('Add 1 minute', 'أضف دقيقة'), onPressed: () => n.addMinute(t.id), icon: const Icon(Icons.add_alarm)),
                  IconButton(tooltip: context.tr('Cancel timer', 'إلغاء المؤقت'), onPressed: () => n.cancel(t.id), icon: const Icon(Icons.close)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
