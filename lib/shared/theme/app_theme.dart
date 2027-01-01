import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// App-wide Material 3 theme built around the Stitch Breeze (Dark Mode) design
/// system (`#101112` bg, `#1C1D1E` surface, `#252628` surface-2, `#313336`
/// hairlines, `#03A751` emerald primary, `#A3A0F4` lavender secondary, and
/// `#E7A85B` amber tertiary), with a cohesive Breeze light-mode counterpart.
class AppTheme {
  static const _seedColor = Color(0xFF03A751); // Breeze emerald primary
  static const _fontFamily = 'Poppins';

  // Canonical Breeze (Dark Mode) tokens
  static const breezeBgDark = Color(0xFF101112);
  static const breezeSurfaceDark = Color(0xFF1C1D1E);
  static const breezeSurface2Dark = Color(0xFF252628);
  static const breezeLineDark = Color(0xFF313336);
  static const breezeInkDark = Color(0xFFF5F6F8);
  static const breezeInk2Dark = Color(0xFFA9ABAF);
  static const breezePrimary = Color(0xFF03A751);
  static const breezePrimarySoftDark = Color(0xFF163920);
  static const breezeSecondary = Color(0xFFA3A0F4);
  static const breezeTertiary = Color(0xFFE7A85B);
  static const breezeSuccess = Color(0xFF60CB7C);
  static const breezeWarning = Color(0xFFF5B34C);
  static const breezeDanger = Color(0xFFF86F69);

  static ThemeData? _cachedDefaultLight;
  static ThemeData? _cachedDefaultDark;
  static ThemeData? _cachedDefaultOledDark;

  static ColorScheme? _lastDynamicLightScheme;
  static ThemeData? _lastDynamicLightTheme;

  static ColorScheme? _lastDynamicDarkScheme;
  static bool? _lastDynamicDarkOled;
  static ThemeData? _lastDynamicDarkTheme;

