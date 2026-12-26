import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';
import 'logo_reveal.dart';

class CampusBanner extends StatelessWidget {
  const CampusBanner({super.key, required this.child, this.facade = false});
  final Widget child;
  final bool facade;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [
                        Color(0xFF242426),
                        Color(0xFF222021),
                        Color(0xFF50402B)
                      ]
                    : const [
                        AppColors.primary,
                        Color(0xff25201D),
                        Color(0xff594327)
                      ])),
        child: Stack(children: [
          Positioned.fill(
              child: CustomPaint(painter: _BannerPattern(dark, facade))),
          if (facade)
            const Positioned.fill(
                child: Align(
                    alignment: Alignment(1.65, 1),
                    child: FractionallySizedBox(
                        widthFactor: .62,
                        child: FittedBox(child: CampusFacade())))),
          Padding(
              padding: const EdgeInsets.all(16),
              child: DefaultTextStyle(
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                  child: child))
        ]));
  }
}

class _BannerPattern extends CustomPainter {
  const _BannerPattern(this.dark, this.facade);
  final bool dark, facade;

  @override
  void paint(Canvas canvas, Size size) {
    final color = dark ? AppColors.gold : AppColors.heritageGold;
    final dots = Paint()..color = color.withValues(alpha: dark ? .14 : .17);
    for (double x = size.width - 10; x > size.width * .44; x -= 18) {
      for (double y = 10; y < size.height; y += 18) {
        canvas.drawCircle(Offset(x, y), .9, dots);
      }
    }
    if (!facade) return;
    final rings = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = color.withValues(alpha: dark ? .20 : .26);
    final center = Offset(size.width * .84, size.height * .67);
    for (final scale in [.20, .25, .30]) {
      canvas.drawCircle(center, size.width * scale, rings);
    }
  }

  @override
  bool shouldRepaint(_BannerPattern old) =>
      old.dark != dark || old.facade != facade;
}

class CampusTabs extends StatelessWidget implements PreferredSizeWidget {
  const CampusTabs(
      {super.key,
      this.controller,
      required this.tabs,
      this.scrollable = false,
      this.inset = 16});
  final TabController? controller;
  final bool scrollable;
  final double inset;
  @override
  Size get preferredSize => const Size.fromHeight(60);
  final List<Widget> tabs;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final needsScroll = scrollable ||
        MediaQuery.sizeOf(context).width - 2 * inset - 8 <
            tabs.length * MediaQuery.textScalerOf(context).scale(13) * 6.4;
    return ContentWidth.dashboard(
        child: Container(
            margin: EdgeInsets.symmetric(horizontal: inset, vertical: 8),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: dark ? AppColors.surfaceDark : const Color(0xffEFEAE1),
                borderRadius: BorderRadius.circular(13)),
            child: TabBar(
                controller: controller,
                isScrollable: needsScroll,
                tabAlignment:
                    needsScroll ? TabAlignment.start : TabAlignment.fill,
                dividerHeight: 0,
                labelPadding:
                    EdgeInsets.symmetric(horizontal: needsScroll ? 14 : 4),
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: dark ? AppColors.selectedDark : Colors.white),
                labelStyle:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                labelColor: dark ? AppColors.gold : AppColors.primary,
                unselectedLabelColor: AppColors.adaptiveTextSecondary(
                    Theme.of(context).brightness),
                tabs: [
                  for (final tab in tabs)
                    Tab(
                        height: 36,
                        child: FittedBox(fit: BoxFit.scaleDown, child: tab))
                ])));
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Text(title,
      style: AppTextStyles.sectionTitle
          .copyWith(color: Theme.of(context).colorScheme.onSurface));
}

/// Section heading shared by campus feeds, account screens and role dashboards.
class CampusHeader extends StatelessWidget {
  const CampusHeader(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      this.onTap,
      this.margin = EdgeInsets.zero,
      this.action});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry margin;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentInk(brightness);
    final content = Row(children: [
      Icon(icon, color: accent, size: 23),
      const SizedBox(width: 12),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(title),
        const SizedBox(height: 4),
        Text(subtitle,
            style: AppTextStyles.bodySmall.copyWith(
                fontSize: 13,
                height: 1.4,
                color: AppColors.adaptiveTextSecondary(brightness))),
      ])),
      if (action != null) ...[
        const SizedBox(width: 8),
        IconTheme(data: IconThemeData(color: accent), child: action!)
      ] else if (onTap != null)
        Icon(Icons.chevron_right, color: accent)
    ]);
    return Padding(
        padding: margin,
        child: onTap == null
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: content)
            : Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: onTap,
                    child: Padding(
                        padding: AppSpacing.paddingMd, child: content))));
  }
}

class AdoptionSummary extends StatelessWidget {
  const AdoptionSummary(
      {super.key,
      required this.title,
      required this.total,
      required this.joined,
      required this.rate,
      required this.pending});
  final String title;
  final int total, joined, pending;
  final double rate;
  @override
  Widget build(BuildContext context) {
    return CampusBanner(
        child: Column(children: [
      Row(children: [
        Expanded(child: Text(title, style: AppTextStyles.titleMedium)),
        AppSpacing.gapW8,
        Text(total == 0 ? '—' : '${rate.toStringAsFixed(1)}%',
            style: AppTextStyles.titleLarge.copyWith(
                color: AppColors.bannerGold(Theme.of(context).brightness)))
      ]),
      AppSpacing.gapH16,
      LinearProgressIndicator(
          value: total == 0 ? 0 : rate.clamp(0, 100) / 100,
          minHeight: 7,
          color: AppColors.bannerGold(Theme.of(context).brightness),
          backgroundColor: Colors.white24,
          borderRadius: BorderRadius.circular(8)),
      AppSpacing.gapH16,
      Row(children: [
        for (final item in [
          ('Joined', joined),
          ('Pending', pending),
          ('Total', total)
        ])
          Expanded(
              child: Column(children: [
            Text('${item.$2}', style: AppTextStyles.titleLarge),
            Text(item.$1,
                style: TextStyle(
                    color:
                        AppColors.bannerSecondary(Theme.of(context).brightness),
                    fontSize: 12))
          ]))
      ])
    ]));
  }
}
