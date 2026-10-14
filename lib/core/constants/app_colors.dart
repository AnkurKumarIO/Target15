import 'package:flutter/material.dart';

/// Legacy dark-mode palette matching the original campus dashboard style.
abstract final class AppColors {
  // Core palette from the original theme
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
  static const Color success = Color(0xFF5EBE8C);
  static const Color successLight = Color(0xFF8AD0A3);
  static const Color warning = Color(0xFFD4A017);

  // Compatibility aliases used by the shared app theme
  static const Color primary = Color(0xFFFFFFFF);
  static const Color primaryLight = Color(0xFFFFFFFF);
  static const Color primaryDark = Color(0xFFE6E6E6);
  static const Color secondary = Color(0xFFBDBDBD);
  static const Color secondaryLight = Color(0xFFE0E0E0);

  static const Color error = Color(0xFFE05C5C);
  static const Color errorLight = Color(0xFFE05C5C);
  static const Color info = Color(0xFF8AB4FF);
  static const Color infoLight = Color(0xFF8AB4FF);
  static const Color warningLight = Color(0xFFD4A017);

  static const Color backgroundLight = Color(0xFF0A0A0A);
  static const Color surfaceLight = Color(0xFF141414);
  static const Color surfaceVariantLight = Color(0xFF1A1A1A);
  static const Color borderLight = Color(0xFF2A2A2A);
  static const Color textPrimaryLight = Color(0xFFFFFFFF);
  static const Color textSecondaryLight = Color(0xFFA0A0A0);
  static const Color textMutedLight = Color(0xFF666666);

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
}
