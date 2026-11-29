// Accent and surfaces are derived from SEPARATE seeds. Sharing one seed made the
// background hue collapse unpredictably for near-grey accents. Both seeds go
// through fromSeed, so Material still guarantees text contrast.
// Exact mode replaces only primary/onPrimary; containers stay derived so the
// dark AppBar keeps its quiet deep tone.
import 'package:flutter/material.dart';
import 'app_tokens.dart';

class AppTheme {
  static ThemeData light(
    Color accentSeed, {
    required Color surfaceSeed,
    Color? previewBackground,
    bool exactAccent = false,
  }) =>
      _build(accentSeed, surfaceSeed, Brightness.light, AppTokens.light,
          previewBackground, exactAccent);

  static ThemeData dark(
    Color accentSeed, {
    required Color surfaceSeed,
    Color? previewBackground,
    bool exactAccent = false,
  }) =>
      _build(accentSeed, surfaceSeed, Brightness.dark, AppTokens.dark,
          previewBackground, exactAccent);

  static ThemeData _build(
    Color accentSeed,
    Color surfaceSeed,
    Brightness brightness,
    AppTokens tokens,
    Color? previewBackground,
    bool exactAccent,
  ) {
    final base =
        ColorScheme.fromSeed(seedColor: surfaceSeed, brightness: brightness);
    final accent =
        ColorScheme.fromSeed(seedColor: accentSeed, brightness: brightness);

    // Surfaces, outlines and error roles stay from `base`; accent families come
    // from `accent`. The *Fixed* roles are left from base — none of the widgets
    // used in this app read them.
    var scheme = base.copyWith(
      primary: accent.primary,
      onPrimary: accent.onPrimary,
      primaryContainer: accent.primaryContainer,
      onPrimaryContainer: accent.onPrimaryContainer,
      secondary: accent.secondary,
      onSecondary: accent.onSecondary,
      secondaryContainer: accent.secondaryContainer,
      onSecondaryContainer: accent.onSecondaryContainer,
      tertiary: accent.tertiary,
      onTertiary: accent.onTertiary,
      tertiaryContainer: accent.tertiaryContainer,
      onTertiaryContainer: accent.onTertiaryContainer,
      inversePrimary: accent.inversePrimary,
    );

    if (exactAccent) {
      scheme = scheme.copyWith(
        primary: accentSeed,
        onPrimary: _readableOn(accentSeed),
      );
    }

    final isDark = brightness == Brightness.dark;
    final effectiveTokens = previewBackground == null
        ? tokens
        : tokens.copyWith(previewBackground: previewBackground);

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: <ThemeExtension<dynamic>>[effectiveTokens],
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? scheme.primaryContainer : scheme.primary,
        foregroundColor: isDark ? scheme.onPrimaryContainer : scheme.onPrimary,
        elevation: 0,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            isDark ? scheme.surfaceContainerHigh : scheme.inverseSurface,
        contentTextStyle: TextStyle(
          color: isDark ? scheme.onSurface : scheme.onInverseSurface,
        ),
      ),
    );
  }

  /// Picks black or white by WCAG contrast ratio against [c].
  static Color _readableOn(Color c) {
    final l = c.computeLuminance();
    final contrastWhite = 1.05 / (l + 0.05);
    final contrastBlack = (l + 0.05) / 0.05;
    return contrastBlack >= contrastWhite
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
  }
}