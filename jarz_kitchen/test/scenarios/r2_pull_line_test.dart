// R2-C4 / R2-C7: the "from the fridge" line says how much is left against what the dinner needs, with
// Latin digits and Arabic unit words in Arabic.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/models/models.dart';
import 'package:jarz_kitchen/features/cook/service_widgets.dart';
import 'package:jarz_kitchen/features/prep/prep_stock.dart';

Widget _app(Locale l, Widget child) => MaterialApp(
      locale: l,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    );

PrepBatch jar(double left, {double qty = 300}) => PrepBatch(
    id: 'b1',
    updatedAt: DateTime(2026, 12, 10),
    deleted: false,
    componentId: 'cmp-toum',
    name: 'Toum',
    madeOn: DateTime(2026, 12, 9),
    useBy: DateTime(2026, 12, 23),
    qty: qty,
    qtyLeft: left,
    unit: 'g',
    location: 'fridge',
    status: 'active');

const item = PullItem(text: 'Toum', componentId: 'cmp-toum');

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  test('stockForPull with the amount: the first jar that holds it, else the biggest', () {
    final big = jar(280);
    final small = PrepBatch(
        id: 'b0', updatedAt: DateTime(2026), deleted: false, componentId: 'cmp-toum', name: 'Toum', madeOn: DateTime(2026, 12, 1), useBy: DateTime(2026, 12, 20), qty: 100, qtyLeft: 3, unit: 'g', location: 'fridge', status: 'active');
    expect(stockForPull([small, big], 'cmp-toum', DateTime(2026, 12, 18))!.id, 'b0');
    expect(stockForPull([small, big], 'cmp-toum', DateTime(2026, 12, 18), needQty: 40)!.id, 'b1');
    expect(stockForPull([small], 'cmp-toum', DateTime(2026, 12, 18), needQty: 40)!.id, 'b0');
  });

  testWidgets('English: only 3 g left, need 40 g (red)', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(_app(const Locale('en'), Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    final low = pullStockLine(ctx, item, jar(3), needQty: 40)!;
    expect(low.missing, isTrue);
    expect(low.text, contains('only 3 g left, need 40 g'));
    final ok = pullStockLine(ctx, item, jar(280), needQty: 40)!;
    expect(ok.missing, isFalse);
    expect(ok.text, contains('(280 g left)'));
    expect(pullStockLine(ctx, item, jar(3))!.missing, isFalse, reason: 'no amount known: as before');
  });

  testWidgets('Arabic: Latin digits and the Arabic unit word, no English g', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(_app(const Locale('ar'), Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    for (final line in [pullStockLine(ctx, item, jar(280), needQty: 40)!, pullStockLine(ctx, item, jar(3), needQty: 40)!]) {
      expect(line.text, matches(RegExp(r'^[^٠-٩]*$')), reason: 'Latin digits only: ${line.text}');
      expect(line.text, isNot(matches(RegExp(r'\d\s*g\b'))), reason: line.text);
      expect(line.text, contains('ج'));
    }
  });
}
