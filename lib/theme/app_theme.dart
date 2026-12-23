import 'package:flutter/material.dart';

/// Refined Things 3 × Linear palette — pure matte charcoal dark mode & clean alabaster light mode,
/// with hairline borders and zero visual clutter.
class ArcColors {
  static const emerald = Color(0xFF10B981);
  static const sky = Color(0xFF0EA5E9);
  static const amber = Color(0xFFF59E0B);
  static const violet = Color(0xFF8B5CF6);
  static const coral = Color(0xFFF43F5E);
  static const teal = Color(0xFF14B8A6);

  // Light mode (clean warm-neutral alabaster)
  static const lightCanvas = Color(0xFFF7F7F8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSubtle = Color(0xFFF0F0F2);
  static const lightBorder = Color(0xFFE6E6E9);
  static const lightTextPrimary = Color(0xFF121214);
  static const lightTextSecondary = Color(0xFF71717A);

  // Dark mode (pure matte black & light-black charcoal — zero blue cast)
  static const darkCanvas = Color(0xFF0A0A0B);
  static const darkSurface = Color(0xFF131315);
  static const darkSurfaceSubtle = Color(0xFF1B1B1E);
  static const darkBorder = Color(0xFF232327);
  static const darkTextPrimary = Color(0xFFF4F4F5);
  static const darkTextSecondary = Color(0xFF9A9AA3);
}

class ArcTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: ArcColors.lightTextPrimary,
      secondary: ArcColors.emerald,
      tertiary: ArcColors.amber,
      surface: ArcColors.lightSurface,
      onSurface: ArcColors.lightTextPrimary,
      outline: ArcColors.lightBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ArcColors.lightCanvas,
      dividerTheme: const DividerThemeData(
        color: ArcColors.lightBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ArcColors.lightCanvas,
        foregroundColor: ArcColors.lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ArcColors.lightSurfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: ArcColors.lightTextPrimary, width: 1.2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      ),
      textTheme: _textTheme(ArcColors.lightTextPrimary, ArcColors.lightTextSecondary),
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: ArcColors.darkTextPrimary,
      secondary: ArcColors.emerald,
      tertiary: ArcColors.amber,
      surface: ArcColors.darkSurface,
      onSurface: ArcColors.darkTextPrimary,
      outline: ArcColors.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ArcColors.darkCanvas,
      dividerTheme: const DividerThemeData(
        color: ArcColors.darkBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ArcColors.darkCanvas,
        foregroundColor: ArcColors.darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ArcColors.darkSurfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: ArcColors.darkTextPrimary, width: 1.2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      ),
      textTheme: _textTheme(ArcColors.darkTextPrimary, ArcColors.darkTextSecondary),
    );
  }

  static TextTheme _textTheme(Color primary, Color secondary) {
    return TextTheme(
      headlineMedium: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: primary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: secondary,
      ),
      labelMedium: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: secondary,
      ),
    );
  }
}
