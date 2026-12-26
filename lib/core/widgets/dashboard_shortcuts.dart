import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';

/// A named section of shortcuts, with equal-width tiles and room for large text.
class DashboardShortcuts extends StatelessWidget {
  const DashboardShortcuts(
      {super.key, required this.title, required this.tiles});

  final String title;
  final List<DashboardShortcut> tiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
            header: true,
            child: Text(title,
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700))),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, bounds) {
          final width =
              bounds.maxWidth / MediaQuery.textScalerOf(context).scale(1);
          final columns = width >= 294
              ? 3
              : width >= 196
                  ? 2
                  : 1;
          return Column(children: [
            for (var i = 0; i < tiles.length; i += columns) ...[
              if (i > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    for (var j = 0; j < columns; j++) ...[
                      if (j > 0) const SizedBox(width: 8),
                      Expanded(
                          child: i + j < tiles.length
                              ? tiles[i + j]
                              : const SizedBox.shrink()),
                    ],
                  ])),
            ],
          ]);
        }),
      ]),
    );
  }
}

class DashboardShortcut extends StatelessWidget {
  const DashboardShortcut(
      {super.key,
      required this.label,
      required this.icon,
      required this.onTap,
      this.count = 0});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppColors.adaptivePrimary(theme.brightness);
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Semantics(
        button: true,
        child: Material(
          color: AppColors.adaptiveCard(theme.brightness),
          shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                  color: AppColors.adaptiveBorder(theme.brightness))),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Badge.count(
                        count: count,
                        isLabelVisible: count > 0,
                        child: Container(
                            decoration: BoxDecoration(
                                color: accent.withValues(alpha: .10),
                                borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.all(7),
                            child: Icon(icon, size: 20, color: accent))),
                    const SizedBox(height: 7),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: AppColors.adaptiveTextPrimary(
                                theme.brightness))),
                  ]),
            ),
          ),
        ));
  }
}
