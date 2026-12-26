import 'package:material_ui/material_ui.dart';

/// Spacing and layout tokens adhering to an 8pt/4pt grid system.
abstract final class AppSpacing {
  // Raw spacing values
  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 40.0;
  static const double huge = 48.0;

  static const double buttonHeight = 48;
  static const double cardGap = 10;

  // Corner Radii
  static const double radiusXs = 4.0;
  static const double radiusSm = 8.0;
  static const double radiusMd = 14.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 24.0;
  static const double radiusFull = 999.0;

  // Reusable EdgeInsets
  static const EdgeInsets paddingXs = EdgeInsets.all(xs);
  static const EdgeInsets paddingSm = EdgeInsets.all(sm);
  static const EdgeInsets paddingMd = EdgeInsets.all(md);
  static const EdgeInsets paddingLg = EdgeInsets.all(lg);
  static const EdgeInsets paddingXl = EdgeInsets.all(xl);

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: md,
  );

  // Vertical Gaps
  static const Widget gapH4 = SizedBox(height: xxs);
  static const Widget gapH8 = SizedBox(height: xs);
  static const Widget gapH12 = SizedBox(height: sm);
  static const Widget gapH16 = SizedBox(height: md);
  static const Widget gapH20 = SizedBox(height: lg);
  static const Widget gapH24 = SizedBox(height: xl);
  static const Widget gapH32 = SizedBox(height: xxl);
  static const Widget gapH40 = SizedBox(height: xxxl);

  // Horizontal Gaps
  static const Widget gapW4 = SizedBox(width: xxs);
  static const Widget gapW8 = SizedBox(width: xs);
  static const Widget gapW12 = SizedBox(width: sm);
  static const Widget gapW16 = SizedBox(width: md);
  static const Widget gapW24 = SizedBox(width: xl);
}
