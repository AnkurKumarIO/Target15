import 'package:flutter/material.dart';

/// Adaptive color palette for College Buddy light and dark themes.
abstract final class AppColors {
  // Legacy dark-mode palette constants (kept for backwards compatibility)
  static const Color background = Color(0xFF0A0A0A);
  static const Color surface = Color(0xFF141414);
  static const Color card = Color(0xFF1A1A1A);
  static const Color border = Color(0xFF2A2A2A);
  static const Color white = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA0A0A0);
  static const Color textTertiary = Color(0xFF666666);
  static const Color accent = Color(0xFFFFFFFF);
  static const Color danger = Color(0xFFE05C5C);
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFF5EBE8C);
  static const Color warning = Color(0xFFD97706);

  // Brand & theme accent tokens
  static const Color primary = Color(0xFF0F172A);
  static const Color primaryLight = Color(0xFFFFFFFF);
  static const Color primaryDark = Color(0xFF020617);
  static const Color secondary = Color(0xFF475569);
  static const Color secondaryLight = Color(0xFFE0E0E0);

  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFE05C5C);
  static const Color info = Color(0xFF2563EB);
  static const Color infoLight = Color(0xFF8AB4FF);
  static const Color warningLight = Color(0xFFD4A017);

  // Light Mode Surfaces & Text
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textSecondaryLight = Color(0xFF475569);
  static const Color textMutedLight = Color(0xFF64748B);

  // Dark Mode Surfaces & Text
  static const Color backgroundDark = Color(0xFF0A0A0A);
  static const Color surfaceDark = Color(0xFF141414);
  static const Color surfaceElevatedDark = Color(0xFF1A1A1A);
  static const Color surfaceVariantDark = Color(0xFF1A1A1A);
  static const Color borderDark = Color(0xFF2A2A2A);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xFFA0A0A0);
  static const Color textMutedDark = Color(0xFF666666);

  static Color adaptivePrimary(Brightness brightness) =>
      brightness == Brightness.dark ? primaryLight : primary;

  static Color adaptiveOnPrimary(Brightness brightness) =>
      brightness == Brightness.dark ? backgroundDark : Colors.white;

  static Color adaptiveBackground(Brightness brightness) =>
      brightness == Brightness.dark ? backgroundDark : backgroundLight;

  static Color adaptiveSurface(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceDark : surfaceLight;

  static Color adaptiveCard(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceElevatedDark : surfaceLight;

  static Color adaptiveSurfaceVariant(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceVariantDark : surfaceVariantLight;

  static Color adaptiveBorder(Brightness brightness) =>
      brightness == Brightness.dark ? borderDark : borderLight;

  static Color adaptiveTextPrimary(Brightness brightness) =>
      brightness == Brightness.dark ? textPrimaryDark : textPrimaryLight;

  static Color adaptiveTextSecondary(Brightness brightness) =>
      brightness == Brightness.dark ? textSecondaryDark : textSecondaryLight;

  static Color adaptiveTextMuted(Brightness brightness) =>
      brightness == Brightness.dark ? textMutedDark : textMutedLight;

  static Color adaptiveInfo(Brightness brightness) =>
      brightness == Brightness.dark ? infoLight : info;

  static Color adaptiveSuccess(Brightness brightness) =>
      brightness == Brightness.dark ? successLight : success;

  static Color adaptiveWarning(Brightness brightness) =>
      brightness == Brightness.dark ? warningLight : warning;

  static Color adaptiveDanger(Brightness brightness) =>
      brightness == Brightness.dark ? errorLight : error;
}
