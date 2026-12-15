import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';

class DashboardMetric extends StatelessWidget {
  const DashboardMetric({
    super.key,
    required this.icon,
    required this.accentColor,
    required this.value,
    required this.label,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String value;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: AppColors.adaptiveCard(brightness),
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.adaptiveBorder(brightness)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(11)),
                    child: Icon(icon, size: 20, color: accentColor)),
                AppSpacing.gapW8,
                Expanded(
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(value,
                                style: AppTextStyles.displayMedium.copyWith(
                                    color: AppColors.adaptiveTextPrimary(
                                        brightness),
                                    fontWeight: FontWeight.w800))))),
                if (onTap != null)
                  Icon(Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.adaptiveTextSecondary(brightness)),
              ]),
              AppSpacing.gapH12,
              Text(
                label,
                style: AppTextStyles.labelSmall.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null)
                Text(subtitle!,
                    style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.adaptiveTextSecondary(brightness))),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardAction extends StatelessWidget {
  const DashboardAction({
    super.key,
    required this.icon,
    required this.accentColor,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: AppColors.adaptiveCard(brightness),
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.adaptiveBorder(brightness)),
          ),
          child: Row(
            children: [
              Container(
                padding: AppSpacing.paddingXs,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: AppColors.adaptiveTextPrimary(brightness),
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.adaptiveTextMuted(brightness),
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.adaptiveTextMuted(brightness),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
