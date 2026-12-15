import '../constants/app_colors.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'app_logo.dart';
import 'acm_credit.dart';

/// Show the launch screen until both animation and initialization finish.
class LogoIntro extends StatefulWidget {
  const LogoIntro({super.key, required this.child, this.destination});
  final Widget? destination;
  final Widget child;

  static Animation<double> of(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const AlwaysStoppedAnimation(1);
    }
    return context
            .dependOnInheritedWidgetOfExactType<_IntroClock>()
            ?.progress ??
        const AlwaysStoppedAnimation(1);
  }

  @override
  State<LogoIntro> createState() => _LogoIntroState();
}

class _LogoIntroState extends State<LogoIntro>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(() {});
    })
    ..forward();

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_progress.isCompleted && widget.destination != null) {
      return widget.destination!;
    }
    return _IntroClock(progress: _progress, child: widget.child);
  }
}

class _IntroClock extends InheritedWidget {
  const _IntroClock({required this.progress, required super.child});
  final Animation<double> progress;
  @override
  bool updateShouldNotify(_IntroClock oldWidget) =>
      oldWidget.progress != progress;
}

double _phase(double t, double start, double end) => Curves.easeInOutCubic
    .transform(((t - start) / (end - start)).clamp(0.0, 1.0));

class LogoLaunchScreen extends StatelessWidget {
  const LogoLaunchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final progress = LogoIntro.of(context);
    final gold = dark ? AppColors.gold : AppColors.antiqueGold;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -.16),
            radius: .96,
            colors: dark
                ? const [
                    Color(0xFF30291F),
                    Color(0xFF171619),
                    Color(0xFF0E0E10)
                  ]
                : const [
                    Color(0xfffffdf6),
                    Color(0xfffcfbf8),
                    Color(0xfff5f3ee)
                  ],
          ),
        ),
        child: SafeArea(
            child: Column(children: [
          const SizedBox(height: 24),
          Expanded(
              child: Center(
            child: Semantics(
              label: 'Loading College Buddy',
              child: ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 376,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox.square(
                        dimension: 314,
                        child: Stack(alignment: Alignment.center, children: [
                          const ArchitecturalLogo(width: 240),
                          Positioned.fill(
                            child: AnimatedBuilder(
                              animation: progress,
                              builder: (context, child) => Opacity(
                                opacity: _phase(progress.value, .90, 1),
                                child: child,
                              ),
                              child: MediaQuery.disableAnimationsOf(context)
                                  ? CircularProgressIndicator(
                                      value: 1, strokeWidth: 2, color: gold)
                                  : _Orbit(gold),
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 30),
                      AnimatedBuilder(
                        animation: progress,
                        builder: (context, child) {
                          final t = _phase(progress.value, .70, .93);
                          return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                  offset: Offset(0, 12 * (1 - t)),
                                  child: child));
                        },
                        child: Text('College Buddy',
                            style: TextStyle(
                              fontSize: 35,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.1,
                              color: dark ? Colors.white : AppColors.primary,
                            )),
                      ),
                      const SizedBox(height: 10),
                      AnimatedBuilder(
                        animation: progress,
                        builder: (context, child) => Opacity(
                            opacity: _phase(progress.value, .80, 1),
                            child: child),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final side in [-1, 1]) ...[
                            if (side == 1)
                              Text('  VNIT NAGPUR  ',
                                  style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 3.2,
                                      fontWeight: FontWeight.w600,
                                      color: logoGold(dark))),
                            Container(
                                width: 28,
                                height: 1,
                                color: gold.withValues(alpha: .64)),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 28),
                    ]),
                  ),
                ),
              ),
            ),
          )),
          AnimatedBuilder(
            animation: progress,
            builder: (context, child) => Opacity(
              opacity: _phase(progress.value, .74, .91),
              child: child,
            ),
            child: const FittedBox(
                fit: BoxFit.scaleDown, child: AcmCredit(stacked: true)),
          ),
          const SizedBox(height: 28),
        ])),
      ),
    );
  }
}

/// Reveal the supplied artwork from the plinth upwards, with a narrow glint
/// along the leading edge. The original pixels are fully visible at rest.
class ArchitecturalLogo extends StatelessWidget {
  const ArchitecturalLogo({super.key, required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    final progress = LogoIntro.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The dark asset has transparent margins around a 470 x 267 facade.
    final scale = width / (dark ? 470 : 560);
    return SizedBox(
      width: width,
      height: width * .63,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: progress,
          child: Image.asset(logoAsset(dark),
              fit: BoxFit.contain, excludeFromSemantics: true),
          builder: (context, image) {
            final t = progress.value;
            final fill = _phase(t, .45, .735);
            return Stack(clipBehavior: Clip.none, children: [
              if (t < .91)
                Positioned.fill(child: CustomPaint(painter: _Facade(t, dark))),
              Positioned(
                left: dark ? -38 * scale : 0,
                top: dark ? (width * .63 - 267 * scale) / 2 - 15 * scale : 0,
                width: 560 * scale,
                height: (dark ? 284 : 352) * scale,
                child: fill == 1
                    ? image!
                    : ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (r) => LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: const [Colors.white, Colors.transparent],
                          stops: [
                            (fill * 1.12 - .12).clamp(0, 1),
                            (fill * 1.12).clamp(0, 1)
                          ],
                        ).createShader(r),
                        child:
                            Opacity(opacity: fill == 0 ? 0 : 1, child: image),
                      ),
              ),
              if (t > .61 && t < .87)
                Positioned.fill(
                    child: CustomPaint(painter: _StatueLight(t, dark))),
            ]);
          },
        ),
      ),
    );
  }
}

