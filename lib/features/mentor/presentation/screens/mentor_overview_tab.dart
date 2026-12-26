import 'package:college_buddy/core/widgets/dashboard_grid.dart';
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
    required this.onCreatePost,
  });

  final String? mentorId;
  final bool canPost;
  final VoidCallback onMembers;
  final VoidCallback onPosts;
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

    final name = profile?.fullName?.trim() ?? '';
    final subtitleParts = [
      if (profile?.department != null) profile!.department!.code,
      if (profile?.year != null) 'Year ${profile!.year}',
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
          if (name.isNotEmpty || subtitleParts.isNotEmpty) ...[
            CampusBanner(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name.isNotEmpty)
                      Text(name, style: AppTextStyles.titleLarge),
                    if (subtitleParts.isNotEmpty)
                      Text(subtitleParts.join(' · '),
                          style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.bannerGold(brightness))),
                  ]),
            ),
            AppSpacing.gapH16,
          ],
          DashboardGrid(metrics: true, children: [
            DashboardMetric(
              icon: Icons.groups_outlined,
              accentColor: AppColors.adaptiveInfo(brightness),
              value: menteesAsync.isLoading && mentees == null
                  ? '...'
                  : mentees?.length.toString() ?? '—',
              label: 'Assigned mentees',
              onTap: onMembers,
            ),
            DashboardMetric(
              icon: Icons.campaign_outlined,
              accentColor: colors.primary,
              value: postsAsync.isLoading && posts == null
                  ? '...'
                  : posts?.length.toString() ?? '—',
              label: 'Mentor posts',
              onTap: onPosts,
            ),
          ]),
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
          ],
          if (latest != null) ...[
            AppSpacing.gapH12,
            DashboardAction(
              icon: Icons.campaign_outlined,
              accentColor: colors.primary,
              title: 'Latest mentor post',
              subtitle: latest.title?.trim().isNotEmpty == true
                  ? latest.title!
                  : 'View the latest update',
              onTap: onPosts,
            ),
          ],
          AppSpacing.gapH16,
        ],
      ),
    );
  }
}
