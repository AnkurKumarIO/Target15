import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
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
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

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
    final deptCode = (departmentId != null ? deptCodeMap[departmentId] : null) ??
        (profile?.department?.id == departmentId
            ? profile?.department?.code
            : null) ??
        '';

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
              'TNP Rep · $deptCode',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: brightness == Brightness.dark
                    ? AppColors.gold
                    : AppColors.bronze,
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
          StudentViewButton(compact: MediaQuery.sizeOf(context).width < 410),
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
              onTap: () => context.push(AppRoutes.profileView),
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
      body: Column(
        children: [
          DeptSwitcherBar(
            departmentIds: availableDeptIds,
            activeDepartmentId: departmentId,
            deptCodeById: deptCodeMap,
            onSelected: (id) {
              ref.read(selectedTnpDeptIdProvider.notifier).state = id;
            },
          ),
          Expanded(
            child: GroupFeed(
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
              headerWidget: const CampusHeader(
                  margin: EdgeInsets.fromLTRB(16, 8, 16, 6),
                  icon: Icons.work_outline,
                  title: 'Training & Placement',
                  subtitle: 'Campus drives · PPTs · Placement notices'),
            ),
          ),
        ],
      ),
    );
  }
}
