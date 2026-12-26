import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/department_feed_dashboard.dart';
import '../widgets/dept_switcher_bar.dart';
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
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;

    // Resolve the department: support multi-dept TNP reps with switcher.
    final availableDeptIds = rolesState?.deptCouncilRoles
            .where((r) => r.isTnpRep && r.departmentId.isNotEmpty)
            .map((r) => r.departmentId)
            .toSet()
            .toList() ??
        const <String>[];
    final departmentId = resolveActiveDeptId(
      availableDeptIds: availableDeptIds,
      selectedDeptId: ref.watch(selectedTnpDeptIdProvider),
      profileDeptId: profile?.departmentId,
    );
    final deptCodeMap =
        ref.watch(departmentCodeMapProvider).valueOrNull ?? const {};

    final postsAsync = ref.watch(tnpPostsProvider(departmentId));
    ref.watch(hasUnreadAcademicsTnpProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postsAsync.hasValue,
      routes: const ['/tnp'],
    );
    final canPost = ref.watch(canPostTnpProvider(departmentId));

    return DepartmentFeedDashboard(
      role: 'TNP Rep',
      departmentIds: availableDeptIds,
      departmentCodes: deptCodeMap,
      onSelected: (id) =>
          ref.read(selectedTnpDeptIdProvider.notifier).state = id,
      feed: GroupFeed(
        postsAsync: postsAsync,
        canPost: canPost,
        showMarkAsRead: false,
        showReadCount: true,
        groupType: GroupType.tnp,
        scopeId: departmentId,
        emptyTitle: 'No TNP Notices',
        emptySubtitle:
            'Campus recruitment and placement notices will appear here.',
        emptyIcon: Icons.work_outline,
      ),
    );
  }
}
