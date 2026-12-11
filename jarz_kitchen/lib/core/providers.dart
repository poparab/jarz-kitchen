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

/// The Friday that starts the prep week containing [d] (Fri..Thu).
DateTime prepWeekStart(DateTime d) {
  final day = dateOnly(d);
  final back = (day.weekday - DateTime.friday) % 7; // Fri=5
  return day.subtract(Duration(days: back));
}

/// The prep week (Friday) that planning and shopping open on: on Thursday the current week is
/// ending, so it is the coming week; any other day it is the current week.
DateTime planningWeekStart(DateTime d) {
  final start = prepWeekStart(d);
  return dateOnly(d).weekday == DateTime.thursday ? start.add(const Duration(days: 7)) : start;
}

/// Person ids.
const him = 'him';
const her = 'her';
