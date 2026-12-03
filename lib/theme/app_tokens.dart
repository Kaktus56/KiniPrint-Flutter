// Flutter's equivalent of colors.xml + attrs: a typed set swapped with the theme.
// Status hues are SEMANTIC and must not be user-themed; only lightness adapts.
import 'package:flutter/material.dart';

@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  // Surfaces
  final Color previewBackground;
  final Color hint;

  // Status containers: bar background, progress fill, active-mode highlight
  final Color idleContainer;
  final Color infoContainer;
  final Color okContainer;
  final Color warnContainer;
  final Color errorContainer;

  // Labels
  final Color onStatusContainer; // bar text, uniform across states
  final Color onInfoContainer;   // "printing" button label
  final Color onErrorContainer;  // "cancel" button label

  // Icons
  final Color iconMuted;
  final Color iconOk;
  final Color iconError;

  final Color lockedContainer;
  final Color onLockedContainer;
  final Color iconDestructive;

  const AppTokens({
    required this.previewBackground,
    required this.hint,
    required this.idleContainer,
    required this.infoContainer,
    required this.okContainer,
    required this.warnContainer,
    required this.errorContainer,
    required this.onStatusContainer,
    required this.onInfoContainer,
    required this.onErrorContainer,
    required this.iconMuted,
    required this.iconOk,
    required this.iconError,
    required this.lockedContainer,
    required this.onLockedContainer,
    required this.iconDestructive,
  });

  /// Identical to the colors used before theming — no visual change.
  static final AppTokens light = AppTokens(
    previewBackground: Colors.grey[200]!,
    hint: Colors.grey,
    idleContainer: Colors.grey[300]!,
    infoContainer: Colors.blue[100]!,
    okContainer: Colors.green[100]!,
    warnContainer: Colors.orange[100]!,
    errorContainer: Colors.red[100]!,
    onStatusContainer: Colors.black,
    onInfoContainer: Colors.blue,
    onErrorContainer: Colors.red,
    iconMuted: Colors.grey[700]!,
    iconOk: Colors.green[800]!,
    iconError: Colors.red,
    lockedContainer: Colors.red[100]!,
    onLockedContainer: Colors.red[800]!,
    iconDestructive: Colors.redAccent,
  );

  /// Same hues, inverted lightness: dark containers, light labels.
  static final AppTokens dark = AppTokens(
    previewBackground: Colors.grey[850]!,
    hint: Colors.grey[500]!,
    idleContainer: Colors.grey[800]!,
    infoContainer: Colors.blue[900]!,
    okContainer: Colors.green[900]!,
    warnContainer: Colors.orange[900]!,
    errorContainer: Colors.red[900]!,
    onStatusContainer: Colors.grey[200]!,
    onInfoContainer: Colors.blue[100]!,
    onErrorContainer: Colors.red[100]!,
    iconMuted: Colors.grey[400]!,
    iconOk: Colors.green[200]!,
    iconError: Colors.red[300]!,
    lockedContainer: Colors.red[900]!,
    onLockedContainer: Colors.red[100]!,
    iconDestructive: Colors.red[300]!,
  );

  @override
  AppTokens copyWith({
    Color? previewBackground,
    Color? hint,
    Color? idleContainer,
    Color? infoContainer,
    Color? okContainer,
    Color? warnContainer,
    Color? errorContainer,
    Color? onStatusContainer,
    Color? onInfoContainer,
    Color? onErrorContainer,
    Color? iconMuted,
    Color? iconOk,
    Color? iconError,
    Color? lockedContainer,
    Color? onLockedContainer,
    Color? iconDestructive,
  }) {
    return AppTokens(
      previewBackground: previewBackground ?? this.previewBackground,
      hint: hint ?? this.hint,
      idleContainer: idleContainer ?? this.idleContainer,
      infoContainer: infoContainer ?? this.infoContainer,
      okContainer: okContainer ?? this.okContainer,
      warnContainer: warnContainer ?? this.warnContainer,
      errorContainer: errorContainer ?? this.errorContainer,
      onStatusContainer: onStatusContainer ?? this.onStatusContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      onErrorContainer: onErrorContainer ?? this.onErrorContainer,
      iconMuted: iconMuted ?? this.iconMuted,
      iconOk: iconOk ?? this.iconOk,
      iconError: iconError ?? this.iconError,
      lockedContainer: lockedContainer ?? this.lockedContainer,
      onLockedContainer: onLockedContainer ?? this.onLockedContainer,
      iconDestructive: iconDestructive ?? this.iconDestructive,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      previewBackground: Color.lerp(previewBackground, other.previewBackground, t)!,
      hint: Color.lerp(hint, other.hint, t)!,
      idleContainer: Color.lerp(idleContainer, other.idleContainer, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      okContainer: Color.lerp(okContainer, other.okContainer, t)!,
      warnContainer: Color.lerp(warnContainer, other.warnContainer, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      onStatusContainer: Color.lerp(onStatusContainer, other.onStatusContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      onErrorContainer: Color.lerp(onErrorContainer, other.onErrorContainer, t)!,
      iconMuted: Color.lerp(iconMuted, other.iconMuted, t)!,
      iconOk: Color.lerp(iconOk, other.iconOk, t)!,
      iconError: Color.lerp(iconError, other.iconError, t)!,
      lockedContainer: Color.lerp(lockedContainer, other.lockedContainer, t)!,
      onLockedContainer: Color.lerp(onLockedContainer, other.onLockedContainer, t)!,
      iconDestructive: Color.lerp(iconDestructive, other.iconDestructive, t)!,
    );
  }
}

/// context.tokens.okContainer
extension AppTokensAccess on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}