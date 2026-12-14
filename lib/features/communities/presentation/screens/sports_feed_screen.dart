import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

/// Full-screen Sports feed for Sports Secretaries.
///
/// Shown when the Sports badge in the app-shell top-bar is tapped.
/// Displays only the department's sports channel — no Intramural tab is
/// present because Sports Secretaries cannot post to intramurals (admin only).
class SportsFeedScreen extends ConsumerWidget {
  const SportsFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    // Resolve department: prefer profile, fall back to the role assignment.
    final departmentId = profile?.departmentId ??
        rolesState?.deptCouncilRoles
            .where((r) => r.isSportsSec)
            .firstOrNull
            ?.departmentId;

    final deptCode = profile?.department?.code ?? '';

    final postsAsync = ref.watch(sportsPostsProvider(departmentId));
    ref.watch(hasUnreadSportsMainProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postsAsync.hasValue,
      routes: const ['/sports-feed'],
    );
    final canPost = ref.watch(canPostSportsProvider(departmentId));

    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sports Sec${deptCode.isNotEmpty ? ' · $deptCode' : ''}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Color(0xFFF39C12),
                letterSpacing: 0.5,
              ),
            ),
            Text(
              'Sports Feed',
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
          ],
        ),
        actions: [
          const StudentViewButton(),
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text(
                '$unreadCount',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              backgroundColor: colorScheme.error,
              textColor: colorScheme.onError,
              child: Icon(Icons.notifications_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.notifications),
          ),
          const SignOutIconButton(),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => context.push(AppRoutes.profile),
              child: CircleAvatar(
                radius: 15,
                backgroundColor: colorScheme.primary.withValues(alpha: 0.15),
                child: Text(
                  profile?.fullName?.isNotEmpty == true
                      ? profile!.fullName![0].toUpperCase()
                      : 'S',
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: GroupFeed(
        postsAsync: postsAsync,
        canPost: canPost,
        groupType: GroupType.sports,
        scopeId: departmentId,
        emptyTitle: 'No Sports Notices',
        emptySubtitle: 'Trials, selections and inter-college events will appear here.',
        emptyIcon: Icons.sports_outlined,
        headerWidget: const _SportsFeedBanner(),
      ),
    );
  }
}

class _SportsFeedBanner extends StatelessWidget {
  const _SportsFeedBanner();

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
          const Icon(Icons.sports_score_outlined,
              color: Color(0xFFF39C12), size: 28),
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
                  'Selections · Trials · Inter-college · Inter-department',
                  style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(
                        Theme.of(context).brightness),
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
