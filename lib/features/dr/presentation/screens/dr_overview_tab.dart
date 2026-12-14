import 'package:college_buddy/core/widgets/dashboard_cards.dart';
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
                        '${scope.departmentCode} Department Council · Manage council posts and publish branch notices',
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
                child: DashboardMetric(
                  icon: Icons.how_to_reg_outlined,
                  accentColor: infoColor,
                  value: rosterAsync.isLoading ? '...' : '$crCount',
                  label: 'CRs & ACRs (Y1–4)',
                  onTap: () => onSwitchTab(1),
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: DashboardMetric(
                  icon: Icons.work_outline,
                  accentColor: warningColor,
                  value: rosterAsync.isLoading ? '...' : '$tnpCount',
                  label: 'TnP Secretaries',
                  onTap: () => onSwitchTab(1),
                ),
              ),
            ],
          ),
          AppSpacing.gapH12,
          Row(
            children: [
              Expanded(
                child: DashboardMetric(
                  icon: Icons.sports_outlined,
                  accentColor: successColor,
                  value: rosterAsync.isLoading ? '...' : '$sportsCount',
                  label: 'Sports Secretaries',
                  onTap: () => onSwitchTab(1),
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: DashboardMetric(
                  icon: Icons.campaign_outlined,
                  accentColor: primaryColor,
                  value: postsAsync.isLoading ? '...' : '$noticesCount',
                  label: 'Dept Notices',
                  onTap: () => onSwitchTab(2),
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
                if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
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
          DashboardAction(
            icon: Icons.badge_outlined,
            accentColor: infoColor,
            title: 'Manage Department Council',
            subtitle:
                'CRs, ACRs, ADR, TnP, Sports, Technical & custom posts',
            onTap: () => onSwitchTab(1),
          ),
          AppSpacing.gapH8,
          DashboardAction(
            icon: Icons.groups_rounded,
            accentColor: successColor,
            title: 'Department Student Statistics',
            subtitle: 'Total students, year-wise counts & roll-sorted list',
            onTap: () => context.push(AppRoutes.drStudentStats),
          ),
        ],
      ),
    );
  }
}
