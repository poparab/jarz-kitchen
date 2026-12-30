// The fixed two-week starter menu (assets/seed/starter_menu.json), used by "Fill and confirm my week" for the
// first two weeks the household fills with it.
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

const starterMenuAsset = 'assets/seed/starter_menu.json';

/// Day keys of a starter week, in prep-week order (Friday first).
const starterDayKeys = ['fri', 'sat', 'sun', 'mon', 'tue', 'wed', 'thu'];

class StarterDay {
  final String? breakfast;
  final String? dinner;
  const StarterDay({this.breakfast, this.dinner});
}

class StarterMenu {
  /// Each week has 7 days, Friday first.
  final List<List<StarterDay>> weeks;
  const StarterMenu(this.weeks);

  static StarterMenu? parse(String raw) {
    try {
      final j = jsonDecode(raw);
      return StarterMenu([
        for (final w in (j as Map)['weeks'] as List)
          [
            for (final k in starterDayKeys)
              StarterDay(breakfast: ((w as Map)[k] as Map?)?['breakfast'] as String?, dinner: (w[k] as Map?)?['dinner'] as String?),
          ]
      ]);
    } catch (_) {
      return null;
    }
  }

  /// Starter week [number] (1 = the first), or null past the last one (the automatic draft takes over).
  List<StarterDay>? weekNumber(int number) => number >= 1 && number <= weeks.length ? weeks[number - 1] : null;
}

/// Null when the file is missing or unreadable (then the automatic draft is used).
Future<StarterMenu?> loadStarterMenu() async {
  try {
    return StarterMenu.parse(await rootBundle.loadString(starterMenuAsset));
  } catch (_) {
    return null;
  }
}

final starterMenuProvider = FutureProvider<StarterMenu?>((ref) => loadStarterMenu());
