// One place for the numbers the prep, freezer, Today and Plan screens all quote. Labels are built
// from these, so a window or a shelf life is never written as a literal in a string.

/// Friday big prep starts at 17:00 and has 3.5 h (17:00-20:30, the shop walk included).
const fridayStartHour = 17;
const fridayStartMinute = 0;
const fridayWindowMin = 210;

/// Saturday short prep starts at 10:00; dinner is about 19:00 (used to count marinating hours).
const saturdayStartHour = 10;
const dinnerHour = 19;

/// Mid-week sauce session: at most this many minutes of hands-on work (soft cap: over it, the
/// jobs are named instead of a second night being invented).
const midweekHandsCapMin = 45;

/// Saturday short prep (chef's night cooking is in the evening and not counted).
const saturdayWindowMin = 60;

/// Mid-week (second freshness session) hands-on cap when the week runs on commissary stock.
const midweekFreshnessCapMin = 60;

/// Friday freshness guide when every dinner is a stocked bag (greens, kits, sauces, pickles, thaw wave): he is ready to give
/// Friday up to 4 hours. A soft guide, never a hard cap: freshness weeks show an estimate and no "over the window" warning.
const fridayFreshnessWindowMin = 240;

/// Weeknight active-time rules: <=15m preferred (info nudge above), <=30m max (warn above).
/// Passive oven, air-fryer, or pressure-cooker time is unlimited.
const weeknightPreferredActiveMin = 15;
const weeknightMaxActiveMin = 30;

/// A jar or bag with this many days or fewer left is "use first"; fridge soon = 1 day, freezer
/// soon = 14 days; the freezer shelf is 90 days.
const useFirstDays = 2;
const fridgeSoonDays = 1;
const freezerSoonDays = 14;
const freezerShelfDays = 90;

/// A dinner cooked this many days after packing (Friday to Sunday) stays in the fridge; later ones freeze.
const fridgeDinnerDays = 2;

String _two(int n) => n.toString().padLeft(2, '0');

/// "17:00" (Friday start) and "20:30" (Friday end), from the constants.
String get fridayStartText => '${_two(fridayStartHour)}:${_two(fridayStartMinute)}';
String get fridayEndText {
  final m = fridayStartHour * 60 + fridayStartMinute + fridayWindowMin;
  return '${_two(m ~/ 60 % 24)}:${_two(m % 60)}';
}

/// "3.5" (hours of the Friday window).
String get fridayWindowHoursText {
  final h = fridayWindowMin / 60;
  return h == h.roundToDouble() ? h.toStringAsFixed(0) : h.toStringAsFixed(1);
}

/// Window of a prep session kind in minutes: friday | saturday | midweek (hands-on cap).
///
/// [freshness]: the week's dinners all come from commissary stock, so the sessions only keep things fresh (greens,
/// sauces, pickles, the thaw wave): Friday is capped at [fridayFreshnessWindowMin], mid-week at [midweekFreshnessCapMin].
int sessionWindowMin(String kind, {bool freshness = false}) => switch (kind) {
      'friday' => freshness ? fridayFreshnessWindowMin : fridayWindowMin,
      'midweek' => freshness ? midweekFreshnessCapMin : midweekHandsCapMin,
      _ => saturdayWindowMin,
    };
