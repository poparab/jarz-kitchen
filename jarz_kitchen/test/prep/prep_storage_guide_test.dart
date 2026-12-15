import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jarz_kitchen/core/l10n/l10n.dart';
import 'package:jarz_kitchen/features/prep/prep_storage_guide_data.dart';
import 'package:jarz_kitchen/features/prep/prep_storage_guide_screen.dart';

void main() {
  final latin = RegExp(r'[A-Za-z]');

  group('Prep & Storage Guide data', () {
    test('all 15 produce items and 5 marinade playbook rules are populated in EN and AR with no cabbage and no Latin in AR', () {
      expect(produceStorageGuide.length, 15);
      expect(marinadePlaybook.length, 5);

      for (final item in produceStorageGuide) {
        expect(item.nameEn, isNotEmpty);
        expect(item.nameAr, isNotEmpty);
        expect(item.shelfDaysTextEn, isNotEmpty);
        expect(item.shelfDaysTextAr, isNotEmpty);
        expect(item.washDryEn, isNotEmpty);
        expect(item.washDryAr, isNotEmpty);
        expect(item.cutRuleEn, isNotEmpty);
        expect(item.cutRuleAr, isNotEmpty);
        expect(item.containerEn, isNotEmpty);
        expect(item.containerAr, isNotEmpty);

        expect(item.nameEn.toLowerCase(), isNot(contains('cabbage')));
        expect(item.nameAr, isNot(contains('كرنب')));
        expect(latin.hasMatch(item.nameAr), isFalse, reason: 'Latin in ${item.id} nameAr');
        expect(latin.hasMatch(item.shelfDaysTextAr), isFalse, reason: 'Latin in ${item.id} shelfAr');
        expect(latin.hasMatch(item.washDryAr), isFalse, reason: 'Latin in ${item.id} washDryAr');
        expect(latin.hasMatch(item.cutRuleAr), isFalse, reason: 'Latin in ${item.id} cutRuleAr');
        expect(latin.hasMatch(item.containerAr), isFalse, reason: 'Latin in ${item.id} containerAr');
      }

      for (final m in marinadePlaybook) {
        expect(m.titleEn, isNotEmpty);
        expect(m.titleAr, isNotEmpty);
        expect(m.shelfEn, isNotEmpty);
        expect(m.shelfAr, isNotEmpty);
        expect(m.summaryEn, isNotEmpty);
        expect(m.summaryAr, isNotEmpty);
        expect(m.examplesEn, isNotEmpty);
        expect(m.examplesAr, isNotEmpty);

        expect(latin.hasMatch(m.titleAr), isFalse, reason: 'Latin in ${m.id} titleAr');
        expect(latin.hasMatch(m.shelfAr), isFalse, reason: 'Latin in ${m.id} shelfAr');
        expect(latin.hasMatch(m.summaryAr), isFalse, reason: 'Latin in ${m.id} summaryAr');
        expect(latin.hasMatch(m.examplesAr), isFalse, reason: 'Latin in ${m.id} examplesAr');
        if (m.warningAr != null) {
          expect(latin.hasMatch(m.warningAr!), isFalse, reason: 'Latin in ${m.id} warningAr');
        }
      }
    });

    test('filterProduceGuide filters by session and EN/AR query', () {
      final tuesday = filterProduceGuide(session: PrepGuideSession.tuesday);
      expect(tuesday.map((e) => e.id), ['zucchini']);

      final arMatch = filterProduceGuide(query: 'جرجير');
      expect(arMatch.map((e) => e.id), ['arugula']);

      final enMatch = filterProduceGuide(query: 'zucchini');
      expect(enMatch.map((e) => e.id), ['zucchini']);
    });
  });

  group('PrepStorageGuideScreen widget', () {
    Widget wrap(bool arabic) => MaterialApp(
          locale: Locale(arabic ? 'ar' : 'en'),
          supportedLocales: supportedAppLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const PrepStorageGuideScreen(),
        );

    testWidgets('English: switches tabs, filters by session chip, and searches', (t) async {
      await t.pumpWidget(wrap(false));
      await t.pumpAndSettle();

      expect(find.text('Romaine lettuce'), findsOneWidget);
      expect(find.text('Zucchini'), findsOneWidget);

      await t.tap(find.widgetWithText(ChoiceChip, 'Tuesday'));
      await t.pumpAndSettle();
      expect(find.text('Zucchini'), findsOneWidget);
      expect(find.text('Romaine lettuce'), findsNothing);

      await t.tap(find.widgetWithText(ChoiceChip, 'All (15)'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'radish');
      await t.pumpAndSettle();
      expect(find.text('Radishes'), findsOneWidget);
      expect(find.text('Romaine lettuce'), findsNothing);

      await t.tap(find.text('Marinades & safety'));
      await t.pumpAndSettle();
      expect(find.text('Dry spice rubs (batch every 60 days)'), findsOneWidget);
      expect(find.text('Make 1-2 days before buying day (fridge batch)'), findsOneWidget);
    });

    testWidgets('Arabic: renders Arabic guide cleanly with no Latin letters', (t) async {
      await t.pumpWidget(wrap(true));
      await t.pumpAndSettle();

      for (final text in t.widgetList<Text>(find.byType(Text))) {
        final s = text.data ?? '';
        expect(latin.hasMatch(s), isFalse, reason: 'Latin leaked in AR Vegetables tab: "$s"');
      }

      await t.tap(find.text('تتبيلات وأمان'));
      await t.pumpAndSettle();

      for (final text in t.widgetList<Text>(find.byType(Text))) {
        final s = text.data ?? '';
        expect(latin.hasMatch(s), isFalse, reason: 'Latin leaked in AR Marinades tab: "$s"');
      }
    });
  });
}
