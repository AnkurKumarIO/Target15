import 'package:material_ui/material_ui.dart';

/// Adaptive color palette for College Buddy light and dark themes.
abstract final class AppColors {
  // Legacy dark-mode palette constants (kept for backwards compatibility)
  static const Color background = backgroundDark;
  static const Color surface = surfaceDark;
  static const Color card = surfaceElevatedDark;
  static const Color border = borderDark;
  static const Color white = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = textSecondaryDark;
  static const Color textTertiary = textMutedDark;
  static const Color accent = Color(0xFFFFFFFF);
  static const Color danger = Color(0xFFE05C5C);
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFF5EBE8C);
  static const Color warning = Color(0xFFD97706);

  // Antique gold matches the light logo. Use bronze for text on ivory
  // and the brighter gold for details on charcoal surfaces.
  static const antiqueGold = Color(0xFFA18142);
  static const champagne = Color(0xFFF3EAD6);
  static const gold = Color(0xFFD6B36A);
  static const bronze = Color(0xFF79591F);
  static const Color primary = Color(0xFF171415);
  static const Color primaryLight = gold;
  static const Color primaryDark = backgroundDark;
  static const selectedDark = Color(0xFF383329);
  static const heritageGold = Color(0xFFECC476);

  static Color bannerGold(Brightness brightness) =>
      brightness == Brightness.dark ? gold : heritageGold;

  static const Color secondary = Color(0xFF625D55);
  static const Color secondaryLight = Color(0xFFE0E0E0);

  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFE05C5C);
  static const Color info = Color(0xFF805E23);
  static const Color infoLight = Color(0xFF8AB4FF);
  static const Color warningLight = Color(0xFFD4A017);

  // Light Mode Surfaces & Text
  static const Color backgroundLight = Color(0xFFFAF9F6);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFF6F2EA);
  static const Color borderLight = Color(0xFFE6DFD2);
  static const Color textPrimaryLight = primary;
  static const Color textSecondaryLight = secondary;
  static const Color textMutedLight = Color(0xFF746E65);

  // Dark Mode Surfaces & Text
  static const Color backgroundDark = Color(0xFF0E0E10);
  static const Color surfaceDark = Color(0xFF19191C);
  static const Color surfaceElevatedDark = surfaceDark;
  static const Color surfaceVariantDark = Color(0xFF242428);
  static const Color borderDark = Color(0xFF303034);
  static const Color textPrimaryDark = Color(0xFFF5F5F5);
  static const Color textSecondaryDark = Color(0xFFBAB9BE);
  static const Color textMutedDark = Color(0xFFA3A2A8);

  static Color navigationHighlight(Brightness brightness) =>
      brightness == Brightness.dark ? gold.withValues(alpha: .14) : champagne;

  static Color accentInk(Brightness brightness) =>
      brightness == Brightness.dark ? gold : bronze;

  static Color bannerSecondary(Brightness brightness) =>
      brightness == Brightness.dark ? const Color(0xFFE8DFCF) : champagne;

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
