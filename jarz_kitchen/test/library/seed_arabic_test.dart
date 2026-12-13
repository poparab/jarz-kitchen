// Seed Arabic: every timer with an English label has an Arabic label, her-plate notes read as plain Egyptian
// Arabic that does not need her name (the app prefixes "طبق <name>:").
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/models/models.dart';

void main() {
  final dishes = (jsonDecode(File('assets/seed/dishes.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();

  test('every step and fire timer label has an Arabic label, and the models read it', () {
    var n = 0;
    for (final d in dishes) {
      for (final s in (d['steps'] as List).cast<Map<String, dynamic>>()) {
        if ((s['timerLabel'] ?? '') == '') continue;
        n++;
        expect((s['timerLabelAr'] ?? '') as String, isNotEmpty, reason: '${d['id']} step ${s['timerLabel']}');
        expect(CookStep.fromJson(s).timerLabelAr, s['timerLabelAr']);
      }
      final fire = ((d['service'] as Map?)?['fire'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      for (final f in fire) {
        if ((f['timerLabel'] ?? '') == '') continue;
        n++;
        expect((f['timerLabelAr'] ?? '') as String, isNotEmpty, reason: '${d['id']} fire ${f['timerLabel']}');
        expect(FireStep.fromJson(f).timerLabelAr, f['timerLabelAr']);
      }
    }
    expect(n, greaterThan(300));
  });

  test('her-plate notes do not use the machine-made "هي لحد" pattern and every note has Arabic', () {
    var n = 0;
    for (final d in dishes) {
      final sv = d['service'] as Map<String, dynamic>?;
      final en = sv?['herNote'] as String?;
      if ((en ?? '').isEmpty) continue;
      n++;
      final ar = (sv!['herNoteAr'] ?? '') as String;
      expect(ar, isNotEmpty, reason: d['id']);
      expect(ar, isNot(matches(RegExp(r'\sهي\s'))), reason: '${d['id']}: $ar');
      expect(ar, isNot(contains('معتم وتقيل')), reason: '${d['id']}: $ar');
      expect(ar, isNot(contains('نص وني')) , reason: d['id']);
    }
    expect(n, greaterThan(40));
  });
}
