import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Route Riot Design System
/// Crisp Pure White Background (#FFFFFF), Deep Black Fonts (#000000),
/// and Electric Blue Accents (#0066FF) with strict 1px structural borders.
class AppTheme {
  // Surface Hierarchy - Material 3 Template Style with #F5F6F2 Canvas & #132C3B Seed
  static const Color voidCanvas = Color(0xFFF5F6F2);       // Clean Off-White primary background
  static const Color surfaceDim = Color(0xFFECEEEA);       // Subtle inset wells
  static const Color surfaceCard = Color(0xFFFFFFFF);      // Crisp White cards (1px border)
  static const Color surfaceContainer = Color(0xFFE8ECEF); // Interactive light tiles
  static const Color surfaceHigh = Color(0xFFDEE5EA);      // Active tint tiles
  static const Color surfaceBright = Color(0xFFD0DCE5);    // Hover / highlighted surface

  // Structural Boundaries (Strict 1px Geometric Borders)
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color borderContrast = Color(0xFFCBD5E1);
  static const Color borderFocus = Color(0xFF132C3B);

  // Template Seed Brand Color (#132C3B)
  static const Color brandPrimary = Color(0xFF132C3B);     // Deep Navy Seed Primary
  static const Color brandPrimaryHover = Color(0xFF1B3D52);
  static const Color brandPrimaryGlow = Color(0x1A132C3B); // 10% Seed tint
  static const Color brandSecondary = Color(0xFF1E3A4C);   // Accent Navy
  static const Color brandSecondaryGlow = Color(0x1A1E3A4C);
  static const Color brandTeal = Color(0xFF00A896);        // Restrained Teal Accent
  static const Color brandTealGlow = Color(0x1A00A896);
  static const Color blueLight = Color(0x1A132C3B);        // Light tag fill
  static const Color brandCyan = Color(0xFF132C3B);        // Telemetry highlight
  static const Color brandCyanGlow = Color(0x1A132C3B);

  // Semantic Occupancy Hierarchy (High-contrast legible on White)
  static const Color statusAvailable = Color(0xFF059669);  // Crisp Emerald (<50%)
  static const Color statusModerate = Color(0xFFD97706);   // Deep Amber (50% - 80%)
  static const Color statusCrush = Color(0xFFDC2626);      // High-Contrast Crimson (>80%)
  static const Color statusInfo = Color(0xFF0066FF);       // Electric Blue (Sensors / Live)

  // Typography Contrast Scales (Crisp Black on White)
  static const Color textPrimary = Color(0xFF000000);      // Pure Black primary typography
  static const Color textSecondary = Color(0xFF1E293B);    // Deep Charcoal secondary text
  static const Color textMuted = Color(0xFF475569);        // Legible Slate captions & metadata
  static const Color textInverse = Color(0xFFFFFFFF);      // Pure White on Electric Blue buttons

  // Typography Helpers
  static TextStyle heading({
    double fontSize = 18,
    FontWeight fontWeight = FontWeight.w700,
    Color color = textPrimary,
    double? letterSpacing,
  }) {
    return GoogleFonts.spaceGrotesk(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? (fontSize * -0.03),
    );
  }

  static TextStyle body({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = textSecondary,
    double? height = 1.45,
  }) {
    return GoogleFonts.dmSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  static TextStyle monoNumber({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w600,
    Color color = textPrimary,
    double? letterSpacing = -0.3,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle monoMetric({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color color = textSecondary,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    );
  }

  static TextStyle monoBadge({
    double fontSize = 10,
    FontWeight fontWeight = FontWeight.w700,
    Color color = textPrimary,
    double? letterSpacing = 0.5,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  // Legacy mappings for backwards-compatibility
  static const Color navyPrimary = brandPrimary;
  static const Color navySurface = surfaceCard;
  static const Color blueAccent = brandPrimary;
  static const Color backgroundLight = voidCanvas;
  static const Color surfaceLight = surfaceCard;
  static const Color dividerColor = borderSubtle;
  static const Color crowdLow = statusAvailable;
  static const Color crowdModerate = statusModerate;
  static const Color crowdHigh = statusCrush;
  static const Color crowdOvercrowded = statusCrush;
  static const Color crowdUnknown = textMuted;

  /// Semantic crowd color based on status or percentage
  static Color getCrowdColor(String? status, {double? percentage}) {
    final s = status?.toUpperCase();
    if (s == 'UNAVAILABLE' || s == 'NO_DATA' || s == 'UNKNOWN' || s == 'OFFLINE') {
      return textMuted;
    }
    if (percentage != null) {
      if (percentage < 50.0) return statusAvailable;
      if (percentage <= 80.0) return statusModerate;
      return statusCrush;
    }
    switch (s) {
      case 'LOW':
      case 'AVAILABLE':
        return statusAvailable;
      case 'MODERATE':
        return statusModerate;
      case 'HIGH':
      case 'FULL':
      case 'OVERCROWDED':
      case 'CRUSH':
        return statusCrush;
      default:
        return textMuted;
    }
  }

  /// Strict 1px geometric borders (zero heavy shadows)
  static List<BoxShadow> get cardShadow => const [];
  static List<BoxShadow> get amberGlow => const [];
  static List<BoxShadow> get cyanGlow => const [];
  static List<BoxShadow> get subtleCardShadow => const [];

  /// Primary Light Theme: #F5F6F2 Scaffold Background & #132C3B Seed Color
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xfff5f6f2),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff132c3b),
        brightness: Brightness.light,
      ),
      textTheme: TextTheme(
        displayLarge: GoogleFonts.spaceGrotesk(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: 32 * -0.03,
        ),
        displayMedium: GoogleFonts.spaceGrotesk(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: 26 * -0.03,
        ),
        headlineLarge: GoogleFonts.spaceGrotesk(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: 22 * -0.03,
        ),
        headlineMedium: GoogleFonts.spaceGrotesk(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: 18 * -0.03,
        ),
        headlineSmall: GoogleFonts.spaceGrotesk(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: 16 * -0.03,
        ),
        bodyLarge: GoogleFonts.dmSans(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: textPrimary,
          height: 1.5,
        ),
        bodyMedium: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: textSecondary,
          height: 1.45,
        ),
        bodySmall: GoogleFonts.dmSans(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: textMuted,
        ),
        labelLarge: GoogleFonts.spaceGrotesk(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: 0.3,
        ),
        labelMedium: GoogleFonts.dmSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textSecondary,
        ),
        labelSmall: GoogleFonts.spaceGrotesk(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: textMuted,
          letterSpacing: 0.6,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: voidCanvas,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: textPrimary),
        titleTextStyle: GoogleFonts.spaceGrotesk(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xfff5f6f2),
        indicatorColor: const Color(0xff132c3b).withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xff132c3b),
            );
          }
          return GoogleFonts.dmSans(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: const Color(0xff475569),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: Color(0xff132c3b), size: 22);
          }
          return const IconThemeData(color: Color(0xff475569), size: 22);
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xff132c3b),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xffcbd5e1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xffe2e8f0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xff132c3b), width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: textInverse,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: GoogleFonts.spaceGrotesk(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brandPrimary,
          backgroundColor: voidCanvas,
          side: const BorderSide(color: brandPrimary, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: GoogleFonts.spaceGrotesk(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textPrimary,
        contentTextStyle: GoogleFonts.dmSans(color: textInverse, fontSize: 13),
      ),
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData get darkTheme => lightTheme;
}
