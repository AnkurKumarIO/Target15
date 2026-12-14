import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

/// Full-screen Department Notices dashboard for non-lead Department Council
/// members (Technical Secretary, custom "Others" posts, and any CR/ACR/TnP/Sports
/// member explicitly granted Department Notices rights by the DR).
///
/// These positions have no council management or special-feed rights here —
/// they can only view and (when permitted by DR) publish Department Notices.
class DeptNoticesFeedScreen extends ConsumerWidget {
  const DeptNoticesFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final profile = ref.watch(currentProfileProvider).value;
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final hasAccess = !isStudentView &&
        (rolesState != null &&
            (rolesState.canOpenDeptNoticesDashboard ||
                rolesState.isDeptCouncilLead ||
                rolesState.isAdmin));

    if (rolesState != null && !hasAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(AppRoutes.mainPage);
        }
      });
      return const Scaffold(
        body: LoadingView(),
      );
    }

    final matchingDeptRoles = rolesState?.deptCouncilRoles
            .where((r) => !r.isLead && (r.isOtherDeptPost || r.canPostDeptNotices))
            .toList() ??
        const [];
    final primaryRole = matchingDeptRoles.firstOrNull ??
        rolesState?.deptCouncilRoles.firstOrNull;

    final departmentId = profile?.departmentId ?? primaryRole?.departmentId;
    final deptCode = profile?.department?.code ?? '';

    final postTitles = matchingDeptRoles
        .map((r) => formatDeptPostLabel(r.post))
        .toSet()
        .join(', ');
    final roleLabel =
        postTitles.isNotEmpty ? postTitles : 'Department Council';

    final postsAsync = ref.watch(departmentPostsProvider(departmentId));
    ref.watch(hasUnreadAcademicsDeptProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: !isStudentView && hasAccess && postsAsync.hasValue,
      routes: const ['/dept-notices'],
    );
    final canPost = !isStudentView &&
        departmentId != null &&
        (rolesState?.canPostToDept(departmentId) ?? false);

    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final primaryColor = AppColors.adaptivePrimary(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final colorScheme = theme.colorScheme;

    return DevRoleSwitcher(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deptCode.isNotEmpty ? '$roleLabel · $deptCode' : roleLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: primaryColor,
                  letterSpacing: 0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'Department Notices',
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
                        : 'D',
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
          allowDelete: false,
          groupType: GroupType.department,
          scopeId: departmentId,
          emptyTitle: 'No Department Notices',
          emptySubtitle: canPost
              ? 'Tap Post to share a notice visible to all ${deptCode.isNotEmpty ? '$deptCode ' : ''}students under Academics -> Department.'
              : 'Department notices will appear here.',
          emptyIcon: Icons.campaign_outlined,
          headerWidget: _DeptNoticesBanner(
            roleLabel: roleLabel,
            deptCode: deptCode,
            canPost: canPost,
          ),
        ),
      ),
    );
  }
}

class _DeptNoticesBanner extends StatelessWidget {
  const _DeptNoticesBanner({
    required this.roleLabel,
    required this.deptCode,
    required this.canPost,
  });

  final String roleLabel;
  final String deptCode;
  final bool canPost;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accentColor = canPost
        ? AppColors.adaptivePrimary(brightness)
        : AppColors.adaptiveTextSecondary(brightness);
    final deptSuffix = deptCode.isNotEmpty ? ' for $deptCode' : '';

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: accentColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
            canPost ? Icons.campaign_outlined : Icons.visibility_outlined,
            color: accentColor,
            size: 26,
          ),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roleLabel,
                  style: AppTextStyles.titleSmall.copyWith(color: accentColor),
                ),
                AppSpacing.gapH4,
                Text(
                  canPost
                      ? 'You can post Department Notices$deptSuffix (visible in Academics -> Department).'
                      : 'View-only mode · Ask your DR to enable "Dept Notices" posting for your post.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.adaptiveTextSecondary(brightness),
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
