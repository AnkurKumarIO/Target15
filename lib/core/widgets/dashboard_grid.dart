import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';

/// A small, non-scrolling grid for dashboard sections. Each row grows with
/// its tallest label. Use fewer columns as text grows.
class DashboardGrid extends StatelessWidget {
  const DashboardGrid(
      {super.key, required this.children, this.metrics = false});
  final List<Widget> children;
  final bool metrics;
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final width =
            bounds.maxWidth * 12 / MediaQuery.textScalerOf(context).scale(12);
        final columns = metrics
            ? (width >= 600 && children.length >= 4
                ? 4
                : width >= 260
                    ? 2
                    : 1)
            : (width >= 600 && children.length >= 5
                ? children.length.clamp(1, 6)
                : width >= 294
                    ? 3
                    : width >= 196
                        ? 2
                        : 1);
        return Column(children: [
          for (var i = 0; i < children.length; i += columns) ...[
            if (i > 0) const SizedBox(height: AppSpacing.cardGap),
            IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: AppSpacing.cardGap),
                    Expanded(
                        child: i + j < children.length
                            ? children[i + j]
                            : const SizedBox.shrink()),
                  ],
                ]))
          ],
        ]);
      });
}
