// The walkthrough driver: ONE in-memory database and ONE running app (real router, real screens) at phone size
// (390 x 844 logical, device pixel ratio 2). A scene changes the data through the repositories, moves the fake clock
// forward, and the driver captures the screen with a RepaintBoundary into build/walkthrough/<stem>.png.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/clock.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/l10n/l10n.dart';
import 'package:jarz_kitchen/core/l10n/person_names.dart';
import 'package:jarz_kitchen/core/providers.dart';
import 'package:jarz_kitchen/core/router.dart';
import 'package:jarz_kitchen/core/theme/app_theme.dart';
import 'package:jarz_kitchen/core/widgets/snack_on_navigation.dart';
import 'package:jarz_kitchen/features/planner/rules/auto_plan.dart' show planClock;
import 'package:go_router/go_router.dart';

import '../scenarios/harness.dart';
import '../w3/w3_helpers.dart';
import 'fonts.dart';

const phoneLogical = Size(390, 844);
const phoneDpr = 2.0;

class StepResult {
  StepResult(this.stem, this.status, [this.note = '']);
  final String stem;
  final String status; // ok | failed | skipped
  final String note;
  Map<String, String> toJson() => {'stem': stem, 'status': status, 'note': note};
}

class Walk {
  Walk(this.t, this.fonts);
  final WidgetTester t;
  final LoadedFonts fonts;
  final World w = World();
  late FakeClock clock;
  late ProviderContainer container;
  final key = GlobalKey();
  final results = <StepResult>[];
  final outDir = Directory('build/walkthrough');

  AppDatabase get db => w.db;
  GoRouter get router => appRouter;

