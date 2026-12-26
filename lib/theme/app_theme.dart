import 'package:flutter/material.dart';

/// Clean theme modes: System (Auto), Light, Dark (Charcoal), or Dark (OLED / Lights Out).
enum ArcThemePreset { system, light, dark, oled }

/// Curated accent themes (Todoist-inspired light/dark adapted saturation + monochrome).
enum ArcAccentPreset {
  arcBlue(
    'Blueberry (Arc Default)',
    Color(0xFF246FE0),
    Color(0xFF5294FF),
    Color(0xFFEFF6FF),
    Color(0xFF1E2B3E),
  ),
  crimson(
    'Coral Red',
    Color(0xFFE44332),
    Color(0xFFDE4C3C),
    Color(0xFFFFF6F0),
    Color(0xFF3A2523),
  ),
  moonstone(
    'Moonstone',
    Color(0xFF475569),
    Color(0xFF94A3B8),
    Color(0xFFF1F5F9),
    Color(0xFF272D35),
  ),
  tangerine(
    'Tangerine',
    Color(0xFFE67E22),
    Color(0xFFF39C12),
    Color(0xFFFEF5E7),
    Color(0xFF382D1E),
  ),
  emerald(
    'Kale Green',
    Color(0xFF2E7D32),
    Color(0xFF4CAF50),
    Color(0xFFF4FBF7),
    Color(0xFF1F3024),
  ),
  teal(
    'Teal',
    Color(0xFF0D9488),
    Color(0xFF2DD4BF),
    Color(0xFFF0FDFA),
    Color(0xFF1B3130),
  ),
  indigo(
    'Lavender',
    Color(0xFF7E57C2),
    Color(0xFFB388FF),
    Color(0xFFF5F3FF),
    Color(0xFF2B233A),
  ),
  raspberry(
    'Raspberry',
    Color(0xFFC2185B),
    Color(0xFFF06292),
    Color(0xFFFDF2F8),
    Color(0xFF38202B),
  ),
  monochrome(
    'Black',
    Color(0xFF202020),
    Color(0xFFE5E5E5),
    Color(0xFFF3EFEA),
    Color(0xFF2D2D2D),
  );

  final String label;
  final Color lightColor;
  final Color darkColor;
  final Color lightSubtleTint;
  final Color darkSubtleTint;

  const ArcAccentPreset(
    this.label,
    this.lightColor,
    this.darkColor,
    this.lightSubtleTint,
    this.darkSubtleTint,
  );

  Color forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? darkColor : lightColor;

  Color subtleTintFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkSubtleTint : lightSubtleTint;

  Color onPrimaryFor(Brightness brightness) {
    if (this == ArcAccentPreset.monochrome) {
      return brightness == Brightness.dark
          ? const Color(0xFF141414)
          : Colors.white;
    }
    return Colors.white;
  }

  static ArcAccentPreset fromName(String? raw) {
    return ArcAccentPreset.values.firstWhere(
      (p) => p.name == raw,
      orElse: () => ArcAccentPreset.arcBlue,
    );
  }
}

/// Custom semantic surface & priority tokens (Todoist-inspired neutral architecture).
@immutable
class ArcTokens extends ThemeExtension<ArcTokens> {
  final Color mainCanvas;
  final Color sidebarSurface;
  final Color elevatedModal;
  final Color activeRowFill;
  final Color subtleAccentTint;
  final Color hairlineDivider;
  final Color primaryText;
  final Color secondaryText;
  final Color priority1;
  final Color priority2;
  final Color priority3;
  final Color priority4;

  const ArcTokens({
    required this.mainCanvas,
    required this.sidebarSurface,
    required this.elevatedModal,
    required this.activeRowFill,
    required this.subtleAccentTint,
    required this.hairlineDivider,
    required this.primaryText,
    required this.secondaryText,
    this.priority1 = const Color(0xFFD1453B),
    this.priority2 = const Color(0xFFEB8909),
    this.priority3 = const Color(0xFF246FE0),
    required this.priority4,
  });

