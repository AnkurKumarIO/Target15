import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';

class DrOverviewTab extends ConsumerWidget {
  const DrOverviewTab({
    super.key,
    required this.scope,
    required this.onSwitchTab,
  });

  final DrScopeInfo scope;
  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(drRosterProvider);
    final postsAsync = ref.watch(departmentPostsProvider(scope.departmentId));
    final brightness = Theme.of(context).brightness;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);

    final roster = rosterAsync.value;
    final crCount = roster?.totalClassRepsAssigned ?? 0;
    final tnpCount = roster?.tnpCoordinators.length ?? 0;
    final sportsCount = roster?.sportsSecretaries.length ?? 0;
    final noticesCount = postsAsync.value?.length ?? 0;

    return RefreshIndicator(
      color: primaryColor,
      onRefresh: () async {
        ref.invalidate(drScopeProvider);
        ref.invalidate(drRosterProvider);
        ref.invalidate(departmentPostsProvider(scope.departmentId));
      },
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // Department Header Card
          Container(
            padding: AppSpacing.paddingMd,
            decoration: BoxDecoration(
              color: AppColors.adaptiveCard(brightness),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.adaptiveBorder(brightness)),
            ),
            child: Row(
              children: [
                Container(
                  padding: AppSpacing.paddingSm,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Icon(
                    Icons.business_rounded,
                    color: primaryColor,
                    size: 24,
                  ),
                ),
                AppSpacing.gapW12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scope.departmentName,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.adaptiveTextPrimary(brightness),
                        ),
                      ),
                      AppSpacing.gapH4,
                      Text(
                        '${scope.departmentCode} Department Council · Appoint CRs, ACRs, TnP & Sports and publish branch notices',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.adaptiveTextSecondary(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.gapH16,

          // 2x2 Summary KPI Strip (matching Council dashboard feel)
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  icon: Icons.how_to_reg_outlined,
                  accentColor: infoColor,
                  value: rosterAsync.isLoading ? '...' : '$crCount / 16',
                  label: 'CRs & ACRs (Y1–4)',
                  onTap: () => onSwitchTab(1),
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: _KpiTile(
                  icon: Icons.work_outline,
                  accentColor: warningColor,
                  value: rosterAsync.isLoading ? '...' : '$tnpCount / 3',
                  label: 'TnP Coordinators',
                  onTap: () => onSwitchTab(2),
                ),
              ),
            ],
          ),
          AppSpacing.gapH12,
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  icon: Icons.sports_outlined,
                  accentColor: successColor,
                  value: rosterAsync.isLoading ? '...' : '$sportsCount / 2',
                  label: 'Sports Secretaries',
                  onTap: () => onSwitchTab(2),
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: _KpiTile(
                  icon: Icons.campaign_outlined,
                  accentColor: primaryColor,
                  value: postsAsync.isLoading ? '...' : '$noticesCount',
                  label: 'Dept Notices',
                  onTap: () => onSwitchTab(3),
                ),
              ),
            ],
          ),
          AppSpacing.gapH16,

          // Primary CTA: Post Department Notice
          if (scope.canPost) ...[
            AppButton(
              label: 'Post Department Notice',
              icon: const Icon(Icons.post_add_rounded, size: 18),
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => ComposePostSheet(
                    groupType: GroupType.department,
                    scopeId: scope.departmentId,
                  ),
                );
              },
            ),
            AppSpacing.gapH16,
          ],

          // Quick Actions
          _QuickNavCard(
            icon: Icons.groups_outlined,
            accentColor: infoColor,
            title: 'Manage CRs & ACRs (Years 1–4)',
            subtitle: 'Appoint up to 2 CRs and 2 ACRs per year',
            onTap: () => onSwitchTab(1),
          ),
          AppSpacing.gapH8,
          _QuickNavCard(
            icon: Icons.badge_outlined,
            accentColor: warningColor,
            title: 'Manage TnP & Sports Team',
            subtitle: 'Appoint 3 TnP Coordinators and 2 Sports Secretaries',
            onTap: () => onSwitchTab(2),
          ),
          AppSpacing.gapH8,
          _QuickNavCard(
            icon: Icons.insights_outlined,
            accentColor: successColor,
            title: 'Department Onboarding Adoption',
            subtitle: 'Track student registration progress across classes',
            onTap: () => context.push(AppRoutes.adoptionDashboard),
          ),
          AppSpacing.gapH16,

          // Student View shortcut card
          Container(
            padding: AppSpacing.paddingMd,
            decoration: BoxDecoration(
              color: AppColors.adaptiveSurfaceVariant(brightness),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.adaptiveBorder(brightness)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Normal Student Experience',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.adaptiveTextPrimary(brightness),
                  ),
                ),
                AppSpacing.gapH4,
                Text(
                  'Switch back to the campus student view anytime — use the DR button in the top bar whenever you want to return here.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
                AppSpacing.gapH12,
                AppButton(
                  label: 'Go to Student View',
                  variant: AppButtonVariant.secondary,
                  icon: const Icon(Icons.switch_account_outlined, size: 18),
                  onPressed: () => context.go(AppRoutes.mainPage),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.accentColor,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: AppColors.adaptiveCard(brightness),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.adaptiveBorder(brightness)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, size: 20, color: accentColor),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: AppColors.adaptiveTextMuted(brightness),
                  ),
                ],
              ),
              AppSpacing.gapH12,
              Text(
                value,
                style: AppTextStyles.titleLarge.copyWith(
                  color: AppColors.adaptiveTextPrimary(brightness),
                  fontWeight: FontWeight.w700,
                ),
              ),
              AppSpacing.gapH4,
              Text(
                label,
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickNavCard extends StatelessWidget {
  const _QuickNavCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: AppColors.adaptiveCard(brightness),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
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
                    Text(
                      subtitle,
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
