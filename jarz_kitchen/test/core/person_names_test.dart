// W3-30: person names come from the people data, so a rename in Settings carries through.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/l10n/person_names.dart';

void main() {
  Future<String> label(WidgetTester t, Map<String, String> names, String id, {bool arabic = false}) async {
    late String out;
    await t.pumpWidget(MaterialApp(
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: PersonNames(
        names: names,
        child: Builder(builder: (c) {
          out = personLabelById(c, id);
          return const SizedBox();
        }),
      ),
    ));
    return out;
  }

  testWidgets('seed placeholders show the household names in the app language', (t) async {
    expect(await label(t, {'him': 'Him', 'her': 'Her'}, 'her'), 'Reem');
    expect(await label(t, {'him': 'Him', 'her': 'Her'}, 'him', arabic: true), 'عبد الرحمن');
    expect(await label(t, const {}, 'him'), 'Abdelrahman');
  });

  testWidgets('a renamed person shows the new name everywhere', (t) async {
    expect(await label(t, {'him': 'Him', 'her': 'Mariam'}, 'her'), 'Mariam');
    expect(await label(t, {'him': 'Him', 'her': 'Mariam'}, 'her', arabic: true), 'Mariam');
    expect(await label(t, {'him': 'Him', 'her': 'Mariam'}, 'him'), 'Abdelrahman');
  });
}
