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

/// Full-screen TNP feed for TNP Representatives.
///
/// Shown when the TNP badge in the app-shell top-bar is tapped.
/// Displays only the department's TNP channel — no Class or Department
/// tabs are present because the TNP Rep has no rights on those channels.
class TnpFeedScreen extends ConsumerWidget {
  const TnpFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    // Resolve the department: prefer profile, fall back to the role assignment.
    final departmentId = profile?.departmentId ??
        rolesState?.deptCouncilRoles
            .where((r) => r.isTnpRep)
            .firstOrNull
            ?.departmentId;

    final postsAsync = ref.watch(tnpPostsProvider(departmentId));
    ref.watch(hasUnreadAcademicsTnpProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postsAsync.hasValue,
      routes: const ['/tnp'],
    );
    final canPost = ref.watch(canPostTnpProvider(departmentId));

    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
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
              'TNP Rep · ${profile?.department?.code ?? ''}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Color(0xFFE17055),
                letterSpacing: 0.5,
              ),
            ),
            Text(
              'TNP Feed',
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
                      : 'T',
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
        groupType: GroupType.tnp,
        scopeId: departmentId,
        emptyTitle: 'No TNP Notices',
        emptySubtitle: 'Campus recruitment and placement notices will appear here.',
        emptyIcon: Icons.work_outline,
        headerWidget: const _TnpBanner(),
      ),
    );
  }
}

class _TnpBanner extends StatelessWidget {
  const _TnpBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0x33E17055), Color(0x0DE17055)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: const Color(0x4DE17055)),
      ),
      child: Row(
        children: [
          const Icon(Icons.work_outline, color: Color(0xFFE17055), size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Training & Placement',
                  style: TextStyle(
                    color: Color(0xFFE17055),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  'Campus drives · PPTs · Placement notices',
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
