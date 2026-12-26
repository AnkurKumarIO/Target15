import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';
import 'app_button.dart';

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.inbox_rounded,
    this.actionLabel,
    this.accent,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String? actionLabel;
  final Color? accent;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final color = accent ??
        (theme.brightness == Brightness.dark
            ? AppColors.gold
            : AppColors.bronze);
    return Center(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            primary: false,
            padding: AppSpacing.screenPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 28,
                    color: color,
                  ),
                ),
                AppSpacing.gapH16,
                Text(
                  title,
                  style: AppTextStyles.sectionTitle,
                  textAlign: TextAlign.center,
                ),
                if (subtitle != null) ...[
                  AppSpacing.gapH8,
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                if (actionLabel != null && onAction != null) ...[
                  AppSpacing.gapH16,
                  AppButton(
                    label: actionLabel!,
                    icon:
                        actionIcon == null ? null : Icon(actionIcon, size: 18),
                    variant: AppButtonVariant.secondary,
                    isFullWidth: false,
                    onPressed: onAction,
                  ),
                ],
              ],
            ),
          )),
    );
  }
}