class _Facade extends CustomPainter {
  _Facade(this.t, this.dark, {this.outlineColor});
  final Color? outlineColor;
  bool get staticOutline => outlineColor != null;
  final double t;
  final bool dark;

  @override
  void paint(Canvas c, Size size) {
    final fill = staticOutline ? 0.0 : _phase(t, .45, .735);
    if (fill > 0) {
      c.clipRect(Rect.fromLTRB(
          -size.width * .2,
          -size.height * .3,
          size.width * 1.2,
          size.height * (1 - (fill * 1.12 - .12).clamp(0.0, 1.0))));
    }
    // Coordinates measured on the two original logos at 560 px wide.
    final s = size.width / (dark ? 470 : 560);
    c.translate(size.width / 2, size.height / 2);
    c.scale(s);
    c.translate(0, dark ? -147 : -176);
    final gold = outlineColor ?? logoGold(dark);
    final base = dark ? 274.0 : 347.0;
    final edge = dark ? 231.0 : 275.0;
    final roof = dark ? 151.0 : 181.0;
    final ledge = dark ? 130.0 : 155.0;
    final wing = dark ? 100.0 : 126.0;
    final tower = dark ? 35.0 : 42.0;
    final top = dark ? 30.0 : 20.0;
    final porch = dark ? 207.0 : 254.0;
    final ink = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final fade = 1 - _phase(t, .55, .76);

    void line(List<Offset> points, double start, double end,
        {double weight = 3, double alpha = 1, bool spark = false}) {
      final p = _phase(t, start, end);
      if (p == 0 || alpha * fade == 0) return;
      final path = Path()..addPolygon(points, false);
      final metric = path.computeMetrics().first;
      final len = metric.length * p;
      ink
        ..strokeWidth = weight
        ..color = gold.withValues(alpha: alpha * fade);
      c.drawPath(metric.extractPath(0, len), ink);
      if (spark && p < 1) {
        final tip = metric.getTangentForOffset(len)!.position;
        c.drawCircle(
            tip,
            9,
            Paint()
              ..color = gold.withValues(alpha: .6)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
        c.drawCircle(tip, 3.4, Paint()..color = dark ? Colors.white : gold);
      }
    }

    final guides = .36 * (1 - _phase(t, .39, .58));
    line([Offset(0, base + 24), Offset(0, top - 48)], 0, .30,
        weight: 1.2, alpha: guides);
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.scale(side, 1);
      line([Offset(0, base), Offset(edge + 38, base)], 0, .22,
          weight: 1.4, alpha: guides);
      line([Offset(0, roof), Offset(edge + 28, roof)], .09, .34,
          weight: 1.2, alpha: guides);
      for (final x in [tower, wing, edge - 6]) {
        line([
          Offset(x, base + 18),
          Offset(x, x == tower ? top - 29 : ledge - 18)
        ], .08, .36, weight: 1.2, alpha: guides);
      }
      line([Offset(0, base), Offset(edge, base)], 0, .21,
          weight: 5, spark: true);
      line([Offset(0, base - 9), Offset(edge - 4, base - 9)], .06, .26,
          weight: 2.4);
      line([
        Offset(tower, base - 10),
        Offset(tower, top + 7),
        Offset(0, top + 7)
      ], .065, .415, weight: 4, spark: true);
      line([
        Offset(tower + 20, base - 10),
        Offset(tower + 20, top + 18),
        Offset(tower, top + 18)
      ], .13, .405);
      line([Offset(0, top), Offset(tower, top)], .324, .42, weight: 4);
      line([Offset(0, top - 12), Offset(tower * .63, top - 12)], .38, .478,
          weight: 6, spark: true);
      line([
        Offset(edge - 6, base - 10),
        Offset(edge - 6, roof),
        Offset(wing, roof),
        Offset(wing, ledge),
        Offset(tower + 20, ledge)
      ], .15, .46, weight: 4, spark: true);
      line([
        Offset(wing, base - 12),
        Offset(wing, ledge + 6),
        Offset(tower + 20, ledge + 6)
      ], .14, .41);
      line([Offset(edge, roof + 8), Offset(wing, roof + 8)], .28, .44);
      line([
        Offset(edge - 18, base - 12),
        Offset(edge - 18, roof + 9)
      ], .25, .435, weight: 2);
      // Two floors of ribbon windows, drawn out from the central bay.
      final dx = (edge - 22 - wing) / 3;
      for (var i = 0; i < 3; i++) {
        final x = wing + 8 + i * dx;
        for (var floor = 0; floor < 2; floor++) {
          final y = roof + 14 + floor * (base - roof - 24) / 2;
          final rect = Rect.fromLTWH(x, y, dx - 10, (base - roof - 36) / 2 - 5);
          line([
            rect.bottomLeft,
            rect.topLeft,
            rect.topRight,
            rect.bottomRight,
            rect.bottomLeft
          ], .26 + i * .025 + floor * .03, .47 + i * .027 + floor * .03,
              weight: 1.8, alpha: .85);
        }
      }
      line([
        Offset(tower - 10, porch - 14),
        Offset(tower - 10, top + 14),
        Offset(0, top + 14)
      ], .2, .49, weight: 2);
      for (var i = 1; i < 4; i++) {
        final y = top + 14 + i * (porch - top - 22) / 4;
        line([Offset(0, y), Offset(tower - 10, y)], .30, .49,
            weight: 1.6, alpha: .78);
      }
      line([Offset(17, porch), Offset(tower + 36, porch)], .32, .485,
          weight: 5);
      line(
          [Offset(tower + 12, base - 10), Offset(tower + 12, porch)], .32, .50);
      line([
        Offset(0, base - 13),
        Offset(26, base - 13),
        Offset(26, base - 24),
        Offset(20, base - 24),
        Offset(20, base - 34),
        Offset(0, base - 34)
      ], .29, .475);
      c.restore();
    }
    line([Offset(0, top + 14), Offset(0, porch - 74)], .28, .49, weight: 2);
    // Outline of the monument.
    final head = dark ? 147.0 : 176.0;
    final h = base - 34 - head;
    for (final d in [-1.0, 1.0]) {
      Offset at(double x, double y) => Offset(x * d, head + y * h);
      line([
        at(13, 1),
        at(11, .60),
        at(18, .54),
        at(15, .24),
        at(6, .16),
        at(6, .05),
        at(0, 0)
      ], .36, .56, weight: 2.6);
    }
  }

