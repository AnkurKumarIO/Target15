import 'package:flutter/material.dart';

/// App color tokens shared across all features.
/// Light and dark variations adhere to Material 3 principles.
abstract final class AppColors {
  // Brand colors
  static const Color primary = Color(0xFF1E3A8A); // Deep Campus Navy
  static const Color primaryLight = Color(0xFF60A5FA); // Brighter blue for dark mode
  static const Color primaryDark = Color(0xFF172554);
  static const Color secondary = Color(0xFFD97706); // Warm Amber
  static const Color secondaryLight = Color(0xFFFBBF24);

  // Status & Feedback
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFF4ADE80);
  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFF87171);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFBBF24);
  static const Color info = Color(0xFF0284C7);
  static const Color infoLight = Color(0xFF38BDF8);

  // Light Mode Surfaces & Text
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textSecondaryLight = Color(0xFF64748B);
  static const Color textMutedLight = Color(0xFF94A3B8);

  // Dark Mode Surfaces & Text  –  layered for depth
  static const Color backgroundDark = Color(0xFF0C1222); // Deepest layer
  static const Color surfaceDark = Color(0xFF141C2E); // Cards, sheets
  static const Color surfaceElevatedDark = Color(0xFF1A2540); // Dialogs, menus
  static const Color surfaceVariantDark = Color(0xFF1F2D47); // Hover / subtle highlight
  static const Color borderDark = Color(0xFF2A3A56); // Slightly more visible border
  static const Color textPrimaryDark = Color(0xFFF1F5F9);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  static const Color textMutedDark = Color(0xFF64748B);

  /// Returns the appropriate accent primary for the given brightness.
  static Color adaptivePrimary(Brightness brightness) =>
      brightness == Brightness.dark ? primaryLight : primary;
}
