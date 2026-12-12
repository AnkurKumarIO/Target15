import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../../../auth/presentation/widgets/sign_out_action.dart';
import '../../../notifications/presentation/notifications_controller.dart';
import '../../../profile/presentation/profile_controller.dart';
import '../../../roles/presentation/role_provider.dart';
import '../../../roles/presentation/widgets/dev_role_switcher.dart';
import '../../../roles/presentation/widgets/student_view_button.dart';
import '../../../update/presentation/update_checker.dart';
import '../../../communities/data/communities_providers.dart';
import '../../../communities/domain/club_model.dart';

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  /// Clubs the current user leads or co-manages (head / delegated core).
  List<String> _managedClubIds(UserRolesState? rolesState) {
    return rolesState?.managedClubIds ?? const <String>[];
  }

  /// Opens Club Head view. One club → Clubs tab directly.
  /// Several clubs → chooser sheet to pick which club to manage.
  void _openClubHeadSwitcher(
    BuildContext context,
    WidgetRef ref,
    UserRolesState? rolesState,
  ) {
    final clubIds = _managedClubIds(rolesState);
    if (clubIds.isEmpty) return;

    ref.read(studentViewModeProvider.notifier).state = false;
    ref.read(clubHeadViewModeProvider.notifier).state = true;

    if (clubIds.length == 1) {
      // Head → Clubs tab (manage card visible on the card).
      // Core member → go straight to manage screen (they have no other
      // club interface to browse first).
      final isHead = rolesState?.isClubHeadOf(clubIds.first) ?? false;
      if (isHead) {
        context.go(AppRoutes.clubs);
      } else {
        context.go('/clubs/${clubIds.first}/manage');
      }
      return;
    }

    // Multiple clubs — let head pick which one to manage.
    final clubsAsync = ref.read(clubsListProvider);
    final clubs = clubsAsync.value ?? const <ClubModel>[];
    final theme = Theme.of(context);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'Manage which club?',
                  style: AppTextStyles.titleMedium,
                ),
              ),
              ...clubIds.map(
                (id) {
                  final club = clubs.where((c) => c.id == id).firstOrNull;
                  return ListTile(
                    leading: const Icon(Icons.workspace_premium_outlined),
                    title: Text(club?.name ?? 'Club'),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      context.go('/clubs/$id/manage');
                    },
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  String _getTitleForIndex(int index) {
    switch (index) {
      case 0:
        return 'Clubs';
      case 1:
        return 'Academics';
      case 2:
        return 'Home';
      case 3:
        return 'Lost & Found';
      case 4:
        return 'Sports';
      default:
        return 'College Buddy';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final currentIndex = navigationShell.currentIndex;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final titleColor = colorScheme.onSurface;
    final mutedColor = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final isStudentView = ref.watch(studentViewModeProvider);
    final isClubHeadView = ref.watch(clubHeadViewModeProvider);
    // Use unmasked roles strictly for the top-bar dashboard entry pill(s) so an
    // appointed user in Student View can always toggle back into their dashboard.
    final rolesState = ref.watch(rawUserRolesProvider).value;
    final isAdmin = rolesState?.isAdmin ?? false;
    final isSpecializedRep =
        (rolesState?.isTnpRep ?? false) ||
        (rolesState?.isSportsSec ?? false) ||
        (rolesState?.canOpenDeptNoticesDashboard ?? false);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'College Buddy',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: mutedColor,
              ),
            ),
            Text(
              isClubHeadView
                  ? 'Club Head'
                  : _getTitleForIndex(currentIndex),
              style: AppTextStyles.titleMedium.copyWith(color: titleColor),
            ),
          ],
        ),
        actions: [
          // ── Club Head view: show only the exit button ──────────────────
          if (isClubHeadView) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(clubHeadViewModeProvider.notifier).state = false;
                  ref.read(studentViewModeProvider.notifier).state = true;
                  context.go(AppRoutes.mainPage);
                },
                icon: Icon(
                  Icons.switch_account_outlined,
                  size: 15,
                  color: mutedColor,
                ),
                label: Text(
                  'Student View',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'My Profile',
              icon: profileAsync.maybeWhen(
                data: (profile) {
                  final initial = (profile?.fullName?.isNotEmpty ?? false)
                      ? profile!.fullName![0].toUpperCase()
                      : 'U';
                  return CircleAvatar(
                    radius: 14,
                    backgroundColor: colorScheme.primary,
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimary,
                      ),
                    ),
                  );
                },
                orElse: () =>
                    Icon(Icons.account_circle_outlined, color: titleColor),
              ),
              onPressed: () => context.push('/profile'),
            ),
            const SignOutIconButton(),
            const SizedBox(width: 8),
          ] else ...[
          // Admin console shortcut — only visible to admins
          if (isAdmin)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.go(AppRoutes.adminDashboard);
                },
                icon: const Icon(Icons.admin_panel_settings,
                    size: 15, color: AppColors.danger),
                label: const Text(
                  'Admin',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.danger,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      AppColors.danger.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          // Council dashboard shortcut — only visible to SC members (non-admin)
          if (!isAdmin && (rolesState?.isCouncilMember ?? false))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.go(AppRoutes.councilDashboard);
                },
                icon: Icon(Icons.groups,
                    size: 15, color: colorScheme.primary),
                label: Text(
                  'Council',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          // DR dashboard shortcut — visible to Dept Reps (DR / ADR) when not in Student Mode
          if (!isAdmin && (rolesState?.isDeptCouncilLead ?? false))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.go(AppRoutes.drDashboard);
                },
                icon: Icon(Icons.business_rounded,
                    size: 15, color: colorScheme.primary),
                label: Text(
                  'DR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          // CR dashboard shortcut — visible to Class Representatives when not in Student Mode
          if (!isAdmin && !(rolesState?.isCouncilMember ?? false) && (rolesState?.isCr ?? false))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.go(AppRoutes.crDashboard);
                },
                icon: Icon(Icons.assignment_ind_rounded,
                    size: 15, color: colorScheme.primary),
                label: Text(
                  'CR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          if (rolesState?.isTnpRep ?? false)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.push(AppRoutes.tnpFeed);
                },
                icon: Icon(Icons.work_outline,
                    size: 15, color: colorScheme.primary),
                label: Text(
                  'TNP',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          if (rolesState?.isSportsSec ?? false)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.push(AppRoutes.sportsFeed);
                },
                icon: Icon(Icons.sports_outlined,
                    size: 15, color: colorScheme.primary),
                label: Text(
                  'Sports',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          if (!isAdmin && (rolesState?.canOpenDeptNoticesDashboard ?? false))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = false;
                  context.push(AppRoutes.deptNoticesFeed);
                },
                icon: Icon(Icons.campaign_outlined,
                    size: 15, color: colorScheme.primary),
                label: Text(
                  'Notices',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          if (isSpecializedRep && !isStudentView)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: StudentViewButton(),
            ),
          // Club role pill — enters Club Head view mode.
          // Shows 'Head' for club heads, 'Core' for delegated core members.
          // Hidden in Student Mode and already-in-club-head view.
          if (!isClubHeadView && _managedClubIds(rolesState).isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () =>
                    _openClubHeadSwitcher(context, ref, rolesState),
                icon: Icon(
                  (rolesState?.isClubHeadAnywhere ?? false)
                      ? Icons.workspace_premium_outlined
                      : Icons.group_add_outlined,
                  size: 15,
                  color: colorScheme.primary,
                ),
                label: Text(
                  (rolesState?.isClubHeadAnywhere ?? false) ? 'Head' : 'Core',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 0),
                ),
              ),
            ),
          ],
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text(
                '$unreadCount',
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
              backgroundColor: colorScheme.error,
              textColor: colorScheme.onError,
              child: Icon(Icons.notifications_outlined, color: titleColor),
            ),
            onPressed: () => context.push('/notifications'),
          ),
          IconButton(
            tooltip: 'My Profile',
            icon: profileAsync.maybeWhen(
              data: (profile) {
                final initial = (profile?.fullName?.isNotEmpty ?? false)
                    ? profile!.fullName![0].toUpperCase()
                    : 'U';
                return CircleAvatar(
                  radius: 14,
                  backgroundColor: colorScheme.primary,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                );
              },
              orElse: () => Icon(Icons.account_circle_outlined, color: titleColor),
            ),
            onPressed: () => context.push('/profile'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: Icon(Icons.settings_outlined, color: titleColor),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 8),
          ], // end of normal (non-club-head) actions
        ],
      ),
      body: DevRoleSwitcher(child: UpdateChecker(child: navigationShell)),
      // Club Head view: no bottom nav — the only destination is Clubs,
      // which the head is already on. The "Student View" button in the
      // app bar is the exit point. A NavigationBar requires ≥2 destinations
      // so we omit it entirely rather than show a one-item bar.
      bottomNavigationBar: isClubHeadView
          ? null
          : Container(
              decoration: BoxDecoration(
                border:
                    Border(top: BorderSide(color: borderColor, width: 1)),
                color: colorScheme.surface,
              ),
              child: NavigationBar(
                backgroundColor: colorScheme.surface,
                selectedIndex: currentIndex,
                onDestinationSelected: _onDestinationSelected,
                indicatorColor:
                    colorScheme.primary.withValues(alpha: 0.12),
                shadowColor: Colors.transparent,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.groups_outlined),
                    selectedIcon: Icon(Icons.groups),
                    label: 'Clubs',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book),
                    label: 'Academics',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.find_in_page_outlined),
                    selectedIcon: Icon(Icons.find_in_page),
                    label: 'Lost & Found',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.sports_basketball_outlined),
                    selectedIcon: Icon(Icons.sports_basketball),
                    label: 'Sports',
                  ),
                ],
              ),
            ),
    );
  }
}
