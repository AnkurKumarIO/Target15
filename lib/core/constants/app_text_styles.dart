import 'package:material_ui/material_ui.dart';

/// Standard typography tokens for the College Buddy design system.
abstract final class AppTextStyles {
  // Headings
  static const TextStyle displayLarge = TextStyle(
    fontFamily: 'Jakarta',
    fontSize: 32,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.5,
    height: 1.25,
  );

  static const TextStyle displayMedium = TextStyle(
    fontFamily: 'Jakarta',
    fontSize: 26,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.3,
    height: 1.3,
  );

  static const TextStyle titleLarge = TextStyle(
    fontFamily: 'Jakarta',
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    height: 1.35,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: 'Jakarta',
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -.45,
    height: 1.35,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: 'Jakarta',
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  static const TextStyle titleSmall = TextStyle(
    fontFamily: 'Jakarta',
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  // Body
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.normal,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.normal,
    height: 1.5,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.normal,
    height: 1.4,
  );

  // Labels & Buttons
  static const TextStyle labelLarge = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static const TextStyle labelMedium = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
  );

  static const TextStyle labelSmall = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
  );
}
