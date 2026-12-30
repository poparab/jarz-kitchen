import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/clock.dart';
import '../../core/data/seeder.dart';
import '../../core/data/settings_repo.dart' show getSetting, setSetting, settingProvider;
import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/person_names.dart';
import '../../core/serial_queue.dart';
import '../../core/widgets/tap_guard.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/push/web_push_card.dart';
import '../../core/sync/backend.dart';
import '../../core/sync/settings_repo.dart';
import '../../core/sync/sync_providers.dart';
import '../../core/theme/app_theme.dart';
import '../auth/sign_in_panel.dart';
import '../coach/sprint.dart';
import '../coach/sprint_repository.dart' show sprintListProvider;
import '../coach/sprint_screen.dart' show sprintName;
import '../planner/rules/calorie_mode.dart';
import '../planner/rules/breakfast_rules.dart';
import '../prep/midweek_day_picker.dart';
import '../prep/prep_list.dart' show weekdayOfDayIndex;
import '../prep/prep_repository.dart' show midweekIndexProvider;
import '../security/app_lock.dart';
import '../track/reminders.dart';
import '../track/reminders_config.dart';
import 'data_transfer.dart';

const appVersion = 'Jarz Kitchen';

final _applianceQueue = SerialQueue();

final _peopleProvider = StreamProvider<List<Person>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.people)..where((p) => p.deleted.equals(false))..orderBy([(p) => OrderingTerm.desc(p.portionFactor)])).watch();
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Settings', 'الإعدادات'))),
      body: ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
        const _LanguageCard(),
        const _DeviceCard(),
        const _SecurityCard(),
        const _PeopleCard(),
        const _KitchenCard(),
        const _CaloriesCard(),
        const _BackendCard(),
        // Web: reminders arrive as web push (the on-device scheduler below only exists in the Android app).
        if (kIsWeb) const WebPushCard() else const _RemindersCard(),
        const _AiCard(),
        const _DataCard(),
        const _AboutCard(),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children, {this.icon});
  final String title;
  final IconData? icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsetsDirectional.only(bottom: AppSpace.m),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [if (icon != null) ...[Icon(icon), const SizedBox(width: 8)], Flexible(child: Text(title, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis))]),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );
}

void _snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

// ------------------------------------------------------------------ calories

/// Relaxed (default): the draft cooks for taste and only limits rich dinners. Off: it keeps to the daily kcal cap.
class _CaloriesCard extends ConsumerWidget {
  const _CaloriesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final relaxed = caloriesRelaxed(ref.watch(settingProvider(calorieModeKey)).value);
    return _Section(context.tr('Meals', 'الوجبات'), icon: Icons.restaurant_menu, [
      SwitchListTile(
        key: const Key('calorie-mode'),
        contentPadding: EdgeInsets.zero,
        title: Text(context.tr('Taste first (relaxed calories)', 'الطعم الأول (سعرات مرنة)')),
        subtitle: Text(context.tr('At most $maxRichDinnersPerWeek rich dinners a week. Off: keep to the daily calories.',
            'أقصى حاجة $maxRichDinnersPerWeek عشا دسم في الأسبوع. مقفول: التزم بسعرات اليوم.')),
        value: relaxed,
        onChanged: (v) => setSetting(ref.read(dbProvider), calorieModeKey, v ? calorieRelaxed : calorieStrict),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ language

/// Appliances the kitchen has: the planner skips breakfasts that need one that is missing.
class _KitchenCard extends ConsumerWidget {
  const _KitchenCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final have = parseAppliances(ref.watch(settingProvider(appliancesKey)).value);
    String label(String a) => switch (a) {
          'microwave' => context.tr('Microwave', 'ميكروويف'),
          'air_fryer' => context.tr('Air fryer', 'القلاية الهوائية'),
          'toaster' => context.tr('Toaster', 'محمصة'),
          _ => context.tr('Electric grill', 'شواية كهربائية'),
        };
    return _Section(context.tr('Kitchen appliances', 'أجهزة المطبخ'), icon: Icons.microwave_outlined, [
      Text(context.tr('Breakfasts that need a missing appliance are not planned.', 'الفطار اللي محتاج جهاز مش موجود مش هيتخطط.')),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final a in allAppliances)
          FilterChip(
            label: Text(label(a)),
            selected: have.contains(a),
            // Read the stored list inside a queue: two quick chip taps both persist.
            onSelected: (v) => _applianceQueue.run(() async {
              final db = ref.read(dbProvider);
              final next = {...parseAppliances(await getSetting(db, appliancesKey))};
              v ? next.add(a) : next.remove(a);
              await setSetting(db, appliancesKey, jsonEncode(allAppliances.where(next.contains).toList()));
            }),
          ),
      ]),
      const SizedBox(height: 8),
      ListTile(
        contentPadding: EdgeInsets.zero,
        minVerticalPadding: 12,
        leading: const Icon(Icons.event_repeat),
        title: Text(context.tr('Mid-week sauce day', 'يوم تحضير منتصف الأسبوع')),
        subtitle: Text(DateFormat('EEEE', Localizations.localeOf(context).toLanguageTag())
            .format(DateTime(2024, 1, weekdayOfDayIndex(ref.watch(midweekIndexProvider))))),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showMidweekDayPicker(context, ref),
      ),
    ]);
  }
}

