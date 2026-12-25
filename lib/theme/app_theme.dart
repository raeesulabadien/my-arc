import 'package:flutter/material.dart';

/// Three modern, cohesive themes built around the My Arc origami emblem
/// (Ice Cyan #54C5F8 · Electric Sky #29B6F6 · Deep Cobalt #02569B):
/// - [light]: Crisp Ice-Pearl (bright, airy daytime clarity)
/// - [dim]: Twilight Azure-Slate (calm in-between slate — zero stark black glare)
/// - [dark]: Deep Cobalt-Obsidian (rich dark mode with electric cyan accents)
enum ArcThemePreset { light, dim, dark }

class ArcColors {
  // Signature Origami Icon Brand Palette
  static const brandIce = Color(0xFF54C5F8);
  static const brandSky = Color(0xFF29B6F6);
  static const brandAzure = Color(0xFF0284C7);
  static const brandCobalt = Color(0xFF02569B);

  // Semantic Accents (Todoist / TickTick clarity)
  static const emerald = Color(0xFF10B981);
  static const sky = brandSky;
  static const amber = Color(0xFFF59E0B);
  static const indigo = Color(0xFF6366F1);
  static const violet = Color(0xFF8B5CF6);
  static const coral = Color(0xFFFB7185);
  static const teal = Color(0xFF14B8A6);

  // Signature Arc ring gradient matching the icon
  static const arcGradient = [brandCobalt, brandAzure, brandSky, brandIce];

  // Light mode (clean ice-pearl + crisp white cards)
  static const lightCanvas = Color(0xFFF4F8FC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSubtle = Color(0xFFEAF2FA);
  static const lightBorder = Color(0xFFDCE7F3);
  static const lightTextPrimary = Color(0xFF0B192C);
  static const lightTextSecondary = Color(0xFF5B708A);

  // Dim / Twilight mode (calm azure-slate in-between theme)
  static const dimCanvas = Color(0xFF141C2B);
  static const dimSurface = Color(0xFF1C2638);
  static const dimSurfaceSubtle = Color(0xFF253249);
  static const dimBorder = Color(0xFF2F3F5C);
  static const dimTextPrimary = Color(0xFFF1F6FC);
  static const dimTextSecondary = Color(0xFF97ABC5);

  // Dark mode (deep cobalt-obsidian)
  static const darkCanvas = Color(0xFF070B12);
  static const darkSurface = Color(0xFF0F1624);
  static const darkSurfaceSubtle = Color(0xFF162033);
  static const darkBorder = Color(0xFF1F2D45);
  static const darkTextPrimary = Color(0xFFF8FBFF);
  static const darkTextSecondary = Color(0xFF8FA4C0);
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
      primary: ArcColors.brandAzure,
      onPrimary: Colors.white,
      secondary: ArcColors.brandSky,
      tertiary: ArcColors.brandCobalt,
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
      accent: ArcColors.brandAzure,
    );
  }

  static ThemeData dim() {
    const colorScheme = ColorScheme.dark(
      primary: ArcColors.brandSky,
      onPrimary: Color(0xFF04182B),
      secondary: ArcColors.brandIce,
      tertiary: ArcColors.emerald,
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
      accent: ArcColors.brandSky,
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: ArcColors.brandSky,
      onPrimary: Color(0xFF04182B),
      secondary: ArcColors.brandIce,
      tertiary: ArcColors.emerald,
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
      accent: ArcColors.brandSky,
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
    required Color accent,
  }) {
    final textTheme = _textTheme(textPrimary, textSecondary);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(
        color: border.withValues(alpha: 0.78),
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
          borderRadius: BorderRadius.circular(22),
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
          backgroundColor: accent,
          foregroundColor: brightness == Brightness.light ? Colors.white : const Color(0xFF04182B),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? accent : border),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        height: 68,
        indicatorColor: accent.withValues(alpha: brightness == Brightness.light ? 0.14 : 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : textSecondary,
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
          borderSide: BorderSide(color: accent, width: 1.6),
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
