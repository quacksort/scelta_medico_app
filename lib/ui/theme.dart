import 'package:flutter/material.dart';

class AppTheme {
  // Primary UI brand palette (WCAG AA compliant contrast on white)
  static const Color primaryTeal = Color(0xFF0F766E);
  static const Color primaryLight = Color(0xFFCCFBF1);
  static const Color surfaceBg = Color(0xFFF8FAFC);

  // High-contrast, colorblind-safe map pin palette (all >= 5.0:1 with white)
  static const Color availableGreen = Color(0xFF15803D); // Individual clinic w/ slots
  static const Color availableBg = Color(0xFFDCFCE7);
  static const Color clusterIndigo = Color(0xFF312E81); // Cluster of multiple clinics
  static const Color clusterBg = Color(0xFFE0E7FF);
  static const Color selectedPin = Color(0xFFC2410C); // Selected pin (burnt orange)
  static const Color userLocationBlue = Color(0xFF1D4ED8); // Home / GPS dot

  static const Color lowAmber = Color(0xFF92400E); // >= 7.0:1 on white/amberBg
  static const Color lowBg = Color(0xFFFEF3C7);
  static const Color fullSlate = Color(0xFF475569); // >= 7.5:1 with white
  static const Color fullBg = Color(0xFFE2E8F0);
  static const Color plsBlue = Color(0xFF1D4ED8);
  static const Color plsBg = Color(0xFFDBEAFE);

  // Accessible neutral text colors (WCAG AA >= 4.5:1 on white)
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF526071);

  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryTeal,
      brightness: Brightness.light,
      surface: surfaceBg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surfaceBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: const BorderSide(color: Color(0xFF94A3B8)),
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF94A3B8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF94A3B8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryTeal, width: 2.0),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}