class _LanguageCard extends ConsumerWidget {
  const _LanguageCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(settingProvider(appLanguageKey)).value == 'ar' ? 'ar' : 'en';
    return _Section('Language / اللغة', icon: Icons.language, [
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'en', label: Text('English')),
            ButtonSegment(value: 'ar', label: Text('العربية')),
          ],
          selected: {lang},
          onSelectionChanged: (s) async {
            final db = ref.read(dbProvider);
            await setSetting(db, appLanguageKey, s.first);
            // Re-schedule reminders so notifications switch language too.
            try {
              await applyReminders(db);
            } catch (_) {}
          },
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ device

class _DeviceCard extends ConsumerWidget {
  const _DeviceCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.watch(settingValueProvider('device.person')).value;
    return _Section(context.tr('This phone belongs to', 'التليفون ده بتاع'), icon: Icons.phone_android, [
      SegmentedButton<String>(
        segments: [ButtonSegment(value: 'him', label: FittedBox(fit: BoxFit.scaleDown, child: Text(personLabelById(context, 'him'), maxLines: 1, softWrap: false))), ButtonSegment(value: 'her', label: FittedBox(fit: BoxFit.scaleDown, child: Text(personLabelById(context, 'her'), maxLines: 1, softWrap: false)))],
        emptySelectionAllowed: true,
        selected: {if (person == 'him' || person == 'her') person!},
        onSelectionChanged: (s) {
          if (s.isNotEmpty) ref.read(settingsRepoProvider).set('device.person', s.first);
        },
      ),
      if (person != 'him' && person != 'her') Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(context.tr('Not set yet. Pick one so weigh-ins and workouts go to the right person.', 'لسه ما اتحددش. اختار واحد عشان الوزن والتمارين تتسجل للشخص الصح.'))),
    ]);
  }
}

// ------------------------------------------------------------------ security

class _SecurityCard extends ConsumerWidget {
  const _SecurityCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) return const SizedBox.shrink();
    final supported = ref.watch(lockSupportedProvider).value ?? false;
    if (!supported) return const SizedBox.shrink();
    final on = ref.watch(settingValueProvider(biometricSettingKey)).value == 'true';
    return _Section(context.tr('Security', 'الأمان'), icon: Icons.fingerprint, [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.tr('Unlock with fingerprint / face', 'افتح بالبصمة / الوجه')),
        subtitle: Text(context.tr('Asked when the app opens and after 2 minutes away. The phone PIN works too.', 'بيتطلب عند فتح التطبيق وبعد دقيقتين برّه. رقم القفل بتاع التليفون بيشتغل برضه.')),
        value: on,
        onChanged: (v) async {
          final repo = ref.read(settingsRepoProvider);
          if (!v) {
            await repo.set(biometricSettingKey, 'false');
            return;
          }
          final ok = await authenticateUser(context.tr('Confirm to turn on the lock', 'أكّد لتشغيل القفل'));
          if (ok) await repo.set(biometricSettingKey, 'true');
        },
      ),
    ]);
  }
}

// ------------------------------------------------------------------ people

class _PeopleCard extends ConsumerWidget {
  const _PeopleCard();

