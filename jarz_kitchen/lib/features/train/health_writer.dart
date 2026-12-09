// Writes finished sessions to Health Connect (Android). Reading is done by the TRACK worker.
// Never throws: web and devices without Health Connect simply return false.
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// Health Connect workout type for a session mode.
HealthWorkoutActivityType healthActivityFor(String mode) => switch (mode) {
      'swim' => HealthWorkoutActivityType.SWIMMING_POOL,
      'gym' => HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING,
      'walk' => HealthWorkoutActivityType.WALKING,
      _ => HealthWorkoutActivityType.FUNCTIONAL_STRENGTH_TRAINING,
    };

Future<bool> writeSessionToHealth({
  required String mode,
  required DateTime start,
  required DateTime end,
  double? meters,
  String? title,
}) async {
  if (kIsWeb) return false;
  try {
    final health = Health();
    await health.configure();
    final ok = await health.requestAuthorization([HealthDataType.WORKOUT], permissions: [HealthDataAccess.READ_WRITE]);
    if (!ok) return false;
    final dist = (meters != null && meters > 0) ? meters.round() : null;
    return await health.writeWorkoutData(
      activityType: healthActivityFor(mode),
      start: start,
      end: end.isAfter(start) ? end : start.add(const Duration(minutes: 1)),
      totalDistance: dist,
      title: title,
    );
  } catch (e) {
    debugPrint('Health Connect write skipped: $e');
    return false;
  }
}
