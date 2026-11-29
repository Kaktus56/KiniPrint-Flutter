// One seed drives the whole Material palette; semantic tokens are attached
// as a ThemeExtension. "custom" mode will reuse this builder with overrides.
import 'package:flutter/material.dart';
import 'app_tokens.dart';

class AppTheme {
  static ThemeData light(Color seed) =>
      _build(seed, Brightness.light, AppTokens.light);

  static ThemeData dark(Color seed) =>
      _build(seed, Brightness.dark, AppTokens.dark);

  static ThemeData _build(Color seed, Brightness brightness, AppTokens tokens) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    final isDark = brightness == Brightness.dark;
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        // In dark mode `primary` becomes a light tint: a 20px sliver of it next
        // to the status bar screams for attention. primaryContainer stays deep.
        backgroundColor: isDark ? scheme.primaryContainer : scheme.primary,
        foregroundColor: isDark ? scheme.onPrimaryContainer : scheme.onPrimary,
        elevation: 0,
      ),
      snackBarTheme: SnackBarThemeData(
        // Material inverts snackbars; in dark mode that is a full-white slab.
        // An elevated dark surface stays readable without blinding.
        backgroundColor:
            isDark ? scheme.surfaceContainerHigh : scheme.inverseSurface,
        contentTextStyle: TextStyle(
          color: isDark ? scheme.onSurface : scheme.onInverseSurface,
        ),
      ),
    );
  }
}