  String _range(BuildContext c, int? a, int? b, String unit) => a == null && b == null ? c.tr('not set', 'غير محدد') : '${a ?? '?'}${b == null ? '' : '-$b'} $unit';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(_peopleProvider).value ?? const <Person>[];
    return _Section(context.tr('Targets', 'الأهداف'), icon: Icons.track_changes, [
      if (people.isEmpty) Text(context.tr('No people yet. Use "Reseed missing content" under Data.', 'مفيش أشخاص لسه. استخدم "إضافة المحتوى الناقص" تحت البيانات.')),
      for (final p in people)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(backgroundColor: p.id == 'him' ? AppColors.him : AppColors.her, child: Text(_pName(context, p).isEmpty ? '?' : _pName(context, p)[0], style: const TextStyle(color: Colors.white))),
          title: Text(_pName(context, p)),
          subtitle: Text(context.tr(
              '${_range(context, p.kcalMin, p.kcalMax, 'kcal')} · protein ${_range(context, p.proteinMinG, p.proteinMaxG, 'g')} · fiber ${p.fiberMinG ?? '?'} g+'
                  '${p.goalKg == null ? '' : ' · long-term goal ${p.goalKg!.toStringAsFixed(0)} kg'}'
                  '\nAvoids: ${_exList(context, p.exclusionsJson, ', ')}',
              '${_range(context, p.kcalMin, p.kcalMax, 'سعرة')} · بروتين ${_range(context, p.proteinMinG, p.proteinMaxG, 'جم')} · ألياف ${p.fiberMinG ?? '?'} جم+'
                  '${p.goalKg == null ? '' : ' · الهدف البعيد ${p.goalKg!.toStringAsFixed(0)} كجم'}'
                  '\nيتجنّب: ${_exList(context, p.exclusionsJson, '، ')}')),
          isThreeLine: true,
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _edit(context, ref, p),
        ),
    ]);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Person p) async {
    String t(num? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');
    final kMin = TextEditingController(text: t(p.kcalMin)), kMax = TextEditingController(text: t(p.kcalMax));
    final pMin = TextEditingController(text: t(p.proteinMinG)), pMax = TextEditingController(text: t(p.proteinMaxG));
    final nameC = TextEditingController(text: _pName(context, p));
    final fib = TextEditingController(text: t(p.fiberMinG)), goal = TextEditingController(text: t(p.goalKg));
    final picked = decodeStrings(p.exclusionsJson).toSet();
    final options = exclusionOptionsFor(p.id, picked);
    Widget num2(TextEditingController a, String la, TextEditingController b, String lb) => Row(children: [
          Expanded(child: TextField(controller: a, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: la))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: b, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: lb))),
        ]);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('${_pName(context, p)}: targets', 'أهداف ${_pName(context, p)}')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameC, decoration: InputDecoration(labelText: context.tr('Name', 'الاسم'))),
            num2(kMin, context.tr('kcal min', 'أقل سعرات'), kMax, context.tr('kcal max', 'أعلى سعرات')),
            num2(pMin, context.tr('Protein min (g)', 'أقل بروتين (جم)'), pMax, context.tr('Protein max (g)', 'أعلى بروتين (جم)')),
            num2(fib, context.tr('Fiber min (g)', 'أقل ألياف (جم)'), goal, context.tr('Long-term goal weight (kg)', 'الوزن المستهدف البعيد (كجم)')),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(context.tr('Avoids', 'يتجنّب'), style: Theme.of(context).textTheme.labelLarge),
              ),
            ),
            StatefulBuilder(
              builder: (c2, setS) => Wrap(spacing: 6, runSpacing: 0, children: [
                for (final k in options)
                  FilterChip(
                    label: Text(exclusionLabel(c2, k)),
                    selected: picked.contains(k),
                    onSelected: (v) => setS(() => v ? picked.add(k) : picked.remove(k)),
                  ),
              ]),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => popOnce(c, false), child: Text(context.tr('Cancel', 'إلغاء'))),
          FilledButton(onPressed: () => popOnce(c, true), child: Text(context.tr('Save', 'حفظ'))),
        ],
      ),
    );
    if (ok != true) return;
    int? i(TextEditingController c) => int.tryParse(c.text.trim());
    await savePersonTargets(
      ref.read(dbProvider),
      p.id,
      kcalMin: i(kMin),
      kcalMax: i(kMax),
      proteinMin: i(pMin),
      proteinMax: i(pMax),
      fiberMin: i(fib),
      goalKg: double.tryParse(goal.text.trim()),
      exclusions: options.where(picked.contains).toList(),
      name: nameC.text.trim() == _pName(context, p) ? null : nameC.text,
    );
  }
}