  static ColorScheme _lightBase([ColorScheme? dynamic]) {
    if (dynamic != null) return dynamic;
    return ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    ).copyWith(
      primary: breezePrimary,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFDDF5E6),
      onPrimaryContainer: const Color(0xFF0B2F1B),
      secondary: const Color(0xFF6A66D6),
      tertiary: const Color(0xFFD99138),
      surface: const Color(0xFFF7F8F9),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFF0F2F4),
      surfaceContainerHigh: const Color(0xFFE9ECEF),
      surfaceContainerHighest: const Color(0xFFE2E6EA),
      onSurface: const Color(0xFF141618),
      onSurfaceVariant: const Color(0xFF5A6068),
      outlineVariant: const Color(0xFFDCE0E5),
    );
  }

  static ColorScheme _darkBase([ColorScheme? dynamic]) {
    if (dynamic != null) return dynamic;
    return const ColorScheme.dark(
      primary: breezePrimary,
      onPrimary: breezeBgDark,
      primaryContainer: breezePrimarySoftDark,
      onPrimaryContainer: breezeInkDark,
      secondary: breezeSecondary,
      onSecondary: breezeBgDark,
      secondaryContainer: Color(0xFF282740),
      onSecondaryContainer: breezeInkDark,
      tertiary: breezeTertiary,
      onTertiary: breezeBgDark,
      tertiaryContainer: Color(0xFF3A2D1D),
      onTertiaryContainer: breezeInkDark,
      error: breezeDanger,
      onError: breezeBgDark,
      errorContainer: Color(0xFF3C1E1E),
      onErrorContainer: breezeDanger,
      surface: breezeBgDark,
      onSurface: breezeInkDark,
      onSurfaceVariant: breezeInk2Dark,
      surfaceContainerLowest: Color(0xFF0B0C0D),
      surfaceContainerLow: breezeSurfaceDark,
      surfaceContainer: breezeSurfaceDark,
      surfaceContainerHigh: breezeSurface2Dark,
      surfaceContainerHighest: breezeSurface2Dark,
      outline: breezeLineDark,
      outlineVariant: breezeLineDark,
      inverseSurface: Color(0xFFE7E8EB),
      onInverseSurface: breezeBgDark,
      inversePrimary: Color(0xFF028440),
    );
  }

  static ThemeData light([ColorScheme? dynamicScheme]) {
    if (dynamicScheme == null) {
      return _cachedDefaultLight ??= _build(_lightBase(null));
    }
    if (identical(dynamicScheme, _lastDynamicLightScheme) ||
        dynamicScheme == _lastDynamicLightScheme) {
      return _lastDynamicLightTheme!;
    }
    final built = _build(dynamicScheme);
    _lastDynamicLightScheme = dynamicScheme;
    _lastDynamicLightTheme = built;
    return built;
  }

  static ThemeData dark([ColorScheme? dynamicScheme, bool oled = false]) {
    if (dynamicScheme == null) {
      if (oled) {
        return _cachedDefaultOledDark ??=
            _build(_applyOled(_darkBase(null)), darkText: true, oled: true);
      }
      return _cachedDefaultDark ??= _build(_darkBase(null), darkText: true);
    }
    if ((identical(dynamicScheme, _lastDynamicDarkScheme) ||
            dynamicScheme == _lastDynamicDarkScheme) &&
        oled == _lastDynamicDarkOled) {
      return _lastDynamicDarkTheme!;
    }
    final base = oled ? _applyOled(dynamicScheme) : dynamicScheme;
    final built = _build(base, darkText: true, oled: oled);
    _lastDynamicDarkScheme = dynamicScheme;
    _lastDynamicDarkOled = oled;
    _lastDynamicDarkTheme = built;
    return built;
  }

  static ColorScheme _applyOled(ColorScheme base) => base.copyWith(
        surface: Colors.black,
        onSurface: Colors.white,
        surfaceContainerLow: const Color(0xFF0B0C0D),
        surfaceContainer: const Color(0xFF0B0C0D),
        surfaceContainerHigh: const Color(0xFF151618),
        surfaceContainerHighest: const Color(0xFF151618),
        outlineVariant: const Color(0xFF232528),
      );

  /// Clean geometric type scale with tight headlines and tabular-friendly figures.
  static TextTheme _typography(TextTheme t) {
    TextStyle? s(TextStyle? x, {double? ls, FontWeight? w, double? h}) =>
        x?.copyWith(letterSpacing: ls, fontWeight: w, height: h);
    return t.copyWith(
      displaySmall: s(t.displaySmall, ls: -0.9, w: FontWeight.w700, h: 1.12),
      headlineLarge: s(t.headlineLarge, ls: -0.7, w: FontWeight.w700, h: 1.15),
      headlineMedium:
          s(t.headlineMedium, ls: -0.5, w: FontWeight.w700, h: 1.15),
      headlineSmall: s(t.headlineSmall, ls: -0.3, w: FontWeight.w700, h: 1.2),
      titleLarge: s(t.titleLarge, ls: -0.25, w: FontWeight.w700),
      titleMedium: s(t.titleMedium, ls: -0.1, w: FontWeight.w600),
      titleSmall: s(t.titleSmall, ls: 0, w: FontWeight.w600),
      bodyLarge: s(t.bodyLarge, ls: 0, h: 1.45),
      bodyMedium: s(t.bodyMedium, ls: 0, h: 1.42),
      bodySmall: s(t.bodySmall, ls: 0.1, h: 1.38),
      labelLarge: s(t.labelLarge, ls: 0.05, w: FontWeight.w600),
      labelMedium: s(t.labelMedium, ls: 0.15, w: FontWeight.w600),
      labelSmall: s(t.labelSmall, ls: 0.2, w: FontWeight.w500),
    );
  }

  static ThemeData _build(
    ColorScheme base, {
    bool darkText = false,
    bool oled = false,
  }) {
    final baseTextTheme = (darkText
            ? ThemeData.dark(useMaterial3: true).textTheme
            : ThemeData.light(useMaterial3: true).textTheme)
        .apply(fontFamily: _fontFamily);
    final textTheme = _typography(baseTextTheme).apply(
      bodyColor: base.onSurface,
      displayColor: base.onSurface,
    );

    final surface = oled ? Colors.black : base.surface;
    final cardColor = oled ? const Color(0xFF0D0D0D) : base.surfaceContainerLow;
    final outline = darkText
        ? (oled ? const Color(0xFF232528) : base.outlineVariant)
        : base.outlineVariant.withValues(alpha: 0.85);
    const radius = 20.0;

    return ThemeData(
      useMaterial3: true,
      fontFamily: _fontFamily,
      colorScheme: base,
      scaffoldBackgroundColor: surface,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 22,
          letterSpacing: -0.4,
          fontWeight: FontWeight.w700,
          color: base.onSurface,
        ),
        iconTheme: IconThemeData(color: base.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: outline, width: 1),
        ),
        color: cardColor,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: oled ? Colors.black : base.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: darkText
            ? base.primaryContainer
            : base.primary.withValues(alpha: 0.14),
        indicatorShape: const StadiumBorder(),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: sel ? base.primary : base.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
            color: sel ? base.primary : base.onSurfaceVariant,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 3,
        highlightElevation: 5,
        backgroundColor: base.primary,
        foregroundColor: darkText ? breezeBgDark : Colors.white,
        shape: const CircleBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: const StadiumBorder(),
          side: BorderSide(color: outline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkText ? base.surfaceContainerHighest : base.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: base.primary, width: 1.5),
        ),
        floatingLabelStyle: TextStyle(
          color: base.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor:
            oled ? const Color(0xFF0D0D0D) : base.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: outline),
        ),
        titleTextStyle: textTheme.headlineSmall,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor:
            oled ? const Color(0xFF0D0D0D) : base.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: base.inverseSurface,
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: base.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: outline),
        backgroundColor:
            darkText ? base.surfaceContainerHighest : base.surfaceContainer,
        labelStyle: textTheme.labelMedium,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        linearMinHeight: 6,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      dividerTheme: DividerThemeData(color: outline, space: 1, thickness: 1),
    );
  }
}
