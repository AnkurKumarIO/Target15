import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';

class PostSurface extends StatelessWidget {
  const PostSurface(
      {super.key,
      required this.child,
      this.onTap,
      this.margin =
          const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: margin,
      child: Material(
        color: AppColors.adaptiveCard(brightness),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(color: AppColors.adaptiveBorder(brightness)),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? child : InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

/// Allow long categories to wrap while keeping save and moderation together.
class PostMetadata extends StatelessWidget {
  const PostMetadata({super.key, required this.labels, required this.actions});
  final List<Widget> labels;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: labels)),
        if (actions.isNotEmpty) AppSpacing.gapW4,
        ...actions,
      ]);
}

class PostBadge extends StatelessWidget {
  const PostBadge(this.label, this.color, {super.key, this.icon});
  final String label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(
              alpha:
                  Theme.of(context).brightness == Brightness.dark ? .16 : .09),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            AppSpacing.gapW4
          ],
          Flexible(
              child: Text(label,
                  style: AppTextStyles.bodySmall
                      .copyWith(color: color, fontWeight: FontWeight.w700))),
        ]),
      );
}
