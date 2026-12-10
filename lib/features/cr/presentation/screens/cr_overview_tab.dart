import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../data/cr_providers.dart';

class CrOverviewTab extends ConsumerWidget {
  const CrOverviewTab({
    super.key,
    required this.onSwitchTab,
  });

  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohortAsync = ref.watch(crCohortProvider);
    final studentsAsync = ref.watch(crYearStudentsProvider);
    final cohort = cohortAsync.value;
    final classId = cohort?.classId ?? 'cls-cse-3a';
    final postsAsync = ref.watch(classPostsProvider(classId));
    final adoptionAsync = cohort?.classId != null
        ? ref.watch(classAdoptionSummaryProvider(cohort!.classId!))
        : null;

    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);

    final studentCountLabel = studentsAsync.when(
      data: (list) => cohort?.hasDeptAndYear == true ? '${list.length}' : '—',
      loading: () => '...',
      error: (_, __) => '—',
    );

    final postCountLabel = postsAsync.when(
      data: (list) => '${list.length}',
      loading: () => '...',
      error: (_, __) => '—',
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(crCohortProvider);
        ref.invalidate(crYearStudentsProvider);
        ref.invalidate(classPostsProvider(classId));
        if (cohort?.classId != null) {
          ref.invalidate(classAdoptionSummaryProvider(cohort!.classId!));
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.screenPadding,
        children: [
          // Role & Cohort Header Card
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
                    color: infoColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Icon(
                    Icons.assignment_ind_rounded,
                    color: infoColor,
                    size: 26,
                  ),
                ),
                AppSpacing.gapW12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Class Representative Workspace',
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.adaptiveTextPrimary(brightness),
                        ),
                      ),
                      AppSpacing.gapH4,
                      Text(
                        cohort?.hasDeptAndYear == true
                            ? '${cohort!.classDisplayLabel} • ${cohort.displayLabel}'
                            : 'Complete your Academic Info in Profile to link your department & year.',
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

          // Key Metrics Row (clickable)
          Row(
            children: [
              Expanded(
                child: _StatActionCard(
                  icon: Icons.groups_rounded,
                  accentColor: infoColor,
                  value: studentCountLabel,
                  title: cohort?.hasDeptAndYear == true
                      ? '${cohort!.displayLabel} Students'
                      : 'Dept & Year Students',
                  subtitle: 'Tap for roll-sorted list',
                  onTap: () => onSwitchTab(2),
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: _StatActionCard(
                  icon: Icons.campaign_rounded,
                  accentColor: warningColor,
                  value: postCountLabel,
                  title: 'Class Notices',
                  subtitle: 'Tap to manage feed',
                  onTap: () => onSwitchTab(1),
                ),
              ),
            ],
          ),
          AppSpacing.gapH16,

          // Primary CTA: Post Class Announcement
          AppButton(
            label: 'Post Class Announcement / Schedule',
            icon: const Icon(Icons.post_add_rounded, size: 18),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => ComposePostSheet(
                  groupType: GroupType.classGroup,
                  scopeId: cohort?.classId,
                ),
              );
            },
          ),
          AppSpacing.gapH16,

          // Department Students Directory Shortcut
          _ActionTileCard(
            icon: Icons.format_list_numbered_rounded,
            accentColor: infoColor,
            title: 'View Department & Year Roster',
            subtitle: cohort?.hasDeptAndYear == true
                ? 'Browse all students in ${cohort!.displayLabel} sorted by roll number'
                : 'Open the student roster sorted by roll number',
            trailingText: studentCountLabel,
            onTap: () => context.push(AppRoutes.crStudents),
          ),
          AppSpacing.gapH12,

          // Class Adoption Tracker Shortcut
          _ActionTileCard(
            icon: Icons.insights_rounded,
            accentColor: successColor,
            title: 'Class Onboarding Tracker',
            subtitle: adoptionAsync?.when(
                  data: (summary) =>
                      '${summary.onboardedCount}/${summary.totalEnrolled} students onboarded (${summary.adoptionRate.toStringAsFixed(0)}%)',
                  loading: () => 'Loading onboarding stats...',
                  error: (_, __) => 'Track class onboarding progress',
                ) ??
                'Track class onboarding progress',
            onTap: () => context.push(AppRoutes.adoptionDashboard),
          ),
          AppSpacing.gapH16,

          // Student Mode Toggle Card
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
                Row(
                  children: [
                    Icon(
                      Icons.swap_horiz_rounded,
                      size: 20,
                      color: AppColors.adaptiveTextPrimary(brightness),
                    ),
                    AppSpacing.gapW8,
                    Text(
                      'Preview as Normal Student',
                      style: AppTextStyles.titleSmall.copyWith(
                        color: AppColors.adaptiveTextPrimary(brightness),
                      ),
                    ),
                  ],
                ),
                AppSpacing.gapH8,
                Text(
                  'Switch temporarily to Student Mode to hide CR posting controls and dashboards. You can switch back to CR Mode anytime from your Profile.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
                AppSpacing.gapH12,
                AppButton(
                  label: 'Switch to Student Mode',
                  variant: AppButtonVariant.secondary,
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  onPressed: () {
                    ref.read(studentViewModeProvider.notifier).state = true;
                    context.go(AppRoutes.mainPage);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatActionCard extends StatelessWidget {
  const _StatActionCard({
    required this.icon,
    required this.accentColor,
    required this.value,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String value;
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: accentColor, size: 22),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: AppColors.adaptiveTextMuted(brightness),
                  ),
                ],
              ),
              AppSpacing.gapH12,
              Text(
                value,
                style: AppTextStyles.displayMedium.copyWith(
                  color: AppColors.adaptiveTextPrimary(brightness),
                ),
              ),
              AppSpacing.gapH4,
              Text(
                title,
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.adaptiveTextPrimary(brightness),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.adaptiveTextMuted(brightness),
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

class _ActionTileCard extends StatelessWidget {
  const _ActionTileCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingText,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingText;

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
                child: Icon(icon, color: accentColor, size: 20),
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
                    AppSpacing.gapH4,
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.adaptiveTextMuted(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailingText != null) ...[
                AppSpacing.gapW8,
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    trailingText!,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              AppSpacing.gapW8,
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