  @override
  bool shouldRepaint(_Facade old) =>
      outlineColor != old.outlineColor || t != old.t || dark != old.dark;
}

class _StatueLight extends CustomPainter {
  _StatueLight(this.t, this.dark);
  final double t;
  final bool dark;
  @override
  void paint(Canvas c, Size size) {
    final p = _phase(t, .61, .87);
    final a = math.sin(math.pi * p);
    final center = Offset(size.width * .5, size.height * (.84 - .35 * p));
    final radius = size.width * .15;
    final color = dark ? const Color(0xFFEAC77F) : const Color(0xffffdf91);
    c.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [
            color.withValues(alpha: .73 * a),
            color.withValues(alpha: .25 * a),
            color.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: center, radius: radius)));
    final ray =
        Rect.fromCenter(center: center, width: radius * 2.2, height: 1.5);
    c.drawRect(
        ray,
        Paint()
          ..shader = LinearGradient(colors: [
            color.withValues(alpha: 0),
            Colors.white.withValues(alpha: a),
            color.withValues(alpha: 0),
          ]).createShader(ray));
  }

  @override
  bool shouldRepaint(_StatueLight old) => old.t != t || old.dark != dark;
}

class _Orbit extends StatefulWidget {
  const _Orbit(this.gold);
  final Color gold;
  @override
  State<_Orbit> createState() => _OrbitState();
}

class _OrbitState extends State<_Orbit> with SingleTickerProviderStateMixin {
  late final _turns = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();
  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
      turns: _turns,
      child: RepaintBoundary(child: CustomPaint(painter: _Trail(widget.gold))));
}

class _Trail extends CustomPainter {
  const _Trail(this.gold);
  final Color gold;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const sweep = math.pi * .72;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = gold.withValues(alpha: .17);
    canvas.drawOval(rect, ink);
    ink
      ..color = gold
      ..strokeWidth = 2.4
      ..shader = SweepGradient(
          endAngle: sweep,
          colors: [gold.withValues(alpha: 0), gold]).createShader(rect);
    canvas.drawArc(rect, 0, sweep, false, ink);
    final tip = center + Offset.fromDirection(sweep, radius);
    canvas.drawCircle(
        tip,
        6,
        Paint()
          ..color = gold.withValues(alpha: .65)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(tip, 3.5, Paint()..color = gold);
  }

  @override
  bool shouldRepaint(_Trail oldDelegate) => gold != oldDelegate.gold;
}

/// Static outline from the launch artwork.
class CampusFacade extends StatelessWidget {
  const CampusFacade({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: const Size(232, 146),
      painter: _Facade(.55, true,
          outlineColor: AppColors.bannerGold(Theme.of(context).brightness)));
}
