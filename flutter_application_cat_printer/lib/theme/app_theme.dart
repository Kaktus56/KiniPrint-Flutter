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
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      ),
      useMaterial3: true,
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }
}