String _pName(BuildContext c, Person p) => resolvePersonName(c, p.id, p.name);

const _exclusionKeys = [
  'allergen:oats',
  'allergen:quinoa',
  'allergen:wheat_bran',
  'allergen:bulgur',
  'no_pork',
  'no_alcohol',
  'no_cabbage',
  'no_minced_chicken',
  'no_salmon',
  'dislike:mullet',
  'dislike:canned_tuna',
  'dislike:chicken_liver',
  'no_molokhia',
  'no_okra',
  'no_mushrooms',
];

/// What both of them avoid (allergies, religion, the household's cabbage rule).
const _commonExclusions = ['allergen:oats', 'allergen:quinoa', 'allergen:wheat_bran', 'allergen:bulgur', 'no_pork', 'no_alcohol', 'no_cabbage'];
const _himExclusions = ['no_minced_chicken', 'no_salmon', 'dislike:mullet', 'dislike:canned_tuna', 'dislike:chicken_liver'];
const _herExclusions = ['no_molokhia', 'no_okra', 'no_mushrooms'];

/// The avoid chips of one person's targets dialog (R6-P3): the shared rules plus HIS OWN or HER OWN list, never the
/// other person's. Anything already picked stays in the list so it can be un-ticked.
List<String> exclusionOptionsFor(String personId, Set<String> picked) {
  final own = switch (personId) {
    'him' => [..._commonExclusions, ..._himExclusions],
    'her' => [..._commonExclusions, ..._herExclusions],
    _ => _exclusionKeys,
  };
  return [...own, ...picked.where((k) => !own.contains(k))];
}

const _exAr = {
  'oats': 'شوفان',
  'quinoa': 'كينوا',
  'wheat bran': 'نخالة القمح',
  'bulgur': 'برغل',
  'pork': 'لحم الخنزير',
  'alcohol': 'كحول',
  'cabbage': 'كرنب',
  'minced chicken': 'فراخ مفرومة',
  'salmon': 'سلمون',
  'mullet': 'بوري',
  'canned tuna': 'تونة معلبة',
  'chicken liver': 'كبدة فراخ',
  'molokhia': 'ملوخية',
  'okra': 'بامية',
  'mushrooms': 'مشروم',
};

/// "allergen:oats" -> "Oats (allergy)" / "no_pork" -> "No pork" (Arabic equivalents in Arabic).
String exclusionLabel(BuildContext c, String key) {
  String cap(String t) => t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  String name(String raw) => raw.replaceAll('_', ' ').trim().toLowerCase();
  String ar(String n) => _exAr[n] ?? n;
  // Rule tags that are not a plain "no X": say what they cover.
  switch (key) {
    case 'unavailable':
      return c.tr('Not sold nearby: capers, scallions', 'مش موجود قريب: كبر، بصل أخضر');
    case 'her_excluded':
      return c.tr('Her dislikes: molokhia, okra, mushrooms', 'مش بتحبهم: ملوخية، بامية، مشروم');
    case 'high_mercury':
      return c.tr('High-mercury fish', 'سمك عالي الزئبق');
    case 'raw_fish':
      return c.tr('Raw fish', 'سمك نيّ');
  }
  if (key.startsWith('allergen:')) {
    final n = name(key.substring(9));
    return c.isArabic ? '${ar(n)} (حساسية)' : '${cap(n)} (allergy)';
  }
  if (key.startsWith('dislike:')) {
    final n = name(key.substring(8));
    return c.isArabic ? '${ar(n)} (مش بيحبها)' : '${cap(n)} (dislike)';
  }
  if (key.startsWith('no_')) {
    final n = name(key.substring(3));
    return c.isArabic ? 'من غير ${ar(n)}' : 'No $n';
  }
  return cap(name(key));
}

String _exList(BuildContext c, String json, String sep) {
  final l = decodeStrings(json).map((k) => exclusionLabel(c, k)).toList();
  return l.isEmpty ? c.tr('nothing extra', 'مفيش حاجة زيادة') : l.join(sep);
}

