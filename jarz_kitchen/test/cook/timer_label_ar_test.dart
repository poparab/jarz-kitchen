// R2-U14: a timer name is translated in Arabic (no English "Heat the grill" between Arabic text).
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';

void main() {
  Future<String> label(WidgetTester t, Locale loc, {String? ar, String? textAr}) async {
    late String out;
    await t.pumpWidget(MaterialApp(
      locale: loc,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (c) {
        out = timerLabelText(c, label: 'Heat the grill', labelAr: ar, text: 'Heat the grill to high', textAr: textAr);
        return const SizedBox();
      }),
    ));
    return out;
  }

  testWidgets('English keeps the English label; Arabic uses the Arabic label, else the Arabic step clause', (t) async {
    expect(await label(t, const Locale('en'), ar: 'سخّن الشواية'), 'Heat the grill');
    expect(await label(t, const Locale('ar'), ar: 'سخّن الشواية'), 'سخّن الشواية');
    expect(await label(t, const Locale('ar'), textAr: 'سخّن الشواية على نار عالية، وسيبها 10 دقايق'), 'سخّن الشواية على نار عالية');
    expect(await label(t, const Locale('ar'), ar: 'سخّن الشواية'), isNot(contains('Heat')));
  });
}
