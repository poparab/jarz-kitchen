// Owned by the CORE worker. Stable API for everyone: AppTheme.light(),
// AppTheme.dark(), and the constants in AppColors / AppSpace.
import 'package:flutter/material.dart';

class AppColors {
  static const ember = Color(0xFFB83A1E); // grill ember — primary
  static const charcoal = Color(0xFF23201E);
  static const herb = Color(0xFF2F7A45); // success / keep
  static const saffron = Color(0xFFD69A12); // warning / tweak
  static const chili = Color(0xFFB3261E); // danger / drop
  static const cream = Color(0xFFFAF6F0);
  static const sand = Color(0xFFF1E9DD); // raised cream surface
  // Who-colours used across prep, plan and shop.
  static const him = Color(0xFF2F5D8C);
  static const her = Color(0xFF9C4F8C);

  /// Readable text/icon colour on a custom filled-button background. Use together with
  /// `backgroundColor:` in FilledButton.styleFrom; otherwise the dark-mode onPrimary (dark) stays on a dark fill.
  static Color onColor(Color bg) => ThemeData.estimateBrightnessForColor(bg) == Brightness.dark ? Colors.white : const Color(0xFF1B1B1B);
}

class AppSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
  static const radius = 16.0;
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isLight = b == Brightness.light;
    final base = ColorScheme.fromSeed(seedColor: AppColors.ember, brightness: b);
    final scheme = isLight
        ? base.copyWith(
            primary: AppColors.ember,
            onPrimary: Colors.white,
            secondary: AppColors.herb,
            onSecondary: Colors.white,
            tertiary: AppColors.saffron,
            error: AppColors.chili,
            surface: AppColors.cream,
            onSurface: AppColors.charcoal,
            onSurfaceVariant: const Color(0xFF4F4640),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFFFBF5),
            surfaceContainer: AppColors.sand,
            surfaceContainerHigh: const Color(0xFFECE2D3),
            outline: const Color(0xFF7A6E64),
            outlineVariant: const Color(0xFFD9CDBD),
          )
        : base.copyWith(
            primary: const Color(0xFFFF9378),
            onPrimary: const Color(0xFF4A1000),
            surface: const Color(0xFF1B1816),
            onSurface: const Color(0xFFF3ECE3),
            surfaceContainerLow: const Color(0xFF221E1B),
            surfaceContainer: const Color(0xFF2A2522),
            surfaceContainerHigh: const Color(0xFF332D29),
          );

    final radius = BorderRadius.circular(AppSpace.radius);
    final text = _textTheme(scheme);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        labelStyle: text.labelLarge,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primary.withValues(alpha: isLight ? 0.16 : 0.30),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => text.labelMedium?.copyWith(
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
              color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: 26,
              color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
            )),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outline)),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.error)),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      checkboxTheme: CheckboxThemeData(
        materialTapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.charcoal,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white, fontSize: 16),
        actionTextColor: const Color(0xFFFFB59F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    );
  }

  /// Large, high-contrast hierarchy: body never below 15 sp.
  static TextTheme _textTheme(ColorScheme s) {
    TextStyle t(double size, FontWeight w, {double? h, double? ls}) =>
        TextStyle(fontSize: size, fontWeight: w, height: h, letterSpacing: ls, color: s.onSurface);
    return TextTheme(
      displaySmall: t(34, FontWeight.w800, h: 1.15),
      headlineLarge: t(30, FontWeight.w800, h: 1.2),
      headlineMedium: t(26, FontWeight.w800, h: 1.2),
      headlineSmall: t(22, FontWeight.w800, h: 1.25),
      titleLarge: t(20, FontWeight.w800, h: 1.25),
      titleMedium: t(17, FontWeight.w700, h: 1.3),
      titleSmall: t(15, FontWeight.w700, h: 1.3),
      bodyLarge: t(17, FontWeight.w500, h: 1.4),
      bodyMedium: t(15, FontWeight.w500, h: 1.4),
      bodySmall: t(13, FontWeight.w500, h: 1.35).copyWith(color: s.onSurfaceVariant),
      labelLarge: t(15, FontWeight.w700, h: 1.2),
      labelMedium: t(13, FontWeight.w700, h: 1.2),
      labelSmall: t(12, FontWeight.w700, h: 1.2),
    );
  }
}
