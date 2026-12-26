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
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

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
    final deptCode =
        (departmentId != null ? deptCodeMap[departmentId] : null) ??
            (profile?.department?.id == departmentId
                ? profile?.department?.code
                : null) ??
            '';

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
              'Sports Feed',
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
      body: Column(
        children: [
          DeptSwitcherBar(
            departmentIds: availableDeptIds,
            activeDepartmentId: departmentId,
            deptCodeById: deptCodeMap,
            onSelected: (id) {
              ref.read(selectedSportsDeptIdProvider.notifier).state = id;
            },
          ),
          Expanded(
            child: GroupFeed(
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
              headerWidget: const CampusHeader(
                  margin: EdgeInsets.fromLTRB(16, 8, 16, 6),
                  icon: Icons.sports_score_outlined,
                  title: 'Campus sports',
                  subtitle:
                      'Selections · Trials · Inter-college · Inter-department'),
            ),
          ),
        ],
      ),
    );
  }
}
