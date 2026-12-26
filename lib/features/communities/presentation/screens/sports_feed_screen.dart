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

/// Full-screen Sports feed for Sports Secretaries.
///
/// Shown when the Sports badge in the app-shell top-bar is tapped.
/// Displays only the department's sports channel — no Intramural tab is
/// present because Sports Secretaries cannot post to intramurals (admin only).
class SportsFeedScreen extends ConsumerWidget {
  const SportsFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;

    // Resolve department: support multi-dept Sports Secs with switcher.
    final availableDeptIds = rolesState?.deptCouncilRoles
            .where((r) => r.isSportsSec && r.departmentId.isNotEmpty)
            .map((r) => r.departmentId)
            .toSet()
            .toList() ??
        const <String>[];
    final departmentId = resolveActiveDeptId(
      availableDeptIds: availableDeptIds,
      selectedDeptId: ref.watch(selectedSportsDeptIdProvider),
      profileDeptId: profile?.departmentId,
    );
    final deptCodeMap =
        ref.watch(departmentCodeMapProvider).valueOrNull ?? const {};

    final postsAsync = ref.watch(sportsPostsProvider(departmentId));
    ref.watch(hasUnreadSportsMainProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postsAsync.hasValue,
      routes: const ['/sports-feed'],
    );
    final canPost = ref.watch(canPostSportsProvider(departmentId));

    return DepartmentFeedDashboard(
      role: 'Sports Secretary',
      departmentIds: availableDeptIds,
      departmentCodes: deptCodeMap,
      onSelected: (id) =>
          ref.read(selectedSportsDeptIdProvider.notifier).state = id,
      feed: GroupFeed(
        postsAsync: postsAsync,
        canPost: canPost,
        showMarkAsRead: false,
        showReadCount: true,
        groupType: GroupType.sports,
        scopeId: departmentId,
        emptyTitle: 'No Sports Notices',
        emptySubtitle:
            'Trials, selections and inter-college events will appear here.',
        emptyIcon: Icons.sports_outlined,
      ),
    );
  }
}
