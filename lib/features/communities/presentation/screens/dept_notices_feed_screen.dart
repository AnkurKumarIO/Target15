import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/department_feed_dashboard.dart';
import '../widgets/dept_switcher_bar.dart';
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
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;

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
            .where(
                (r) => !r.isLead && (r.isOtherDeptPost || r.canPostDeptNotices))
            .toList() ??
        const [];
    final availableDeptIds = <String>[
      for (final r in matchingDeptRoles) r.departmentId,
      if (matchingDeptRoles.isEmpty)
        ...rolesState?.deptCouncilRoles.map((r) => r.departmentId) ?? const [],
    ].where((id) => id.isNotEmpty).toSet().toList();

    final departmentId = resolveActiveDeptId(
      availableDeptIds: availableDeptIds,
      selectedDeptId: ref.watch(selectedDeptNoticesDeptIdProvider),
      profileDeptId: profile?.departmentId,
    );
    final deptCodeMap =
        ref.watch(departmentCodeMapProvider).valueOrNull ?? const {};
    final postTitles = matchingDeptRoles
        .where((r) => r.departmentId == departmentId)
        .map((r) => formatDeptPostLabel(r.post))
        .toSet()
        .join(', ');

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

    return DevRoleSwitcher(
        child: DepartmentFeedDashboard(
      role: postTitles.isEmpty ? 'Department Council' : postTitles,
      departmentIds: availableDeptIds,
      departmentCodes: deptCodeMap,
      onSelected: (id) =>
          ref.read(selectedDeptNoticesDeptIdProvider.notifier).state = id,
      viewOnlyHint: 'Ask your DR for permission to post department notices.',
      feed: GroupFeed(
        postsAsync: postsAsync,
        canPost: canPost,
        allowDelete: false,
        showMarkAsRead: false,
        showReadCount: true,
        groupType: GroupType.department,
        scopeId: departmentId,
        emptyTitle: 'No Department Notices',
        emptySubtitle: canPost
            ? 'Tap Post to share a notice with your department.'
            : 'Department notices will appear here.',
        emptyIcon: Icons.campaign_outlined,
      ),
    ));
  }
}
