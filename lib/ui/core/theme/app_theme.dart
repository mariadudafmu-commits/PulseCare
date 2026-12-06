import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ai_insight.dart';

class AppTheme {
  const AppTheme._();

  // Light Purple / Soft Lavender Palette
  static const Color primary = Color(0xFF8B6CE8);
  static const Color primaryLight = Color(0xFFA78BFA);
  static const Color primaryDeep = Color(0xFF5B3CC4);
  static const Color primarySoft = Color(0xFFEDE4FF);
  static const Color primarySoftAlt = Color(0xFFF5F0FF);
  static const Color primaryBorder = Color(0xFFD8C6FF);
  static const Color background = Color(0xFFF6F1FF);
  static const Color surface = Color(0xFFFCFAFF);
  static const Color ink = Color(0xFF281845);
  static const Color mutedInk = Color(0xFF675685);

  static const Color sleepSeries = Color(0xFF8B6CE8);
  static const Color stressSeries = Color(0xFFEF4444);
  static const Color anxietySeries = Color(0xFFF59E0B);

  // Semantic Risk Colors
  static const Color lowRisk = Color(0xFF10B981);
  static const Color lowRiskBg = Color(0xFFD1FAE5);
  static const Color lowRiskFg = Color(0xFF065F46);

  static const Color moderateRisk = Color(0xFFF59E0B);
  static const Color moderateRiskBg = Color(0xFFFEF3C7);
  static const Color moderateRiskFg = Color(0xFF92400E);

  static const Color highRisk = Color(0xFFEF4444);
  static const Color highRiskBg = Color(0xFFFEE2E2);
  static const Color highRiskFg = Color(0xFF991B1B);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFA285F5), Color(0xFF7C5CE6)],
  );

  static Color riskColor(RiskLevel level) {
    switch (level) {
      case RiskLevel.low:
        return lowRisk;
      case RiskLevel.moderate:
        return moderateRisk;
      case RiskLevel.high:
        return highRisk;
    }
  }

  static Color riskBg(RiskLevel level) {
    switch (level) {
      case RiskLevel.low:
        return lowRiskBg;
      case RiskLevel.moderate:
        return moderateRiskBg;
      case RiskLevel.high:
        return highRiskBg;
    }
  }

  static Color riskFg(RiskLevel level) {
    switch (level) {
      case RiskLevel.low:
        return lowRiskFg;
      case RiskLevel.moderate:
        return moderateRiskFg;
      case RiskLevel.high:
        return highRiskFg;
    }
  }

  static Color stressBadgeBg(int stress) {
    if (stress <= 3) return lowRiskBg;
    if (stress <= 6) return moderateRiskBg;
    return highRiskBg;
  }

  static Color stressBadgeFg(int stress) {
    if (stress <= 3) return lowRiskFg;
    if (stress <= 6) return moderateRiskFg;
    return highRiskFg;
  }

  static String stressBadgeLabel(int stress) {
    if (stress <= 3) return 'Baixo';
    if (stress <= 6) return 'Moderado';
    return 'Elevado';
  }

  static Color anxietyBadgeBg(int anxiety) {
    if (anxiety <= 3) return lowRiskBg;
    if (anxiety <= 6) return moderateRiskBg;
    return highRiskBg;
  }

  static Color anxietyBadgeFg(int anxiety) {
    if (anxiety <= 3) return lowRiskFg;
    if (anxiety <= 6) return moderateRiskFg;
    return highRiskFg;
  }

  static String anxietyBadgeLabel(int anxiety) {
    if (anxiety <= 3) return 'Calmo';
    if (anxiety <= 6) return 'Moderada';
    return 'Elevada';
  }

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: const Color(0xFFB99CFF),
        surface: surface,
      ),
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFFAF7FF),
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFFF3ECFF),
        indicatorColor: const Color(0xFFE0D1FF),
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? primaryDeep
                : mutedInk,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? primaryDeep
                : mutedInk,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE6DAFF)),
        ),
        margin: EdgeInsets.zero,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: const Color(0xFFE5D9FF),
        thumbColor: primaryDeep,
        overlayColor: primary.withValues(alpha: 0.16),
        trackHeight: 7,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: primarySoftAlt,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryDeep,
          side: const BorderSide(color: primaryBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
