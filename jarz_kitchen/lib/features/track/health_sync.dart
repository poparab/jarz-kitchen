// Health Connect sync (Android only; every function is a safe no-op on web / other platforms).
// Reads weight, steps, sleep, blood pressure and workouts for THIS phone's owner
// (Settings key `device.person` = him | her) and writes them into WeighIns / DailyMetrics.
import 'dart:io' show Platform;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:health/health.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';
import 'track_repository.dart';

/// A workout recorded by a watch or another app, handed to the TRAIN worker.
class HealthWorkout {
  final String type; // Health Connect activity name, e.g. SWIMMING_POOL, WALKING, STRENGTH_TRAINING
  final DateTime start;
  final DateTime end;
  final double? kcal;
  final double? distanceM;
  final int? steps;
  const HealthWorkout({
    required this.type,
    required this.start,
    required this.end,
    this.kcal,
    this.distanceM,
    this.steps,
  });

  Duration get duration => end.difference(start);
  bool get isSwim => type.contains('SWIMMING');
  bool get isWalk => type.contains('WALKING') || type.contains('HIKING');
  bool get isStrength => type.contains('STRENGTH') || type.contains('WEIGHTLIFTING');
}

class HealthSyncResult {
  final bool available;
  final bool granted;
  final int weighIns;
  final int days;
  final String? message;
  const HealthSyncResult({
    this.available = false,
    this.granted = false,
    this.weighIns = 0,
    this.days = 0,
    this.message,
  });
}

bool get healthSupported => !kIsWeb && Platform.isAndroid;

const _readTypes = <HealthDataType>[
  HealthDataType.WEIGHT,
  HealthDataType.STEPS,
  HealthDataType.SLEEP_SESSION,
  HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
  HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
  HealthDataType.WORKOUT,
  HealthDataType.HEART_RATE,
  // Write access for the TRAIN module (finished workouts, swims with distance) and weigh-ins.
  HealthDataType.DISTANCE_DELTA,
  HealthDataType.ACTIVE_ENERGY_BURNED,
  HealthDataType.TOTAL_CALORIES_BURNED,
];

const _writeTypes = {
  HealthDataType.WEIGHT,
  HealthDataType.WORKOUT,
  HealthDataType.DISTANCE_DELTA,
  HealthDataType.ACTIVE_ENERGY_BURNED,
  HealthDataType.TOTAL_CALORIES_BURNED,
};

final List<HealthDataAccess> _readWrite = [
  for (final t in _readTypes) _writeTypes.contains(t) ? HealthDataAccess.READ_WRITE : HealthDataAccess.READ,
];

final Health _health = Health();
bool _configured = false;

Future<bool> _prepare() async {
  if (!healthSupported) return false;
  try {
    if (!_configured) {
      await _health.configure();
      _configured = true;
    }
    return await _health.isHealthConnectAvailable();
  } catch (e) {
    debugPrint('Health Connect unavailable: $e');
    return false;
  }
}

/// True when Health Connect is installed and usable on this phone.
Future<bool> healthAvailable() => _prepare();

/// Opens the Health Connect permission dialog. Returns true when at least one type was granted.
Future<bool> requestHealthPermissions() async {
  if (!await _prepare()) return false;
  try {
    return await _health.requestAuthorization(_readTypes, permissions: _readWrite);
  } catch (e) {
    debugPrint('Health permission request failed: $e');
    return false;
  }
}

/// Exercise sessions (incl. swimming) from [from] until now. Empty when not available / granted.
Future<List<HealthWorkout>> readWorkouts(DateTime from) async {
  if (!await _prepare()) return const [];
  try {
    final pts = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.WORKOUT],
      startTime: from,
      endTime: DateTime.now(),
    );
    final out = <HealthWorkout>[];
    for (final p in pts) {
      final v = p.value;
      if (v is! WorkoutHealthValue) continue;
      out.add(HealthWorkout(
        type: v.workoutActivityType.name,
        start: p.dateFrom,
        end: p.dateTo,
        kcal: v.totalEnergyBurned?.toDouble(),
        distanceM: v.totalDistance?.toDouble(),
        steps: v.totalSteps,
      ));
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  } catch (e) {
    debugPrint('Health workouts read failed: $e');
    return const [];
  }
}

