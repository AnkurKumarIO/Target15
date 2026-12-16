import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/design_tokens.dart';
import '../../../../core/widgets/app_logo.dart';

class CampusWelcome extends StatelessWidget {
  const CampusWelcome(
      {super.key, required this.compact, required this.sceneHeight});

  final bool compact;
  final double sceneHeight;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final gold = logoGold(dark);
    final rule =
        Container(width: 32, height: 1, color: gold.withValues(alpha: .7));
    return Column(children: [
      SizedBox(height: compact ? 10 : 22),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        rule,
        Flexible(
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('VNIT NAGPUR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: gold,
                        fontSize: 11,
                        letterSpacing: 2.6,
                        fontWeight: FontWeight.w700)))),
        rule,
      ]),
      SizedBox(height: compact ? 5 : 10),
      Text('College Buddy',
          textAlign: TextAlign.center,
          style: AppTextStyles.displayLarge.copyWith(
              fontSize: compact ? 29 : 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2)),
      SizedBox(height: compact ? 4 : 8),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('Keep up with your classes and campus life.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.adaptiveTextSecondary(brightness),
                  fontSize: compact ? 13 : 14))),
      const SizedBox(height: 8),
      ExcludeSemantics(
          child: SizedBox(
              height: sceneHeight,
              width: double.infinity,
              child: CustomPaint(
                painter: _CampusLandscape(dark),
                child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.only(
                          bottom: (dark ? 9 : 25) * sceneHeight / 193),
                      child: AppLogo(
                          width: (dark ? 252 : 216) * sceneHeight / 193),
                    )),
              ))),
      SizedBox(height: compact ? 3 : 10),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, feature) in _features.indexed) ...[
                if (index > 0)
                  Container(
                      width: 1,
                      height: 42,
                      color: AppColors.adaptiveBorder(brightness)),
                Expanded(
                    child: Column(children: [
                  Icon(feature.$1, color: gold, size: compact ? 21 : 25),
                  SizedBox(height: compact ? 4 : 8),
                  Text(feature.$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -.2)),
                ])),
              ],
            ],
          )),
      SizedBox(height: compact ? 15 : 26),
    ]);
  }

  static const _features = [
    (Icons.school_outlined, 'Academics'),
    (Icons.campaign_outlined, 'Campus feed'),
    (Icons.groups_outlined, 'Clubs'),
    (Icons.event_available_outlined, 'Attendance'),
  ];
}

/// Landscape in a 372 × 193 viewport. The brand artwork stays a separate asset.
class _CampusLandscape extends CustomPainter {
  const _CampusLandscape(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    // Keep the sun and building proportional on short, wide displays.
    final factor = size.height / 193;
    final extra = (size.width / factor - 372) / 2;
    canvas.save();
    canvas.scale(factor);
    canvas.translate(extra, 0);
    final gold = dark ? AppColors.gold : AppColors.antiqueGold;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1
      ..color = gold.withValues(alpha: .45);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-extra, 0, 372 + extra, 169));
    const sun = Offset(186, 111);
    canvas.drawCircle(sun, 92, Paint()..color = gold.withValues(alpha: .14));
    canvas.drawCircle(sun, 103, line);
    canvas.drawPath(
        Path()
          ..moveTo(-extra, 133)
          ..quadraticBezierTo(70, 79, 155, 146)
          ..quadraticBezierTo(235, 155, 372 + extra, 94)
          ..lineTo(372 + extra, 169)
          ..lineTo(-extra, 169)
          ..close(),
        Paint()
          ..color = dark ? const Color(0xff393125) : const Color(0xfff1dfbc));
    final tree = dark ? const Color(0xffab8744) : const Color(0xffae8845);
    for (final (x, scale) in [
      (9.0 - extra * .68, 1.17),
      (51.0, .75),
      (331.0, 1.02),
      (365.0 + extra * .74, .76)
    ]) {
      canvas.save();
      canvas.translate(x, 168);
      canvas.scale(scale);
      canvas.drawPath(
          Path()
            ..moveTo(-2, 0)
            ..lineTo(-2, -28)
            ..lineTo(-13, -40)
            ..lineTo(-12, -43)
            ..lineTo(-1, -34)
            ..lineTo(0, -56)
            ..lineTo(2, -56)
            ..lineTo(3, -32)
            ..lineTo(14, -44)
            ..lineTo(15, -40)
            ..lineTo(3, -25)
            ..lineTo(2, 0)
            ..close(),
          Paint()..color = tree);
      canvas.drawPath(
          Path()
            ..moveTo(-21, -42)
            ..quadraticBezierTo(-34, -53, -20, -63)
            ..quadraticBezierTo(-23, -80, -8, -81)
            ..quadraticBezierTo(-2, -98, 11, -82)
            ..quadraticBezierTo(24, -82, 22, -65)
            ..quadraticBezierTo(38, -47, 18, -40)
            ..quadraticBezierTo(10, -34, 0, -40)
            ..quadraticBezierTo(-11, -33, -21, -42),
          Paint()..color = tree.withValues(alpha: .43));
      canvas.restore();
    }
    canvas.restore();
    canvas.drawPath(
        Path()
          ..moveTo(-extra, 169)
          ..lineTo(372 + extra, 169)
          ..moveTo(12 - extra, 174)
          ..lineTo(133, 174)
          ..moveTo(221, 174)
          ..lineTo(363 + extra, 174)
          ..moveTo(79, 181)
          ..lineTo(252, 181)
          ..moveTo(142, 186)
          ..lineTo(207, 186),
        line);
    line
      ..color = gold
      ..strokeWidth = 1.4;
    for (final (x, y, scale) in [
      (56.0, 47.0, 1.0),
      (34.0, 65.0, .75),
      (262.0, 36.0, .75)
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(scale);
      canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(6, -1, 10, 4)
            ..quadraticBezierTo(14, -4, 20, -4),
          line);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CampusLandscape oldDelegate) => oldDelegate.dark != dark;
}
