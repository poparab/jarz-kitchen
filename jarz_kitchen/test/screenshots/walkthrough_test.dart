// Regenerates every screen of the walkthrough page (walkthrough/v5) as a PNG in build/walkthrough/<stem>.png.
//
//   flutter test --no-pub --tags screenshots test/screenshots
//
// Fake week: Thu 17 Dec 2026 (planning) to Wed 23 Dec, the household seed, ONE database, the real router and screens at
// 390 x 844 logical pixels (device pixel ratio 2). Normal test runs skip it (`--exclude-tags screenshots`).
@Tags(['screenshots'])
@Timeout(Duration(minutes: 40))
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'fonts.dart';
import 'scenes.dart';
import 'walk.dart';

void main() {
  late LoadedFonts fonts;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('ar');
    fonts = await loadWalkthroughFonts();
    for (final n in fonts.notes) {
      stdout.writeln('FONTS: $n');
    }
    // never produce box text: without Roboto and the icon font every screenshot would be useless
    if (!fonts.roboto || !fonts.icons) {
      throw StateError('Roboto / MaterialIcons not found (${fonts.notes.join('; ')}). Run `flutter precache --universal`.');
    }
  });

  testWidgets('walkthrough screenshots', (t) async {
    final clockStart = Stopwatch()..start();
    final walk = Walk(t, fonts);
    await walk.boot(DateTime(2026, 12, 17, 15));
    await runAllScenes(walk);
    walk.writeManifest(clockStart.elapsed);
    final failed = walk.results.where((r) => r.status == 'failed').toList();
    stdout.writeln('WALKTHROUGH: ${walk.results.where((r) => r.status == 'ok').length} shots, ${failed.length} failed, '
        '${walk.results.where((r) => r.status == 'skipped').length} skipped, ${clockStart.elapsed.inSeconds}s');
    await t.pumpWidget(const SizedBox());
    // let snackbar, debounce and reminder timers run out so none is left pending at the end
    await t.pump(const Duration(minutes: 10));
    expect(failed, isEmpty, reason: 'steps that could not be reproduced: ${failed.map((r) => '${r.stem} (${r.note})').join('; ')}');
  });
}