  @override
  ArcTokens copyWith({
    Color? mainCanvas,
    Color? sidebarSurface,
    Color? elevatedModal,
    Color? activeRowFill,
    Color? subtleAccentTint,
    Color? hairlineDivider,
    Color? primaryText,
    Color? secondaryText,
    Color? priority4,
  }) {
    return ArcTokens(
      mainCanvas: mainCanvas ?? this.mainCanvas,
      sidebarSurface: sidebarSurface ?? this.sidebarSurface,
      elevatedModal: elevatedModal ?? this.elevatedModal,
      activeRowFill: activeRowFill ?? this.activeRowFill,
      subtleAccentTint: subtleAccentTint ?? this.subtleAccentTint,
      hairlineDivider: hairlineDivider ?? this.hairlineDivider,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      priority4: priority4 ?? this.priority4,
    );
  }

  @override
  ArcTokens lerp(ThemeExtension<ArcTokens>? other, double t) {
    if (other is! ArcTokens) return this;
    return ArcTokens(
      mainCanvas: Color.lerp(mainCanvas, other.mainCanvas, t)!,
      sidebarSurface: Color.lerp(sidebarSurface, other.sidebarSurface, t)!,
      elevatedModal: Color.lerp(elevatedModal, other.elevatedModal, t)!,
      activeRowFill: Color.lerp(activeRowFill, other.activeRowFill, t)!,
      subtleAccentTint: Color.lerp(subtleAccentTint, other.subtleAccentTint, t)!,
      hairlineDivider: Color.lerp(hairlineDivider, other.hairlineDivider, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      priority4: Color.lerp(priority4, other.priority4, t)!,
    );
  }
}

extension ArcThemeContext on BuildContext {
  ArcTokens get arc => Theme.of(this).extension<ArcTokens>()!;
}

class ArcColors {
  // Signature Origami Icon Brand Palette
  static const brandIce = Color(0xFF54C5F8);
  static const brandSky = Color(0xFF29B6F6);
  static const brandAzure = Color(0xFF246FE0);
  static const brandCobalt = Color(0xFF1D4ED8);

  // Semantic Accents (used sparingly — primary UI follows Theme.of(context).colorScheme.primary)
  static const emerald = Color(0xFF2E7D32);
  static const sky = brandSky;
  static const amber = Color(0xFFEB8909);
  static const indigo = Color(0xFF7E57C2);
  static const violet = Color(0xFF7E57C2);
  static const coral = Color(0xFFD1453B);
  static const teal = Color(0xFF0D9488);

  static const arcGradient = [brandCobalt, brandAzure, brandSky, brandIce];

  // Light Mode — Warm neutral off-white & crisp white surfaces (zero blue wash)
  static const lightCanvas = Color(0xFFFFFFFF);
  static const lightSidebar = Color(0xFFFCFAF8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSubtle = Color(0xFFF3EFEA);
  static const lightBorder = Color(0xFFE6E6E6);
  static const lightTextPrimary = Color(0xFF202020);
  static const lightTextSecondary = Color(0xFF666666);

  // Dark Mode (Default Charcoal — low-glare neutral gray, zero blue wash)
  static const darkCanvas = Color(0xFF1F1F1F);
  static const darkSidebar = Color(0xFF262626);
  static const darkSurface = Color(0xFF282828);
  static const darkSurfaceSubtle = Color(0xFF333333);
  static const darkBorder = Color(0xFF363636);
  static const darkTextPrimary = Color(0xFFEDEDED);
  static const darkTextSecondary = Color(0xFFA3A3A3);

  // Dark Mode (OLED / Lights Out — pure black canvas)
  static const oledCanvas = Color(0xFF000000);
  static const oledSidebar = Color(0xFF121212);
  static const oledSurface = Color(0xFF181818);
  static const oledSurfaceSubtle = Color(0xFF222222);
  static const oledBorder = Color(0xFF262626);
  static const oledTextPrimary = Color(0xFFF2F2F2);
  static const oledTextSecondary = Color(0xFF8E8E8E);
}

class ArcTheme {
  static ThemeData light({ArcAccentPreset accent = ArcAccentPreset.arcBlue}) {
    final primary = accent.lightColor;
    final onPrimary = accent.onPrimaryFor(Brightness.light);
    final tokens = ArcTokens(
      mainCanvas: ArcColors.lightCanvas,
      sidebarSurface: ArcColors.lightSidebar,
      elevatedModal: ArcColors.lightSurface,
      activeRowFill: ArcColors.lightSurfaceSubtle,
      subtleAccentTint: accent.lightSubtleTint,
      hairlineDivider: ArcColors.lightBorder,
      primaryText: ArcColors.lightTextPrimary,
      secondaryText: ArcColors.lightTextSecondary,
      priority4: const Color(0xFF808080),
    );
    final colorScheme = ColorScheme.light(
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      tertiary: primary,
      error: ArcColors.coral,
      surface: ArcColors.lightSurface,
      onSurface: ArcColors.lightTextPrimary,
      surfaceContainerLow: ArcColors.lightSidebar,
      surfaceContainerHigh: ArcColors.lightSurface,
      outline: ArcColors.lightBorder,
      outlineVariant: ArcColors.lightBorder,
    );

    return _buildTheme(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      tokens: tokens,
      accent: primary,
      onAccent: onPrimary,
    );
  }

