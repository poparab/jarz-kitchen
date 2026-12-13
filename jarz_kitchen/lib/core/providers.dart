// SHARED CONTRACT — global providers. Module workers must NOT edit this file.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'db/database.dart';

/// The single app database. Overridden in main() and in tests.
final dbProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('dbProvider must be overridden'));

const _uuid = Uuid();

/// New row id for anything the user creates.
String newId() => _uuid.v4();

/// Today's date at local midnight.
DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// [d] moved by [n] calendar days. A date-only value (local midnight) stays date-only; any other value keeps
/// its time of day. Unlike `d.add(Duration(days: n))` this is exact across a daylight-saving change
/// (Egypt: last Friday of April; on 30 Apr 2027 local midnight does not exist and `DateTime(2027, 4, 30)`
/// is 01:00, which still counts as date-only here) (R2-C13).
DateTime addDays(DateTime d, int n) {
  if (d.isUtc) return DateTime.utc(d.year, d.month, d.day + n, d.hour, d.minute, d.second, d.millisecond);
  if (d == DateTime(d.year, d.month, d.day)) return DateTime(d.year, d.month, d.day + n);
  return DateTime(d.year, d.month, d.day + n, d.hour, d.minute, d.second, d.millisecond);
}

/// Whole calendar days from [a] to [b] (dates only; the time of day and DST never count).
int daysBetweenDates(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// The Friday that starts the prep week containing [d] (Fri..Thu).
DateTime prepWeekStart(DateTime d) {
  final day = dateOnly(d);
  final back = (day.weekday - DateTime.friday) % 7; // Fri=5
  return addDays(day, -back);
}

/// The prep week (Friday) that planning and shopping open on: on Thursday the current week is
/// ending, so it is the coming week; any other day it is the current week.
DateTime planningWeekStart(DateTime d) {
  final start = prepWeekStart(d);
  return dateOnly(d).weekday == DateTime.thursday ? addDays(start, 7) : start;
}

/// Person ids.
const him = 'him';
const her = 'her';
