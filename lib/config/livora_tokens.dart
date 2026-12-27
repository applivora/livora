import 'package:flutter/material.dart';

/// Design tokens. Read them with `context.tokens`.
@immutable
class LivoraTokens extends ThemeExtension<LivoraTokens> {
  final Color bg;
  final Color surface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color primaryFill;
  final Color onPrimary;
  final Color primaryText;
  final Color vibe;
  final Color onVibe;
  final Color success;
  final Color danger;

  const LivoraTokens({
    required this.bg,
    required this.surface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.primaryFill,
    required this.onPrimary,
    required this.primaryText,
    required this.vibe,
    required this.onVibe,
    required this.success,
    required this.danger,
  });

  static const dark = LivoraTokens(
    bg: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    border: Color(0xFF3A3A3D),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA1A1A8),
    primaryFill: Color(0xFF2A6FE6),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFF5B9BFF),
    vibe: Color(0xFFFF9A7B),
    onVibe: Color(0xFF14161B),
    success: Color(0xFF5DD39E),
    danger: Color(0xFFFF8A80),
  );

  static const light = LivoraTokens(
    bg: Color(0xFFF2F2F7),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFD5D9E0),
    textPrimary: Color(0xFF14161B),
    textSecondary: Color(0xFF5B6472),
    primaryFill: Color(0xFF1F5ACB),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFF1F5ACB),
    vibe: Color(0xFFA93D1B),
    onVibe: Color(0xFFFFFFFF),
    success: Color(0xFF187648),
    danger: Color(0xFFC0342B),
  );

  // Spacing
  static const double space4 = 4;
  static const double space8 = 8;
  static const double space12 = 12;
  static const double space16 = 16;
  static const double space24 = 24;
  static const double space32 = 32;

  // Radius
  static const double radiusInput = 12;
  static const double radiusCard = 20;
  static const double radiusListing = 24;
  static const double radiusSheet = 24;
  static const double radiusPill = 999;

  static const double minTouch = 48;
  static const Duration tapMotion = Duration(milliseconds: 150);
  static const Duration pageMotion = Duration(milliseconds: 250);

  TextStyle get largeTitle => TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    height: 1.25,
    letterSpacing: -0.6,
  );
  TextStyle get display => TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    height: 1.2,
  );
  TextStyle get title => TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    height: 1.25,
  );
  TextStyle get section => TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    height: 1.25,
  );
  TextStyle get heading =>
      TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: textPrimary);
  TextStyle get row => TextStyle(fontSize: 16, color: textPrimary, height: 1.3);
  TextStyle get body =>
      TextStyle(fontSize: 15, color: textPrimary, height: 1.4);
  TextStyle get caption =>
      TextStyle(fontSize: 12, color: textSecondary, height: 1.35);
  TextStyle get label => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: textSecondary,
  );

  @override
  LivoraTokens copyWith() => this;

  @override
  LivoraTokens lerp(ThemeExtension<LivoraTokens>? other, double t) {
    if (other is! LivoraTokens) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return LivoraTokens(
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      border: mix(border, other.border),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      primaryFill: mix(primaryFill, other.primaryFill),
      onPrimary: mix(onPrimary, other.onPrimary),
      primaryText: mix(primaryText, other.primaryText),
      vibe: mix(vibe, other.vibe),
      onVibe: mix(onVibe, other.onVibe),
      success: mix(success, other.success),
      danger: mix(danger, other.danger),
    );
  }
}

extension LivoraTokensContext on BuildContext {
  LivoraTokens get tokens {
    final theme = Theme.of(this);
    return theme.extension<LivoraTokens>() ??
        (theme.brightness == Brightness.dark
            ? LivoraTokens.dark
            : LivoraTokens.light);
  }

  /// Zero when the system asks for animations to be turned off.
  Duration motion(Duration normal) =>
      (MediaQuery.maybeOf(this)?.disableAnimations ?? false)
          ? Duration.zero
          : normal;
}