  static ThemeData dark({
    ArcAccentPreset accent = ArcAccentPreset.arcBlue,
    bool oled = false,
  }) {
    final primary = accent.darkColor;
    final onPrimary = accent.onPrimaryFor(Brightness.dark);
    final canvas = oled ? ArcColors.oledCanvas : ArcColors.darkCanvas;
    final sidebar = oled ? ArcColors.oledSidebar : ArcColors.darkSidebar;
    final surface = oled ? ArcColors.oledSurface : ArcColors.darkSurface;
    final subtle =
        oled ? ArcColors.oledSurfaceSubtle : ArcColors.darkSurfaceSubtle;
    final border = oled ? ArcColors.oledBorder : ArcColors.darkBorder;
    final textPrimary =
        oled ? ArcColors.oledTextPrimary : ArcColors.darkTextPrimary;
    final textSecondary =
        oled ? ArcColors.oledTextSecondary : ArcColors.darkTextSecondary;

    final tokens = ArcTokens(
      mainCanvas: canvas,
      sidebarSurface: sidebar,
      elevatedModal: surface,
      activeRowFill: subtle,
      subtleAccentTint: accent.darkSubtleTint,
      hairlineDivider: border,
      primaryText: textPrimary,
      secondaryText: textSecondary,
      priority4: const Color(0xFF666666),
    );
    final colorScheme = ColorScheme.dark(
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      tertiary: primary,
      error: ArcColors.coral,
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerLow: sidebar,
      surfaceContainerHigh: surface,
      outline: border,
      outlineVariant: border,
    );

    return _buildTheme(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      tokens: tokens,
      accent: primary,
      onAccent: onPrimary,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required ArcTokens tokens,
    required Color accent,
    required Color onAccent,
  }) {
    final textTheme = _textTheme(tokens.primaryText, tokens.secondaryText);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.mainCanvas,
      dividerColor: tokens.hairlineDivider,
      // InkRipple avoids SkSL/Impeller InkSparkle shader jank on Windows desktop
      splashFactory: InkRipple.splashFactory,
      dividerTheme: DividerThemeData(
        color: tokens.hairlineDivider,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.mainCanvas,
        foregroundColor: tokens.primaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.elevatedModal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: tokens.hairlineDivider),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.elevatedModal,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.primaryText,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          side: BorderSide(color: tokens.hairlineDivider),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? onAccent : tokens.secondaryText),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? accent : tokens.hairlineDivider),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.sidebarSurface,
        elevation: 0,
        height: 68,
        indicatorColor: tokens.subtleAccentTint,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : tokens.secondaryText,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.activeRowFill,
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
      extensions: [tokens],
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
