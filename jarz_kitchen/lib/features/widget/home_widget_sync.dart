import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/db/database.dart';
import '../../core/providers.dart';

/// Android provider class name (package com.jarz.jarz_kitchen).
const _qualifiedProvider = 'com.jarz.jarz_kitchen.TodayWidgetProvider';

/// Text lines shown by the native "Today" widget.
class WidgetContent {
  const WidgetContent({
    required this.dinner,
    required this.bag,
    required this.training,
    required this.weighIn,
    this.dishId,
  });

  final String dinner;
  final String bag;
  final String training;
  final String weighIn;
  final String? dishId;

  @override
  bool operator ==(Object other) =>
      other is WidgetContent &&
      other.dinner == dinner &&
      other.bag == bag &&
      other.training == training &&
      other.weighIn == weighIn &&
      other.dishId == dishId;

  @override
  int get hashCode => Object.hash(dinner, bag, training, weighIn, dishId);
}

/// Parses `train.schedule` and returns Swim / Gym / Home workout / Rest.
String trainingLabel(String? scheduleJson, int weekday) {
  if (scheduleJson == null || scheduleJson.isEmpty) return 'Rest';
  try {
    final m = jsonDecode(scheduleJson);
    if (m is! Map) return 'Rest';
    bool has(String k) =>
        (m[k] is List) && (m[k] as List).any((e) => e == weekday);
    if (has('swimDays')) return 'Swim';
    if (has('gymDays')) return 'Gym';
    if (has('homeDays')) return 'Home workout';
  } catch (_) {}
  return 'Rest';
}

/// Pure "what to show" logic.
WidgetContent buildWidgetContent({
  required DateTime now,
  String? dinnerName,
  int? dinnerActiveMin,
  String? dinnerDishId,
  String? bagLabel,
  String? scheduleJson,
  bool weighedInToday = false,
}) {
  final dinner = dinnerName == null
      ? 'Dinner: not planned'
      : 'Dinner: $dinnerName${dinnerActiveMin != null ? ' · $dinnerActiveMin min' : ''}';
  final bag = bagLabel == null ? 'Bag to move: none' : 'Move tonight: $bagLabel';
  final training = 'Training: ${trainingLabel(scheduleJson, now.weekday)}';
  final due = now.weekday == DateTime.friday && !weighedInToday;
  return WidgetContent(
    dinner: dinner,
    bag: bag,
    training: training,
    weighIn: due ? 'Weigh-in due today' : 'Weigh-in: not due',
    dishId: dinnerName == null ? null : dinnerDishId,
  );
}

Future<WidgetContent> computeWidgetContent(AppDatabase db, {DateTime? now}) async {
  final n = now ?? DateTime.now();
  final day = dateOnly(n);
  final tomorrow = day.add(const Duration(days: 1));

  Future<String?> setting(String k) async => (await (db.select(db.settings)
            ..where((s) => s.key.equals(k)))
          .getSingleOrNull())
      ?.value;

  final entry = await (db.select(db.planEntries)
        ..where((p) =>
            p.deleted.equals(false) &
            p.slot.equals('dinner') &
            p.day.equals(day))
        ..limit(1))
      .getSingleOrNull();
  String? name;
  int? mins;
  String? dishId;
  if (entry != null) {
    dishId = entry.dishId;
    if (dishId != null) {
      final dish = await (db.select(db.dishes)
            ..where((d) => d.id.equals(dishId!)))
          .getSingleOrNull();
      name = dish?.name;
      mins = dish?.activeMin;
    }
    name ??= (entry.freeText?.trim().isNotEmpty ?? false) ? entry.freeText!.trim() : null;
  }

  final bags = await (db.select(db.freezerBags)
        ..where((b) =>
            b.deleted.equals(false) &
            b.status.equals('frozen') &
            b.cookDay.equals(tomorrow))
        ..limit(1))
      .get();

  final person = (await setting('device.person')) ?? 'him';
  final w = await (db.select(db.weighIns)
        ..where((x) =>
            x.deleted.equals(false) & x.person.equals(person) & x.day.equals(day))
        ..limit(1))
      .get();

  return buildWidgetContent(
    now: n,
    dinnerName: name,
    dinnerActiveMin: mins,
    dinnerDishId: dishId,
    bagLabel: bags.isEmpty ? null : bags.first.label,
    scheduleJson: await setting('train.schedule'),
    weighedInToday: w.isNotEmpty,
  );
}

bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Recompute and push the Today widget. Safe on web / non-Android (no-op).
Future<void> updateHomeWidget(AppDatabase db) async {
  if (!_supported) return;
  try {
    final c = await computeWidgetContent(db);
    await HomeWidget.saveWidgetData<String>('dinner', c.dinner);
    await HomeWidget.saveWidgetData<String>('bag', c.bag);
    await HomeWidget.saveWidgetData<String>('training', c.training);
    await HomeWidget.saveWidgetData<String>('weighin', c.weighIn);
    await HomeWidget.saveWidgetData<String>('dinner_route', routeForDish(c.dishId) ?? '');
    await HomeWidget.updateWidget(qualifiedAndroidName: _qualifiedProvider);
  } catch (e) {
    debugPrint('updateHomeWidget failed: $e');
  }
}

/// App route for a dish, or null.
String? routeForDish(String? dishId) =>
    dishId == null || dishId.isEmpty ? null : '/cook/$dishId';

/// Turns a widget launch URI (`jarzkitchen://widget/cook/<id>`) into an app route.
String? routeFromWidgetUri(Uri? uri) {
  if (uri == null) return null;
  final segs = uri.pathSegments;
  if (segs.length == 2 && segs[0] == 'cook' && segs[1].isNotEmpty) {
    return '/cook/${segs[1]}';
  }
  return null;
}

/// Route the app was cold-started with from the widget (null if none).
Future<String?> widgetLaunchRoute() async {
  if (!_supported) return null;
  try {
    return routeFromWidgetUri(await HomeWidget.initiallyLaunchedFromHomeWidget());
  } catch (_) {
    return null;
  }
}

/// Routes from widget taps while the app is running.
Stream<String> widgetClicks() {
  if (!_supported) return const Stream<String>.empty();
  return HomeWidget.widgetClicked
      .map(routeFromWidgetUri)
      .where((r) => r != null)
      .cast<String>();
}
