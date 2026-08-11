import 'package:flutter/material.dart';

/// Neutral asphalt palette: greys carry the whole screen and a single green
/// accent marks the one action the player is meant to take.
class AppColors {
  AppColors._();

  /// Inset controls (bet box, difficulty track) sit a step below the panel.
  static const Color road = Color(0xFF3A3A3A);
  static const Color roadDark = Color(0xFF262626);
  static const Color asphalt = Color(0xFF6D6D6D);

  /// Backs the pavement artwork, so it matches its paving slabs.
  static const Color sidewalk = Color(0xFFA6A6A6);

  static const Color panel = Color(0xFF2D2D2D);
  static const Color panelLight = Color(0xFF474747);

  /// Matches the native splash backdrop (see flutter_native_splash.yaml), so
  /// the handoff from the system splash to the loading screen is seamless.
  static const Color splash = Color(0xFF232323);

  static const Color green = Color(0xFF4CAF50);
  static const Color greenDark = Color(0xFF3B8F3F);

  /// Reserved for banking winnings — the only warm colour on the screen, so a
  /// cash-out never reads as just another grey control.
  static const Color gold = Color(0xFFF0B429);
  static const Color goldDark = Color(0xFFC98F0A);
  static const Color coin = Color(0xFFFFC23D);
  static const Color token = Color(0xFF4FD1E0);
  static const Color danger = Color(0xFFE4553F);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textMuted = Color(0xFF9E9E9E);
}

class AppTheme {
  AppTheme._();

  /// Bundled locally in pubspec — no runtime fetch from Google Fonts.
  static const String _fontFamily = 'Fredoka';

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.roadDark,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.green,
        secondary: AppColors.gold,
        surface: AppColors.panel,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: _fontFamily,
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
    );
  }

  static TextStyle title(double size, {Color? color, FontWeight? weight}) =>
      TextStyle(
        fontFamily: _fontFamily,
        fontSize: size,
        fontWeight: weight ?? FontWeight.w600,
        color: color ?? AppColors.textPrimary,
      );
}
