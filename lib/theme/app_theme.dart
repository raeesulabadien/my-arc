import 'package:flutter/material.dart';

/// Three carefully crafted themes:
/// - [light]: Crisp warm paper Pearl (daytime clarity)
/// - [dim]: Twilight Slate (soft in-between charcoal — zero stark black glare)
/// - [dark]: Deep Midnight Obsidian (AMOLED-friendly, matches the My Arc emblem)
enum ArcThemePreset { light, dim, dark }

class ArcColors {
  static const emerald = Color(0xFF10B981);
  static const sky = Color(0xFF38BDF8);
  static const amber = Color(0xFFF59E0B);
  static const indigo = Color(0xFF6366F1);
  static const violet = Color(0xFF8B5CF6);
  static const coral = Color(0xFFFB7185);
  static const teal = Color(0xFF14B8A6);

  static const arcGradient = [emerald, sky, amber];

  // Light mode (warm paper pearl + pure elevated cards)
  static const lightCanvas = Color(0xFFF5F7FB);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSubtle = Color(0xFFEDF1F7);
  static const lightBorder = Color(0xFFE2E8F0);
  static const lightTextPrimary = Color(0xFF0F172A);
  static const lightTextSecondary = Color(0xFF64748B);

  // Dim / Twilight mode (soft, calm in-between slate — like Discord Dim / TickTick Dusk)
  static const dimCanvas = Color(0xFF171C26);
  static const dimSurface = Color(0xFF202736);
  static const dimSurfaceSubtle = Color(0xFF293245);
  static const dimBorder = Color(0xFF333F56);
  static const dimTextPrimary = Color(0xFFF1F5F9);
  static const dimTextSecondary = Color(0xFF9BA8BE);

  // Dark mode (deep midnight obsidian-navy)
  static const darkCanvas = Color(0xFF080B11);
  static const darkSurface = Color(0xFF101521);
  static const darkSurfaceSubtle = Color(0xFF171E2E);
  static const darkBorder = Color(0xFF212A3E);
  static const darkTextPrimary = Color(0xFFF8FAFC);
  static const darkTextSecondary = Color(0xFF94A3B8);
}

class ArcTheme {
  static ThemeData forPreset(ArcThemePreset preset) {
    return switch (preset) {
      ArcThemePreset.light => light(),
      ArcThemePreset.dim => dim(),
      ArcThemePreset.dark => dark(),
    };
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: ArcColors.lightTextPrimary,
      onPrimary: Colors.white,
      secondary: ArcColors.emerald,
      tertiary: ArcColors.amber,
      surface: ArcColors.lightSurface,
      onSurface: ArcColors.lightTextPrimary,
      outline: ArcColors.lightBorder,
    );

    return _buildTheme(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      canvas: ArcColors.lightCanvas,
      surface: ArcColors.lightSurface,
      surfaceSubtle: ArcColors.lightSurfaceSubtle,
      border: ArcColors.lightBorder,
      textPrimary: ArcColors.lightTextPrimary,
      textSecondary: ArcColors.lightTextSecondary,
    );
  }

  static ThemeData dim() {
    const colorScheme = ColorScheme.dark(
      primary: ArcColors.dimTextPrimary,
      onPrimary: ArcColors.dimCanvas,
      secondary: ArcColors.emerald,
      tertiary: ArcColors.amber,
      surface: ArcColors.dimSurface,
      onSurface: ArcColors.dimTextPrimary,
      outline: ArcColors.dimBorder,
    );

    return _buildTheme(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      canvas: ArcColors.dimCanvas,
      surface: ArcColors.dimSurface,
      surfaceSubtle: ArcColors.dimSurfaceSubtle,
      border: ArcColors.dimBorder,
      textPrimary: ArcColors.dimTextPrimary,
      textSecondary: ArcColors.dimTextSecondary,
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: ArcColors.darkTextPrimary,
      onPrimary: ArcColors.darkCanvas,
      secondary: ArcColors.emerald,
      tertiary: ArcColors.amber,
      surface: ArcColors.darkSurface,
      onSurface: ArcColors.darkTextPrimary,
      outline: ArcColors.darkBorder,
    );

    return _buildTheme(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      canvas: ArcColors.darkCanvas,
      surface: ArcColors.darkSurface,
      surfaceSubtle: ArcColors.darkSurfaceSubtle,
      border: ArcColors.darkBorder,
      textPrimary: ArcColors.darkTextPrimary,
      textSecondary: ArcColors.darkTextSecondary,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required Color canvas,
    required Color surface,
    required Color surfaceSubtle,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final textTheme = _textTheme(textPrimary, textSecondary);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(
        color: border.withValues(alpha: 0.75),
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        height: 68,
        indicatorColor: textPrimary.withValues(alpha: 0.09),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? textPrimary : textSecondary,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: ArcColors.sky, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      textTheme: textTheme,
    );
  }

  static TextTheme _textTheme(Color primary, Color secondary) {
    return TextTheme(
      headlineMedium: TextStyle(
        fontSize: 26.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        height: 1.18,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.25,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: primary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: secondary,
      ),
      labelMedium: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: secondary,
      ),
    );
  }
}
