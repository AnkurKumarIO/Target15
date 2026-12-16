import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/dashboard_cards.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/mentor_providers.dart';

class MentorOverviewTab extends ConsumerWidget {
  const MentorOverviewTab({
    super.key,
    required this.mentorId,
    required this.canPost,
    required this.onMembers,
    required this.onPosts,
    required this.onAddMentee,
    required this.onCreatePost,
  });

  final String? mentorId;
  final bool canPost;
  final VoidCallback onMembers;
  final VoidCallback onPosts;
  final VoidCallback? onAddMentee;
  final VoidCallback onCreatePost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final brightness = theme.brightness;
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final menteesAsync = ref.watch(myMenteesProvider);
    final postsAsync = ref.watch(mentorPostsProvider(mentorId));
    final mentees = menteesAsync.valueOrNull;
    final posts = postsAsync.valueOrNull;
    final latest = posts?.firstOrNull;

    final subtitleParts = [
      if (profile?.department != null) profile!.department!.code,
      if (profile?.year != null) 'Year ${profile!.year}',
      if (profile?.rollNo != null && profile!.rollNo!.isNotEmpty)
        profile.rollNo!,
    ];

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myMenteesProvider);
        ref.invalidate(mentorPostsProvider(mentorId));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.screenPadding,
        children: [
          CampusBanner(
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.supervisor_account_rounded,
                    color: AppColors.bannerGold(brightness),
                    size: 28,
                  ),
                ),
                AppSpacing.gapW12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile?.fullName ?? 'Student Mentor',
                        style: AppTextStyles.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subtitleParts.isEmpty
                            ? 'Student Mentor · Appointed by Student Council'
                            : 'Student Mentor · ${subtitleParts.join(' · ')}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppColors.bannerGold(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.gapH16,
          Row(
            children: [
              Expanded(
                child: DashboardMetric(
                  icon: Icons.groups_outlined,
                  accentColor: AppColors.adaptiveInfo(brightness),
                  value: menteesAsync.isLoading && mentees == null
                      ? '...'
                      : mentees?.length.toString() ?? '—',
                  label: 'Mentees',
                  subtitle: 'Selected students',
                  onTap: onMembers,
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: DashboardMetric(
                  icon: Icons.campaign_outlined,
                  accentColor: colors.primary,
                  value: postsAsync.isLoading && posts == null
                      ? '...'
                      : posts?.length.toString() ?? '—',
                  label: 'Mentor posts',
                  subtitle: 'Published updates',
                  onTap: onPosts,
                ),
              ),
            ],
          ),
          if (menteesAsync.hasError || postsAsync.hasError)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Some mentorship information is unavailable. Pull down to refresh.',
              ),
            ),
          AppSpacing.gapH16,
          if (canPost) ...[
            AppButton(
              label: 'Post update for mentees',
              icon: const Icon(Icons.post_add_rounded, size: 18),
              onPressed: onCreatePost,
            ),
            AppSpacing.gapH8,
          ],
          AppButton(
            label: 'Select mentees',
            variant: canPost
                ? AppButtonVariant.secondary
                : AppButtonVariant.primary,
            icon: const Icon(Icons.person_add_alt, size: 18),
            onPressed: onAddMentee,
          ),
          AppSpacing.gapH16,
          DashboardAction(
            icon: Icons.manage_accounts_outlined,
            accentColor: AppColors.adaptiveInfo(brightness),
            title: 'Manage mentees',
            subtitle: 'Add or remove students in your mentorship group',
            onTap: onMembers,
          ),
          AppSpacing.gapH8,
          DashboardAction(
            icon: Icons.campaign_outlined,
            accentColor: colors.primary,
            title: 'Latest mentor post',
            subtitle: latest == null
                ? (postsAsync.hasValue
                    ? 'No updates published yet'
                    : 'Open mentor posts')
                : (latest.title?.trim().isNotEmpty == true
                    ? latest.title!
                    : 'View the latest update'),
            onTap: onPosts,
          ),
          AppSpacing.gapH16,
        ],
      ),
    );
  }
}
