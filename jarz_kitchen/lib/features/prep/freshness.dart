// The weekly "freshness" model of the Commissary-to-Line system (contract section 7).
//
// When every dinner of the week is already a bag in the freezer (made in the monthly commissary session), Friday and
// the mid-week session stop being protein sessions: they keep the week fresh (greens and crisp veg, creamy sauces,
// quick pickles) and rotate the next 2-3 days of bags from the freezer to the fridge ("thaw wave").
import '../../core/db/database.dart' show FreezerBag;
import '../../core/models/models.dart' show PrepTask;
import '../freezer/freezer_logic.dart' show ThawWavePlan;
import 'scheduler.dart' show SessionTask;
import 'session_builder.dart' show PlannedDish;

const greensKitId = 'cmp-greens-kit';
const cutVegKitId = 'cmp-cut-veg-kit';

/// True when the week has dinners and every one of them is backed by a bag ([stockedDishIds] are the dishes whose
/// bags cover all their planned dinners): the week's sessions are freshness sessions.
bool isFreshnessWeek(List<PlannedDish> planned, Set<String> stockedDishIds) {
  final dinners = planned.where((p) => p.isDinner);
  return dinners.isNotEmpty &&
      dinners.every((d) => stockedDishIds.contains(d.dishId));
}

const _dayEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _dayAr = [
  'الإثنين',
  'الثلاثاء',
  'الأربع',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

String _name(FreezerBag b) =>
    (b.treatment != null && b.treatment!.isNotEmpty) ? b.treatment! : b.label;

String _list(List<FreezerBag> bags, {required bool ar}) => bags
    .map((b) {
      final d = b.cookDay!;
      return '${_name(b)} (${ar ? _dayAr[d.weekday - 1] : _dayEn[d.weekday - 1]})';
    })
    .join(ar ? '، ' : ', ');

/// The "Thaw wave" task: moves the bags of the next 2-3 days from the freezer to the fridge, listing them. Raw seafood
/// and chicken that would outlive their thawed shelf life stay frozen until the night before (the plan says which).
/// Null when no bag is due.
SessionTask? thawWaveTask(ThawWavePlan plan) {
  if (plan.isEmpty) return null;
  final en = StringBuffer('Thaw wave: move to the fridge now');
  final ar = StringBuffer('موجة الفك: انقل للتلاجة دلوقتي');
  if (plan.moveNow.isNotEmpty) {
    en.write(': ${_list(plan.moveNow, ar: false)}');
    ar.write(': ${_list(plan.moveNow, ar: true)}');
  } else {
    en.write(': nothing yet');
    ar.write(': لسه مفيش');
  }
  if (plan.holdForNightBefore.isNotEmpty) {
    en.write(
      '. Keep frozen until the night before: ${_list(plan.holdForNightBefore, ar: false)}',
    );
    ar.write(
      '. سيبهم مجمّدين لحد الليلة اللي قبل: ${_list(plan.holdForNightBefore, ar: true)}',
    );
  }
  return SessionTask(
    'session',
    PrepTask(
      id: 'thaw-wave',
      title: en.toString(),
      titleAr: ar.toString(),
      who: 'her',
      when: 'friday',
      kind: 'hands',
      minutes: 5,
    ),
  );
}

/// The jobs of a freshness session of [kind] (friday | midweek): crisp veg, quick pickles (Friday), a veg top-up
/// (mid-week) and the thaw wave. Creamy sauces come from the planner's own sauce batches, not from here.
///
/// [hasVegKit] / [hasPickle]: the session already makes the greens or cut-veg kit / a pickle as component batches, so the
/// generic crisp-veg and quick-pickle jobs are not added a second time.
List<SessionTask> freshnessTasks({
  required String kind,
  required ThawWavePlan thaw,
  bool hasVegKit = false,
  bool hasPickle = false,
}) {
  final out = <SessionTask>[];
  if (kind == 'friday') {
    if (!hasVegKit) {
      out.add(
        const SessionTask(
          'session',
          PrepTask(
            id: 'fresh-veg',
            title:
                'Wash & chop the crisp veg for 2-3 days of salads (cucumber, tomato, romaine, peppers)',
            titleAr:
                'اغسل وقطّع الخضار المقرمشة لسلطة 2-3 أيام (خيار، طماطم، خس، فلفل)',
            who: 'her',
            when: 'friday',
            kind: 'hands',
            minutes: 20,
          ),
          rank: 4,
        ),
      );
    }
    if (!hasPickle) {
      out.add(
        const SessionTask(
          'session',
          PrepTask(
            id: 'quick-pickles',
            title:
                'Quick pickles: red onion and turnip in vinegar, salt and a little honey',
            titleAr: 'مخلل سريع: بصل أحمر ولفت بخل وملح وشوية عسل',
            who: 'her',
            when: 'friday',
            kind: 'hands',
            minutes: 15,
          ),
          rank: 3,
        ),
      );
    }
  } else if (kind == 'midweek') {
    if (!hasVegKit) {
      out.add(
        const SessionTask(
          'session',
          PrepTask(
            id: 'fresh-veg-mid',
            title: 'Wash & chop fresh veg for the rest of the week',
            titleAr: 'اغسل وقطّع خضار طازة لباقي الأسبوع',
            who: 'her',
            when: 'friday',
            kind: 'hands',
            minutes: 15,
          ),
          rank: 4,
        ),
      );
    }
  } else {
    return const [];
  }
  final wave = thawWaveTask(thaw);
  if (wave != null) out.add(wave);
  return out;
}
