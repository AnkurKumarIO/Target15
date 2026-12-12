import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

class SportsScreen extends ConsumerWidget {
  const SportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final isFirstYear = profile?.year == 1;

    if (isFirstYear) {
      final theme = Theme.of(context);
      final colorScheme = theme.colorScheme;
      final textSecondary = AppColors.adaptiveTextSecondary(theme.brightness);
      return DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Container(
              color: colorScheme.surface,
              child: TabBar(
                labelColor: colorScheme.primary,
                unselectedLabelColor: textSecondary,
                indicatorColor: const Color(0xFFF39C12),
                indicatorSize: TabBarIndicatorSize.tab,
                tabs: const [
                  Tab(text: 'Sports'),
                  Tab(text: 'Intramural'),
                ],
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _SportsTab(),
                  _IntramuralTab(),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return const Column(
      children: [
        Expanded(child: _SportsTab()),
      ],
    );
  }
}

class _SportsTab extends ConsumerWidget {
  const _SportsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final rolesState = ref.watch(effectiveUserRolesProvider).value;

    // Prefer the profile's own department. Fall back to the department the
    // user is assigned to as Sports Secretary — covers the edge case where
    // profile.departmentId is null or differs from the assigned scope.
    final departmentId = profile?.departmentId ??
        rolesState?.deptCouncilRoles
            .where((r) => r.isSportsSec)
            .firstOrNull
            ?.departmentId;

    final postsAsync = ref.watch(sportsPostsProvider(departmentId));
    final canPost = ref.watch(canPostSportsProvider(departmentId));

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: canPost,
      groupType: GroupType.sports,
      scopeId: departmentId,
      emptyTitle: 'No Sports Notices',
      emptySubtitle: 'Trials, selections and inter-college events will appear here.',
      emptyIcon: Icons.sports_outlined,
      headerWidget: const _SportsBanner(),
    );
  }
}

class _IntramuralTab extends ConsumerWidget {
  const _IntramuralTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(intramuralPostsProvider);
    final canPost = ref.watch(canPostIntramuralProvider);

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: canPost,
      groupType: GroupType.intramural,
      emptyTitle: 'No Intramural Events',
      emptySubtitle: 'First-year intra-batch tournaments will appear here.',
      emptyIcon: Icons.emoji_events_outlined,
      headerWidget: const _IntramuralBanner(),
    );
  }
}

class _SportsBanner extends StatelessWidget {
  const _SportsBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0x33F39C12), Color(0x0DF39C12)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: const Color(0x4DF39C12)),
      ),
      child: Row(
        children: [
          const Icon(Icons.sports_score_outlined, color: Color(0xFFF39C12), size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sports Noticeboard',
                  style: TextStyle(
                    color: Color(0xFFF39C12),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  'Selections \u00b7 Trials \u00b7 Inter-college \u00b7 Inter-department',
                  style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(Theme.of(context).brightness),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntramuralBanner extends StatelessWidget {
  const _IntramuralBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0x33E84393), Color(0x0DE84393)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: const Color(0x4DE84393)),
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_outlined, color: Color(0xFFE84393), size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1st Year Intramurals',
                  style: TextStyle(
                    color: Color(0xFFE84393),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  'Intra-batch sports events for first-year students',
                  style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(Theme.of(context).brightness),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