// ------------------------------------------------------------------ backend

String _who(BuildContext c, String? person) =>
    person == 'him' || person == 'her' ? personLabelById(c, person!) : c.tr('you', 'حضرتك');

class _BackendCard extends ConsumerStatefulWidget {
  const _BackendCard();
  @override
  ConsumerState<_BackendCard> createState() => _BackendCardState();
}

class _BackendCardState extends ConsumerState<_BackendCard> {
  final _url = TextEditingController();
  final _key = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    loadBackendConfig(ref.read(settingsRepoProvider)).then((c) {
      if (!mounted) return;
      setState(() {
        _url.text = c.url;
        _key.text = c.anonKey;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(backendControllerProvider);
    final sync = ref.watch(syncControllerProvider);
    final fmt = DateFormat('d MMM HH:mm', Localizations.localeOf(context).toLanguageTag());
    final statusText = switch (b.status) {
      BackendStatus.notConfigured => context.tr('Not connected. The app works fully offline.', 'غير متصل. التطبيق شغّال بالكامل بدون إنترنت.'),
      BackendStatus.signedOut => context.tr('Backend set. Sign in to sync.', 'تم إعداد الخادم. سجّل الدخول للمزامنة.'),
      BackendStatus.ready => context.tr('Signed in as ${_who(context, b.person)}.', 'مسجّل الدخول باسم ${_who(context, b.person)}.'),
      BackendStatus.error => b.message ?? context.tr('Backend problem.', 'مشكلة في الخادم.'),
    };
    return _Section(context.tr('Backend and sync', 'الخادم والمزامنة'), icon: Icons.cloud_sync_outlined, [
      if (b.checking) const LinearProgressIndicator(),
      Text(statusText, style: b.status == BackendStatus.error ? TextStyle(color: Theme.of(context).colorScheme.error) : null),
      const SizedBox(height: 8),
      if (_loaded) ...[
        TextField(controller: _url, decoration: const InputDecoration(labelText: 'Supabase URL', hintText: 'https://xxxx.supabase.co')),
        TextField(controller: _key, obscureText: true, decoration: InputDecoration(labelText: context.tr('Anon key', 'مفتاح Anon'))),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(onPressed: () => ref.read(backendControllerProvider.notifier).saveConfig(_url.text, _key.text), child: Text(context.tr('Save connection', 'احفظ الاتصال'))),
        ),
      ],
      if (b.status == BackendStatus.signedOut || (b.status == BackendStatus.error && b.email == null && !b.checking && _url.text.isNotEmpty)) ...[
        const SignInPanel(),
      ],
      if (b.status == BackendStatus.ready || b.email != null) ...[
        Text(b.householdId == null ? context.tr('Household: none yet. Ask the project owner to add this account.', 'الأسرة: لسه مفيش. اطلب من صاحب المشروع يضيف الحساب ده.') : context.tr('Household: ${b.householdId!.substring(0, 8)}...', 'الأسرة: ${b.householdId!.substring(0, 8)}...')),
        const SizedBox(height: 8),
        Row(children: [
          if (b.ready)
            Expanded(
              child: FilledButton.icon(
                onPressed: sync.running ? null : () => ref.read(syncControllerProvider.notifier).syncNow(),
                icon: sync.running ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.sync),
                label: Text(sync.running ? context.tr('Syncing...', 'جاري المزامنة...') : context.tr('Sync now', 'زامن الآن')),
              ),
            ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: () => ref.read(backendControllerProvider.notifier).signOut(), child: Text(context.tr('Sign out', 'تسجيل الخروج'))),
        ]),
        const SizedBox(height: 4),
        Text(context.tr('Last sync: ${sync.lastAt == null ? 'never' : fmt.format(sync.lastAt!)}${sync.summary == null ? '' : ' (${sync.summary})'}', 'آخر مزامنة: ${sync.lastAt == null ? 'أبدًا' : fmt.format(sync.lastAt!)}${sync.summary == null ? '' : ' (${sync.summary})'}')),
        if (sync.error != null) Text(sync.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
      const SizedBox(height: 4),
      Text(context.tr('Changing the URL or key needs an app restart to take effect.', 'تغيير الرابط أو المفتاح محتاج إعادة تشغيل التطبيق.'), style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}

// ------------------------------------------------------------------ reminders

class _RemindersCard extends ConsumerStatefulWidget {
  const _RemindersCard();
  @override
  ConsumerState<_RemindersCard> createState() => _RemindersCardState();
}

class _RemindersCardState extends ConsumerState<_RemindersCard> {
  RemindersConfig? _c;

  @override
  void initState() {
    super.initState();
    loadReminders(ref.read(dbProvider)).then((c) {
      if (mounted) setState(() => _c = c);
    });
  }

  Future<void> _save(RemindersConfig c) async {
    setState(() => _c = c);
    try {
      await saveReminders(ref.read(dbProvider), c); // writes the setting and re-schedules
    } catch (e) {
      if (mounted) _snack(context, context.tr('Saved, but scheduling failed: $e', 'تم الحفظ لكن الجدولة فشلت: $e'));
    }
  }

  Future<ReminderSlot> _pickTime(ReminderSlot s) async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: s.hour, minute: s.minute));
    return t == null ? s : ReminderSlot(on: s.on, weekday: s.weekday, hour: t.hour, minute: t.minute);
  }

  Map<int, String> get _days => {
        1: context.tr('Mon', 'الاثنين'),
        2: context.tr('Tue', 'الثلاثاء'),
        3: context.tr('Wed', 'الأربعاء'),
        4: context.tr('Thu', 'الخميس'),
        5: context.tr('Fri', 'الجمعة'),
        6: context.tr('Sat', 'السبت'),
        7: context.tr('Sun', 'الأحد'),
      };

  /// [key] is the stable slot id (weighIn | rateDinner | planWeek), [label] the shown name.
  Widget _row(String key, String label, ReminderSlot s, ReminderSlot Function(ReminderSlot) wrap, {bool weekly = true}) {
    final c = _c!;
    return Row(children: [
      Switch(value: s.on, onChanged: c.enabled ? (v) => _save(_replace(key, ReminderSlot(on: v, weekday: s.weekday, hour: s.hour, minute: s.minute))) : null),
      Expanded(child: Text(label)),
      if (weekly)
        DropdownButton<int>(
          value: s.weekday ?? 5,
          items: [for (final e in _days.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => _save(_replace(key, ReminderSlot(on: s.on, weekday: v, hour: s.hour, minute: s.minute))),
        ),
      TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
        onPressed: () async => _save(_replace(key, await _pickTime(s))),
        child: Text('${s.hour.toString().padLeft(2, '0')}:${s.minute.toString().padLeft(2, '0')}'),
      ),
    ]);
  }

  RemindersConfig _replace(String key, ReminderSlot s) {
    final c = _c!;
    return RemindersConfig(
      enabled: c.enabled,
      weighIn: key == 'weighIn' ? s : c.weighIn,
      rateDinner: key == 'rateDinner' ? s : c.rateDinner,
      planWeek: key == 'planWeek' ? s : c.planWeek,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return _Section(context.tr('Reminders', 'التذكيرات'), icon: Icons.notifications_active_outlined, [
      if (c == null) const LinearProgressIndicator() else ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('Reminders on', 'التذكيرات شغّالة')),
          value: c.enabled,
          onChanged: (v) => _save(RemindersConfig(enabled: v, weighIn: c.weighIn, rateDinner: c.rateDinner, planWeek: c.planWeek)),
        ),
        _row('weighIn', context.tr('Weigh-in', 'الوزن'), c.weighIn, (s) => s),
        _row('rateDinner', context.tr('Rate dinner', 'تقييم العشاء'), c.rateDinner, (s) => s, weekly: false),
        _row('planWeek', context.tr('Plan the week', 'تخطيط الأسبوع'), c.planWeek, (s) => s),
      ],
    ]);
  }
}

// ------------------------------------------------------------------ AI note

class _AiCard extends StatelessWidget {
  const _AiCard();
  @override
  Widget build(BuildContext context) => _Section(context.tr('AI helpers', 'مساعدو الذكاء الاصطناعي'), icon: Icons.auto_awesome_outlined, [
        Text(context.tr(
            'Recipe reading from photos or free text, the weekly coach and dish scouting use the backend and share a monthly cap. '
                'When the cap is reached they say so; everything else keeps working offline.',
            'قراءة الوصفات من الصور أو النص، والمدرّب الأسبوعي، واستكشاف الأكلات بيستخدموا الخادم وليهم حد شهري مشترك. '
                'لما الحد يخلص هيقولوا كده، وباقي التطبيق بيشتغل بدون إنترنت.')),
      ]);
}

// ------------------------------------------------------------------ data

String _importError(BuildContext c, String m) => switch (m) {
      'That file is not valid JSON.' => c.tr(m, 'الملف ده مش JSON صحيح.'),
      'That file is not a Jarz Kitchen export.' => c.tr(m, 'الملف ده مش نسخة تصدير من مطبخ جارز.'),
      _ => m,
    };

class _DataCard extends ConsumerWidget {
  const _DataCard();

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    try {
      final text = await exportAllJson(ref.read(dbProvider));
      final name = 'jarz_kitchen_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json';
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(utf8.encode(text), mimeType: 'application/json', name: name)],
        fileNameOverrides: [name],
        subject: context.tr('Jarz Kitchen backup', 'نسخة احتياطية من مطبخ جارز'),
      ));
    } catch (e) {
      if (context.mounted) _snack(context, context.tr('Export failed: $e', 'فشل التصدير: $e'));
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
      if (f == null) return;
      final text = utf8.decode(await f.readAsBytes());
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(c.tr('Import data?', 'استيراد البيانات؟')),
          content: Text(c.tr('Merge "${f.name}" into this phone. Newer changes on this phone are kept; older ones are replaced by the file.', 'دمج "${f.name}" في التليفون ده. التغييرات الأحدث على التليفون بتفضل، والأقدم بيستبدلها الملف.')),
          actions: [
            TextButton(onPressed: () => popOnce(c, false), child: Text(c.tr('Cancel', 'إلغاء'))),
            FilledButton(onPressed: () => popOnce(c, true), child: Text(c.tr('Import', 'استيراد'))),
          ],
        ),
      );
      if (ok != true) return;
      final r = await importAllJson(ref.read(dbProvider), text);
      if (context.mounted) _snack(context, context.tr('Imported ${r.rows} changed rows from ${r.tables} tables.', 'تم استيراد ${r.rows} صف متغيّر من ${r.tables} جدول.'));
    } on FormatException catch (e) {
      if (context.mounted) _snack(context, _importError(context, e.message));
    } catch (e) {
      if (context.mounted) _snack(context, context.tr('Import failed: $e', 'فشل الاستيراد: $e'));
    }
  }

  Future<void> _reseed(BuildContext context, WidgetRef ref) async {
    try {
      await reseedMissing(ref.read(dbProvider));
      if (context.mounted) _snack(context, context.tr('Missing seed content added. Nothing you changed was touched.', 'تمت إضافة المحتوى الناقص. ولا حاجة غيّرتها اتلمست.'));
    } catch (e) {
      if (context.mounted) _snack(context, context.tr('Reseed failed: $e', 'فشلت إضافة المحتوى: $e'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section(context.tr('Data', 'البيانات'), icon: Icons.storage_outlined, [
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.ios_share), title: Text(context.tr('Export all data (JSON)', 'تصدير كل البيانات (JSON)')), onTap: () => _export(context, ref)),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.file_open_outlined), title: Text(context.tr('Import from JSON', 'استيراد من JSON')), onTap: () => _import(context, ref)),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.restore), title: Text(context.tr('Reseed missing content', 'إضافة المحتوى الناقص')), subtitle: Text(context.tr('Adds seed dishes, ingredients and exercises that are not here yet.', 'بيضيف الأكلات والمكونات والتمارين الأساسية اللي مش موجودة لسه.')), onTap: () => _reseed(context, ref)),
    ]);
  }
}

class _AboutCard extends ConsumerWidget {
  const _AboutCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sprint = activeSprint(ref.watch(sprintListProvider), ref.watch(todayProvider));
    return _Section(context.tr('About', 'عن التطبيق'), icon: Icons.info_outline, [
        Text(sprint == null ? appVersion : '$appVersion · ${sprintName(context, sprint)}'),
        Text(context.tr('Private kitchen app for two. Works offline; syncs when connected.', 'تطبيق مطبخ خاص لاتنين. بيشتغل بدون إنترنت ويزامن لما يتصل.')),
      ]);
  }
}
