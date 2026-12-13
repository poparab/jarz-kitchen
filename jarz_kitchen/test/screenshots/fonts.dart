// Real fonts for the walkthrough screenshots, so text is not drawn as boxes. Nothing is downloaded: Roboto and the
// Material icon font come from the Flutter SDK cache, the Arabic font from the machine (Noto Sans Arabic on Linux CI,
// Segoe UI / Tahoma / Arial on Windows).
import 'dart:io';

import 'package:flutter/services.dart';

/// Family name the Arabic font is registered under; used as a font-family fallback for all text.
const arabicFallbackFamily = 'WalkthroughArabic';

class LoadedFonts {
  LoadedFonts({required this.roboto, required this.icons, required this.arabic, required this.notes});
  final bool roboto;
  final bool icons;
  final bool arabic;
  final List<String> notes;
}

/// The Flutter SDK folder holding `bin/cache/artifacts/material_fonts`, found at run time.
Directory? findMaterialFonts() {
  final candidates = <String>[];
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) candidates.add(root);
  // the test runner (flutter_tester / dart) lives in <flutter>/bin/cache/...
  var d = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    candidates.add(d.path);
    if (d.parent.path == d.path) break;
    d = d.parent;
  }
  final path = Platform.environment['PATH'] ?? '';
  for (final p in path.split(Platform.isWindows ? ';' : ':')) {
    if (p.isEmpty) continue;
    final dir = Directory(p);
    if (File('${dir.path}${Platform.pathSeparator}flutter').existsSync() || File('${dir.path}${Platform.pathSeparator}flutter.bat').existsSync()) {
      candidates.add(dir.parent.path);
    }
  }
  for (final c in candidates) {
    for (final rel in ['bin/cache/artifacts/material_fonts', 'cache/artifacts/material_fonts', 'artifacts/material_fonts']) {
      final dir = Directory('$c/$rel');
      if (dir.existsSync() && File('${dir.path}/roboto-regular.ttf').existsSync()) return dir;
    }
  }
  return null;
}

Future<ByteData> _bytes(File f) async {
  final b = await f.readAsBytes();
  return ByteData.sublistView(Uint8List.fromList(b));
}

/// First existing file of [paths].
File? _firstFile(Iterable<String> paths) {
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  return null;
}

/// Looks under [dir] (recursively) for a file whose name equals one of [names] (case-insensitive).
File? _findByName(String dir, List<String> names) {
  final d = Directory(dir);
  if (!d.existsSync()) return null;
  final wanted = names.map((n) => n.toLowerCase()).toList();
  try {
    for (final f in d.listSync(recursive: true, followLinks: false)) {
      if (f is! File) continue;
      final base = f.uri.pathSegments.last.toLowerCase();
      if (wanted.contains(base)) return f;
    }
  } on FileSystemException {
    // unreadable folder: carry on without it
  }
  return null;
}

Future<LoadedFonts> loadWalkthroughFonts() async {
  final notes = <String>[];
  var roboto = false, icons = false, arabic = false;
  final dir = findMaterialFonts();
  if (dir == null && !Platform.isWindows) {
    // no SDK material_fonts: Roboto from the system (Debian package fonts-roboto) still gives real text
    final files = <File>[];
    final sys = Directory('/usr/share/fonts');
    if (sys.existsSync()) {
      try {
        for (final f in sys.listSync(recursive: true, followLinks: false)) {
          if (f is File && RegExp(r'^Roboto-[A-Za-z]+\.ttf$').hasMatch(f.uri.pathSegments.last)) files.add(f);
        }
      } on FileSystemException {
        // unreadable folder
      }
    }
    if (files.isNotEmpty) {
      final r = FontLoader('Roboto');
      for (final f in files) {
        r.addFont(_bytes(f));
      }
      await r.load();
      roboto = true;
      notes.add('Roboto from the system fonts (${files.length} files); the Material icon font still needs the SDK cache');
    }
  }
  // CI: `flutter build bundle` copies the icon font into the app's own assets
  final bundled = File('build/flutter_assets/fonts/MaterialIcons-Regular.otf');
  if (bundled.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(_bytes(bundled));
    await l.load();
    icons = true;
    notes.add('Material icon font from build/flutter_assets');
  }
  if (dir == null) {
    notes.add('Flutter material_fonts folder not found: text will render in the test font (boxes)');
  } else {
    final r = FontLoader('Roboto');
    for (final f in dir.listSync().whereType<File>()) {
      final n = f.uri.pathSegments.last.toLowerCase();
      if (n.startsWith('roboto-') && n.endsWith('.ttf')) r.addFont(_bytes(f));
    }
    await r.load();
    // Text whose style names no family (the app's own button, chip and app-bar styles) is drawn with the test
    // framework's default font, Ahem (solid boxes). In the real app that default is Roboto on Android, so Roboto is
    // registered under that name too.
    final a = FontLoader('Ahem');
    for (final f in dir.listSync().whereType<File>()) {
      final n = f.uri.pathSegments.last.toLowerCase();
      if (n.startsWith('roboto-') && n.endsWith('.ttf')) a.addFont(_bytes(f));
    }
    await a.load();
    roboto = true;
    final ic = File('${dir.path}/materialicons-regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(_bytes(ic));
      await l.load();
      icons = true;
    } else {
      notes.add('materialicons-regular.otf not found: icons will be boxes');
    }
  }

  File? regular, bold;
  if (Platform.isWindows) {
    final win = Platform.environment['WINDIR'] ?? r'C:\Windows';
    regular = _firstFile(['$win\\Fonts\\segoeui.ttf', '$win\\Fonts\\tahoma.ttf', '$win\\Fonts\\arial.ttf']);
    bold = _firstFile(['$win\\Fonts\\segoeuib.ttf', '$win\\Fonts\\tahomabd.ttf', '$win\\Fonts\\arialbd.ttf']);
  } else {
    // Linux (CI installs fonts-noto-core): NotoSansArabic; macOS: Arial Unicode / Geeza Pro as a last resort.
    regular = _findByName('/usr/share/fonts', ['NotoSansArabic-Regular.ttf', 'NotoNaskhArabic-Regular.ttf', 'NotoSansArabicUI-Regular.ttf']) ??
        _firstFile(['/System/Library/Fonts/Supplemental/Arial Unicode.ttf', '/Library/Fonts/Arial Unicode.ttf']);
    bold = _findByName('/usr/share/fonts', ['NotoSansArabic-Bold.ttf', 'NotoNaskhArabic-Bold.ttf', 'NotoSansArabicUI-Bold.ttf']);
  }
  if (regular == null) {
    notes.add('no Arabic-capable font found: Arabic shots are skipped');
  } else {
    final l = FontLoader(arabicFallbackFamily)..addFont(_bytes(regular));
    if (bold != null) l.addFont(_bytes(bold));
    await l.load();
    arabic = true;
    notes.add('Arabic font: ${regular.path}');
  }
  return LoadedFonts(roboto: roboto, icons: icons, arabic: arabic, notes: notes);
}