  /// Boots the app on the real seed with the fake clock at [start].
  Future<void> boot(DateTime start) async {
    outDir.createSync(recursive: true);
    for (final f in outDir.listSync().whereType<File>()) {
      if (f.path.endsWith('.png') || f.path.endsWith('texts.txt')) f.deleteSync();
    }
    quietDrift();
    stdout.writeln('boot: seeding');
    await t.runAsync(() => w.init(clock: start));
    stdout.writeln('boot: seeded');
    clock = FakeClock(start);
    t.view.physicalSize = Size(phoneLogical.width * phoneDpr, phoneLogical.height * phoneDpr);
    t.view.devicePixelRatio = phoneDpr;
    t.view.padding = const FakeViewPadding(top: 48); // a status bar's worth of space at the top
    t.view.viewPadding = const FakeViewPadding(top: 48);
    addTearDown(() {
      t.view.reset();
      t.view.resetPadding();
      t.view.resetViewPadding();
    });
    const fallback = [arabicFallbackFamily];
    // The app's own component styles name no font family; in the real app Android supplies Roboto, in a test the
    // default would be the Ahem box font. Name Roboto (and the Arabic fallback) on every style the theme hands out.
    TextStyle? ts(TextStyle? s) => s?.copyWith(fontFamily: 'Roboto', fontFamilyFallback: fallback);
    WidgetStateProperty<TextStyle?>? wsp(WidgetStateProperty<TextStyle?>? p) => p == null ? null : WidgetStateProperty.resolveWith((st) => ts(p.resolve(st)));
    ButtonStyle? bs(ButtonStyle? b) => b?.copyWith(textStyle: wsp(b.textStyle));
    ThemeData withFallback(ThemeData d) {
      final seg = d.segmentedButtonTheme;
      return d.copyWith(
        textTheme: d.textTheme.apply(fontFamily: 'Roboto', fontFamilyFallback: fallback),
        primaryTextTheme: d.primaryTextTheme.apply(fontFamily: 'Roboto', fontFamilyFallback: fallback),
        appBarTheme: d.appBarTheme.copyWith(titleTextStyle: ts(d.appBarTheme.titleTextStyle)),
        chipTheme: d.chipTheme.copyWith(labelStyle: ts(d.chipTheme.labelStyle), secondaryLabelStyle: ts(d.chipTheme.secondaryLabelStyle)),
        filledButtonTheme: FilledButtonThemeData(style: bs(d.filledButtonTheme.style)),
        elevatedButtonTheme: ElevatedButtonThemeData(style: bs(d.elevatedButtonTheme.style)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: bs(d.outlinedButtonTheme.style)),
        textButtonTheme: TextButtonThemeData(style: bs(d.textButtonTheme.style)),
        segmentedButtonTheme: SegmentedButtonThemeData(style: bs(seg.style), selectedIcon: seg.selectedIcon),
        navigationBarTheme: d.navigationBarTheme.copyWith(labelTextStyle: wsp(d.navigationBarTheme.labelTextStyle)),
        listTileTheme: d.listTileTheme.copyWith(titleTextStyle: ts(d.listTileTheme.titleTextStyle), subtitleTextStyle: ts(d.listTileTheme.subtitleTextStyle), leadingAndTrailingTextStyle: ts(d.listTileTheme.leadingAndTrailingTextStyle)),
        snackBarTheme: d.snackBarTheme.copyWith(contentTextStyle: ts(d.snackBarTheme.contentTextStyle), actionTextColor: d.snackBarTheme.actionTextColor),
        dialogTheme: d.dialogTheme.copyWith(titleTextStyle: ts(d.dialogTheme.titleTextStyle), contentTextStyle: ts(d.dialogTheme.contentTextStyle)),
        inputDecorationTheme: d.inputDecorationTheme.copyWith(labelStyle: ts(d.inputDecorationTheme.labelStyle), hintStyle: ts(d.inputDecorationTheme.hintStyle), helperStyle: ts(d.inputDecorationTheme.helperStyle)),
      );
    }
    reflectPushedRoutesInUrl();
    clearSnackbarsOnNavigation(appRouter, appMessengerKey);
    await t.pumpWidget(ProviderScope(
      overrides: [dbProvider.overrideWithValue(db), clockProvider.overrideWith(() => clock)],
      child: RepaintBoundary(
        key: key,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: withFallback(AppTheme.light()),
            routerConfig: appRouter,
            scaffoldMessengerKey: appMessengerKey,
            locale: ref.watch(appLocaleProvider),
            supportedLocales: supportedAppLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (c, child) => PersonNamesScope(child: child!),
          ),
        ),
      ),
    ));
    stdout.writeln('boot: pumped');
    container = ProviderScope.containerOf(t.element(find.byType(MaterialApp)));
    await settle();
    stdout.writeln('boot: settled');
  }

  /// Lets queued database streams and animations finish.
  Future<void> settle({int n = 6}) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// Moves the app clock (both the provider the screens watch and the engines' planClock).
  Future<void> setNow(DateTime at) async {
    clock.t = at;
    planClock = () => at;
    container.read(clockProvider.notifier).refresh();
    await settle(n: 2);
  }

  /// Runs data work (repositories) while the screen keeps pumping: the database streams the widgets listen to live in
  /// the test's fake-async zone, so the work must not be awaited in real time alone (that deadlocks on the db lock).
  Future<T> act<T>(Future<T> Function() f) async {
    var done = false;
    T? result;
    Object? error;
    StackTrace? errorTrace;
    f().then((v) {
      result = v;
      done = true;
    }, onError: (Object e, StackTrace st) {
      error = e;
      errorTrace = st;
      done = true;
    });
    for (var i = 0; i < 4000 && !done; i++) {
      await t.pump(const Duration(milliseconds: 20));
      if (!done && i % 5 == 4) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    }
    if (!done) throw StateError('data work did not finish');
    if (error != null) Error.throwWithStackTrace(error!, errorTrace!);
    await settle();
    return result as T;
  }

  Future<void> go(String path, {bool keepSnack = false}) async {
    if (!keepSnack) appMessengerKey.currentState?.clearSnackBars();
    router.go(path);
    await settle();
  }

  Future<void> push(String path) async {
    router.push(path);
    await settle();
  }

  Future<void> back() async {
    if (router.canPop()) router.pop();
    await settle();
  }

  // ------------------------------------------------------------------ taps

  Finder _text(String s) => find.text(s, skipOffstage: true);

  /// Taps the [index]-th widget showing exactly [text]. Throws when it is not on screen.
  Future<void> tapText(String text, {int index = 0, bool scroll = true}) async {
    final f = _text(text);
    if (f.evaluate().isEmpty) throw StateError('no "$text" on screen');
    final target = f.at(index);
    if (scroll) await t.ensureVisible(target);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(target, warnIfMissed: false);
    await settle();
  }

  Future<void> tapContaining(String text, {int index = 0}) async {
    final f = find.textContaining(text, findRichText: true);
    if (f.evaluate().isEmpty) throw StateError('no text containing "$text" on screen');
    final target = f.at(index);
    await t.ensureVisible(target);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(target, warnIfMissed: false);
    await settle();
  }

  Future<void> tapTooltip(String tip, {int index = 0}) async {
    final f = find.byTooltip(tip);
    if (f.evaluate().isEmpty) throw StateError('no tooltip "$tip" on screen');
    await t.ensureVisible(f.at(index));
    await t.tap(f.at(index), warnIfMissed: false);
    await settle();
  }

  /// Taps the control with tooltip [tip] that sits closest (vertically) to the text containing [near].
  Future<void> tapTooltipNear(String near, String tip) async {
    await scrollUntilVisible(near);
    final label = find.textContaining(near, findRichText: true);
    if (label.evaluate().isEmpty) throw StateError('no text containing "$near" on screen');
    await t.ensureVisible(label.first);
    await settle(n: 2);
    final y = t.getCenter(label.first).dy;
    final tips = find.byTooltip(tip);
    Finder? best;
    var bestD = double.infinity;
    for (var i = 0; i < tips.evaluate().length; i++) {
      final dy = t.getCenter(tips.at(i)).dy - y;
      final d = dy < -4 ? double.infinity : dy; // the control belongs to the row BELOW its date heading
      if (d < bestD) {
        bestD = d;
        best = tips.at(i);
      }
    }
    if (best == null) throw StateError('no tooltip "$tip" near "$near"');
    await t.tap(best, warnIfMissed: false);
    await settle();
  }

  /// Taps the text [text] that sits closest (vertically) to the text containing [near].
  Future<void> tapTextNear(String near, String text) async {
    await scrollUntilVisible(near);
    final label = find.textContaining(near, findRichText: true);
    final y = t.getCenter(label.first).dy;
    final f = find.text(text);
    Finder? best;
    var bestD = double.infinity;
    for (var i = 0; i < f.evaluate().length; i++) {
      final d = (t.getCenter(f.at(i)).dy - y).abs();
      if (d < bestD) {
        bestD = d;
        best = f.at(i);
      }
    }
    if (best == null) throw StateError('no "$text" near "$near"');
    await t.ensureVisible(best);
    await t.tap(best, warnIfMissed: false);
    await settle();
  }

  /// Taps [text] inside the open bottom sheet or dialog (not the screen behind it).
  Future<void> tapInSheet(String text, {int index = 0}) async {
    var f = find.descendant(of: find.byType(BottomSheet), matching: find.text(text));
    if (f.evaluate().isEmpty) f = find.descendant(of: find.byType(Dialog), matching: find.text(text));
    if (f.evaluate().isEmpty) throw StateError('no "$text" in a sheet or dialog');
    await t.tap(f.at(index), warnIfMissed: false);
    await settle();
  }

  Future<void> tapInSheetContaining(String text) async {
    var f = find.descendant(of: find.byType(BottomSheet), matching: find.textContaining(text));
    if (f.evaluate().isEmpty) f = find.descendant(of: find.byType(Dialog), matching: find.textContaining(text));
    if (f.evaluate().isEmpty) throw StateError('no text containing "$text" in a sheet or dialog');
    await t.ensureVisible(f.first);
    await t.tap(f.first, warnIfMissed: false);
    await settle();
  }

  /// Types [q] into the search field of the open sheet.
  Future<void> typeInSheet(String q) async {
    final f = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    if (f.evaluate().isEmpty) throw StateError('no search field in a sheet');
    await t.enterText(f.first, q);
    await settle(n: 3);
  }

  /// Taps the list row of the open sheet whose title contains [text] (not the search box that holds the same words).
  Future<void> tapRowInSheet(String text) async {
    final rows = find.descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile));
    final f = find.descendant(of: rows, matching: find.textContaining(text));
    if (f.evaluate().isEmpty) throw StateError('no row containing "$text" in the sheet');
    await t.tap(f.first, warnIfMissed: false);
    await settle();
  }

  Future<void> tapKindFirst<T extends Widget>() async {
    final f = find.byType(T);
    if (f.evaluate().isEmpty) throw StateError('no $T on screen');
    await t.tap(f.first, warnIfMissed: false);
    await settle();
  }

  Future<void> tapKey(String k) async {
    final f = find.byKey(Key(k));
    if (f.evaluate().isEmpty) throw StateError('no key "$k" on screen');
    await t.ensureVisible(f.first);
    await t.tap(f.first, warnIfMissed: false);
    await settle();
  }

  Future<void> tapIcon(IconData icon, {int index = 0}) async {
    final f = find.byIcon(icon);
    if (f.evaluate().isEmpty) throw StateError('no icon $icon on screen');
    await t.ensureVisible(f.at(index));
    await t.tap(f.at(index), warnIfMissed: false);
    await settle();
  }

  /// The visible text of the screen (first [max] strings), for the log when a step cannot find what it needs.
  String dumpTexts({int max = 70}) {
    final out = <String>[];
    for (final e in find.byType(Text).evaluate()) {
      final w = e.widget as Text;
      final d = w.data ?? w.textSpan?.toPlainText();
      if (d != null && d.trim().isNotEmpty) out.add(d.replaceAll('\n', ' '));
      if (out.length >= max) break;
    }
    return out.join(' | ');
  }

  bool has(String text) => find.textContaining(text, findRichText: true).evaluate().isNotEmpty;
  int countOf(String text) => find.text(text).evaluate().length;
  bool hasExact(String text) => find.text(text).evaluate().isNotEmpty;

  /// Scrolls the main scrollable so that [text] is in view.
  Future<void> reveal(String text) => scrollUntilVisible(text);

  /// Scrolls the screen down in steps until text containing [text] has been built (lazy lists), then brings it into view.
  Future<void> scrollUntilVisible(String text, {double step = 260, int max = 40}) async {
    final f = find.textContaining(text, findRichText: true);
    final s = find.byType(Scrollable);
    for (var i = 0; i < max && f.evaluate().isEmpty && s.evaluate().isNotEmpty; i++) {
      await t.drag(s.first, Offset(0, -step), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
    if (f.evaluate().isEmpty) throw StateError('no text containing "$text" found by scrolling');
    await t.ensureVisible(f.first);
    await settle(n: 2);
  }

  Future<void> scrollTop() async {
    final s = find.byType(Scrollable);
    if (s.evaluate().isEmpty) return;
    for (var i = 0; i < 12; i++) {
      await t.drag(s.first, const Offset(0, 900), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 60));
    }
    await settle(n: 2);
  }

  Future<void> scrollBy(double dy) async {
    final s = find.byType(Scrollable);
    if (s.evaluate().isEmpty) return;
    await t.drag(s.first, Offset(0, -dy), warnIfMissed: false);
    await settle(n: 2);
  }

  // ------------------------------------------------------------------ capture

  Future<void> shot(String stem) async {
    await settle(n: 3);
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await t.runAsync(() async {
      final img = await boundary.toImage(pixelRatio: phoneDpr);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      return d!.buffer.asUint8List();
    });
    File('${outDir.path}/$stem.png').writeAsBytesSync(bytes!);
    File('${outDir.path}/texts.txt').writeAsStringSync('== $stem\n${dumpTexts(max: 120)}\n', mode: FileMode.append);
  }

  /// One walkthrough step: [body] sets the screen up, then the screen is captured as [stem]. A failure is recorded
  /// (with the reason) and the walk goes on, so one drifted screen never costs the other 70.
  Future<void> step(String stem, Future<void> Function() body, {bool needsArabic = false, bool capture = true, List<String> expect = const [], List<String> expectNot = const []}) async {
    if (needsArabic && !fonts.arabic) {
      stdout.writeln('STEP SKIPPED $stem: no Arabic-capable font on this machine');
      results.add(StepResult(stem, 'skipped', 'no Arabic font'));
      return;
    }
    final sw = Stopwatch()..start();
    var layoutNotes = 0;
    try {
      await body();
      await settle(n: 2);
      for (final e in expect) {
        if (!has(e)) throw StateError('expected "$e" on the screen');
      }
      for (final e in expectNot) {
        if (has(e)) throw StateError('did not expect "$e" on the screen');
      }
      if (capture) await shot(stem);
      while (t.takeException() != null) {
        layoutNotes++;
      }
      results.add(StepResult(stem, capture ? 'ok' : 'setup', layoutNotes == 0 ? '' : '$layoutNotes layout warning(s)'));
      stdout.writeln('STEP ok $stem (${sw.elapsedMilliseconds} ms)${layoutNotes == 0 ? '' : ' [$layoutNotes layout warnings]'}');
    } catch (e, st) {
      final first = st.toString().split('\n').take(4).join(' | ');
      stdout.writeln('STEP FAILED $stem: $e   [$first]');
      stdout.writeln('   SCREEN: ${dumpTexts()}');
      while (t.takeException() != null) {}
      results.add(StepResult(stem, 'failed', '$e'));
      // leave any sheet or dialog open by the failed step
      try {
        for (var i = 0; i < 3 && find.byType(ModalBarrier).evaluate().length > 1; i++) {
          await t.tapAt(const Offset(5, 60));
          await settle(n: 2);
        }
      } catch (_) {}
    }
  }

  void writeManifest(Duration took) {
    File('${outDir.path}/manifest.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'seconds': took.inSeconds,
      'fonts': fonts.notes,
      'steps': [for (final r in results) r.toJson()],
    }));
  }
}