/// Pulls the last [days] days into the database for the phone owner. Safe to call often: it only
/// opens the permission dialog when [requestIfMissing] is true (a button tap), never on its own.
Future<HealthSyncResult> syncHealth(AppDatabase db, {int days = 14, bool requestIfMissing = false}) async {
  if (!healthSupported) return const HealthSyncResult(message: 'Health Connect is Android only.');
  final person = await readSetting(db, 'device.person');
  if (person != him && person != her) {
    return const HealthSyncResult(message: 'Choose whose phone this is first.');
  }
  if (!await _prepare()) {
    return const HealthSyncResult(message: 'Health Connect is not installed on this phone.');
  }
  try {
    var has = await _health.hasPermissions(_readTypes, permissions: _readWrite) ?? false;
    if (!has && requestIfMissing) has = await _health.requestAuthorization(_readTypes, permissions: _readWrite);
    if (!has) {
      return const HealthSyncResult(available: true, message: 'No Health Connect permission granted.');
    }
    final now = DateTime.now();
    final from = today().subtract(Duration(days: days));
    var weighCount = 0;

    // Weight: latest reading of each day; never overwrite a manual entry.
    final weights = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.WEIGHT],
      startTime: from,
      endTime: now,
    );
    final latest = <DateTime, HealthDataPoint>{};
    for (final p in weights) {
      final d = dateOnly(p.dateFrom);
      final cur = latest[d];
      if (cur == null || p.dateFrom.isAfter(cur.dateFrom)) latest[d] = p;
    }
    for (final e in latest.entries) {
      final v = e.value.value;
      if (v is! NumericHealthValue) continue;
      final kg = v.numericValue.toDouble();
      if (kg < 20 || kg > 400) continue;
      final id = 'wi-$person-${dayKey(e.key)}';
      final existing = await (db.select(db.weighIns)..where((t) => t.id.equals(id))).getSingleOrNull();
      if (existing != null && !existing.deleted && existing.source == 'manual') continue;
      await db.into(db.weighIns).insertOnConflictUpdate(WeighInsCompanion(
            id: Value(id),
            person: Value(person!),
            day: Value(e.key),
            kg: Value(kg),
            waistCm: Value(existing?.waistCm),
            source: const Value('health_connect'),
            deleted: const Value(false),
            updatedAt: Value(DateTime.now()),
          ));
      weighCount++;
    }

    // Steps per day (Health Connect aggregate, de-duplicated across apps).
    var dayCount = 0;
    for (var i = 0; i <= 7; i++) {
      final d = today().subtract(Duration(days: i));
      final end = i == 0 ? now : d.add(const Duration(days: 1));
      final steps = await _health.getTotalStepsInInterval(d, end);
      if (steps > 0) {
        await saveMetric(db, person!, d, steps: steps, source: 'health_connect');
        dayCount++;
      }
    }

    // Sleep sessions, credited to the wake-up day.
    final sleep = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.SLEEP_SESSION],
      startTime: from,
      endTime: now,
    );
    final sleepMin = <DateTime, double>{};
    for (final p in sleep) {
      final v = p.value;
      if (v is! NumericHealthValue) continue;
      final d = dateOnly(p.dateTo);
      sleepMin[d] = (sleepMin[d] ?? 0) + v.numericValue.toDouble();
    }
    for (final e in sleepMin.entries) {
      final h = e.value / 60;
      if (h >= 1 && h <= 16) await saveMetric(db, person!, e.key, sleepHours: double.parse(h.toStringAsFixed(2)), source: 'health_connect');
    }

    // Blood pressure: last reading of the day.
    final bp = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.BLOOD_PRESSURE_SYSTOLIC, HealthDataType.BLOOD_PRESSURE_DIASTOLIC],
      startTime: from,
      endTime: now,
    );
    final sys = <DateTime, HealthDataPoint>{};
    final dia = <DateTime, HealthDataPoint>{};
    for (final p in bp) {
      final target = p.type == HealthDataType.BLOOD_PRESSURE_SYSTOLIC ? sys : dia;
      final d = dateOnly(p.dateFrom);
      final cur = target[d];
      if (cur == null || p.dateFrom.isAfter(cur.dateFrom)) target[d] = p;
    }
    for (final d in sys.keys) {
      final s = sys[d]!.value, di = dia[d]?.value;
      if (s is NumericHealthValue && di is NumericHealthValue) {
        await saveMetric(db, person!, d,
            systolic: s.numericValue.round(), diastolic: di.numericValue.round(), source: 'health_connect');
      }
    }
    return HealthSyncResult(available: true, granted: true, weighIns: weighCount, days: dayCount);
  } catch (e) {
    debugPrint('Health sync failed: $e');
    return HealthSyncResult(available: true, message: 'Sync failed: $e');
  }
}

/// Runs one background sync per app session (never opens a permission dialog).
/// Screens just `ref.watch` it; `ref.invalidate` it after a manual sync.
final healthAutoSyncProvider = FutureProvider<HealthSyncResult>((ref) => syncHealth(ref.read(dbProvider)));
