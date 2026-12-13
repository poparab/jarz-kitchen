// R2-C4 (in stock means enough in stock) and R2-C7 (Arabic digits and unit words on the pull line).
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';

PrepBatch jar({double left = 280}) => PrepBatch(
    id: 'b1', updatedAt: DateTime(2026), deleted: false, componentId: 'c1', name: 'Sauce',
    madeOn: DateTime(2026, 12, 9), useBy: DateTime(2026, 12, 16), qty: 400, qtyLeft: left, unit: 'g', location: 'fridge', status: 'active');

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  Future<({String text, bool missing})?> line(WidgetTester t, Locale loc, PrepBatch b, {double? needQty}) async {
    ({String text, bool missing})? out;
    await t.pumpWidget(MaterialApp(
      locale: loc,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (c) {
        out = pullStockLine(c, const PullItem(componentId: 'c1', text: 'Sauce'), b, needQty: needQty);
        return const SizedBox();
      }),
    ));
    return out;
  }

  testWidgets('enough left: plain line; too little left: red "only N left, need M"', (t) async {
    final ok = await line(t, const Locale('en'), jar(), needQty: 200);
    expect(ok!.missing, isFalse);
    expect(ok.text, contains('280 g left'));
    final low = await line(t, const Locale('en'), jar(left: 3), needQty: 200);
    expect(low!.missing, isTrue);
    expect(low.text, contains('only 3 g left, need 200 g'));
  });

  testWidgets('Arabic: Latin digits and an Arabic unit word, no English g', (t) async {
    final r = await line(t, const Locale('ar'), jar());
    expect(RegExp('[٠-٩]').hasMatch(r!.text), isFalse, reason: r.text);
    expect(r.text.contains(RegExp(r'\d\s*g\b')), isFalse, reason: r.text);
    expect(r.text, contains('280'));
  });
}
