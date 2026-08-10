import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warm "sunset asphalt" palette used across the whole game.
class AppColors {
  AppColors._();

  static const Color road = Color(0xFF5E5A55);
  static const Color roadDark = Color(0xFF3A3733);
  static const Color asphalt = Color(0xFF6B6763);
  static const Color sidewalk = Color(0xFFC9C4BB);

  static const Color panel = Color(0xFF221C19);
  static const Color panelLight = Color(0xFF352C27);

  /// Matches the native splash backdrop (see flutter_native_splash.yaml), so
  /// the handoff from the system splash to the loading screen is seamless.
  static const Color splash = Color(0xFF1A1614);

  static const Color green = Color(0xFF3FBF63);
  static const Color greenDark = Color(0xFF2C9349);
  static const Color gold = Color(0xFFF2A81C);
  static const Color goldDark = Color(0xFFC97F00);
  static const Color coin = Color(0xFFFFC23D);
  static const Color token = Color(0xFF4FD1E0);
  static const Color danger = Color(0xFFE4553F);

  static const Color textPrimary = Color(0xFFFBF4EC);
  static const Color textMuted = Color(0xFFA79C92);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.roadDark,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.green,
        secondary: AppColors.gold,
        surface: AppColors.panel,
      ),
      textTheme: GoogleFonts.fredokaTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
    );
  }

  static TextStyle title(double size, {Color? color, FontWeight? weight}) =>
      GoogleFonts.fredoka(
        fontSize: size,
        fontWeight: weight ?? FontWeight.w600,
        color: color ?? AppColors.textPrimary,
      );
}
