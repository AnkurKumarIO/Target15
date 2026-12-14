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
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  List<String> _headClubIds(UserRolesState? rolesState) =>
      rolesState?.clubsLedBy ?? const <String>[];

  List<String> _coreManagedClubIds(UserRolesState? rolesState) =>
      rolesState?.coreManagedClubIds ?? const <String>[];

  void _openCoreMemberSwitcher(BuildContext context, WidgetRef ref, UserRolesState? rolesState) {
    final clubIds = _coreManagedClubIds(rolesState);
    if (clubIds.isEmpty) return;
    ref.read(studentViewModeProvider.notifier).state = false;
    ref.read(clubHeadViewModeProvider.notifier).state = true;
    ref.read(activeClubRoleTypeProvider.notifier).state = 'core';
    if (clubIds.length == 1) { context.go('/clubs/${clubIds.first}/manage'); return; }
    final clubs = (ref.read(clubsListProvider).value ?? const <ClubModel>[])
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.fromLTRB(20,16,20,8), child: Text('Add members to which club?', style: AppTextStyles.titleMedium)),
        ...clubIds.map((id) { final club = clubs.where((c) => c.id == id).firstOrNull; return ListTile(leading: const Icon(Icons.group_add_outlined), title: Text(club?.name ?? 'Club'), onTap: () { Navigator.of(ctx).pop(); context.go('/clubs/$id/manage'); }); }),
        const SizedBox(height: 8),
      ])),
    );
  }

  void _openClubHeadSwitcher(
    BuildContext context,
    WidgetRef ref,
    UserRolesState? rolesState,
  ) {
    final clubIds = _headClubIds(rolesState);
    if (clubIds.isEmpty) return;
    ref.read(studentViewModeProvider.notifier).state = false;
    ref.read(clubHeadViewModeProvider.notifier).state = true;
    ref.read(activeClubRoleTypeProvider.notifier).state = 'head';
    if (clubIds.length == 1) {
      context.go('/clubs/${clubIds.first}/manage');
      return;
    }
    final clubs = (ref.read(clubsListProvider).value ?? const <ClubModel>[])
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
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
                child: Text('Manage which club?', style: AppTextStyles.titleMedium),
              ),
              ...clubIds.map((id) {
                final club = clubs.where((c) => c.id == id).firstOrNull;
                return ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: Text(club?.name ?? 'Club'),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    context.go('/clubs/$id/manage');
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  String _getTitleForIndex(int index) {
    switch (index) {
      case 0: return 'Clubs';
      case 1: return 'Academics';
      case 2: return 'Home';
      case 3: return 'Lost & Found';
      case 4: return 'Sports';
      default: return 'College Buddy';
    }
  }

  // ── Builds the list of role entries for the bottom sheet ─────────────────
  List<_RoleEntry> _buildRoleEntries(
    BuildContext context,
    WidgetRef ref,
    UserRolesState? rolesState,
    ColorScheme colorScheme,
  ) {
    final entries = <_RoleEntry>[];

    if (rolesState?.isAdmin ?? false) {
      entries.add(_RoleEntry(
        icon: Icons.admin_panel_settings,
        label: 'Admin Console',
        color: AppColors.danger,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.go(AppRoutes.adminDashboard);
        },
      ));
    }

    if (!( rolesState?.isAdmin ?? false) && (rolesState?.isCouncilMember ?? false)) {
      entries.add(_RoleEntry(
        icon: Icons.groups,
        label: 'Council Dashboard',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.go(AppRoutes.councilDashboard);
        },
      ));
    }

    if (!(rolesState?.isAdmin ?? false) && (rolesState?.isDeptCouncilLead ?? false)) {
      entries.add(_RoleEntry(
        icon: Icons.business_rounded,
        label: 'DR Dashboard',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.go(AppRoutes.drDashboard);
        },
      ));
    }

    if (!(rolesState?.isAdmin ?? false) && (rolesState?.isCr ?? false)) {
      entries.add(_RoleEntry(
        icon: Icons.assignment_ind_rounded,
        label: 'CR Dashboard',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.go(AppRoutes.crDashboard);
        },
      ));
    }

    if (rolesState?.isTnpRep ?? false) {
      entries.add(_RoleEntry(
        icon: Icons.work_outline,
        label: 'TNP Feed',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.push(AppRoutes.tnpFeed);
        },
      ));
    }

    if (rolesState?.isSportsSec ?? false) {
      entries.add(_RoleEntry(
        icon: Icons.sports_outlined,
        label: 'Sports Feed',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.push(AppRoutes.sportsFeed);
        },
      ));
    }

    if (!(rolesState?.isAdmin ?? false) &&
        (rolesState?.canOpenDeptNoticesDashboard ?? false)) {
      entries.add(_RoleEntry(
        icon: Icons.campaign_outlined,
        label: 'Dept Notices',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.push(AppRoutes.deptNoticesFeed);
        },
      ));
    }

    if (_headClubIds(rolesState).isNotEmpty) {
      entries.add(_RoleEntry(
        icon: Icons.workspace_premium_outlined,
        label: 'Club Head View',
        color: colorScheme.primary,
        onTap: () => _openClubHeadSwitcher(context, ref, rolesState),
      ));
    }

    if (_coreManagedClubIds(rolesState).isNotEmpty) {
      entries.add(_RoleEntry(
        icon: Icons.group_add_outlined,
        label: 'Core Member View',
        color: colorScheme.primary,
        onTap: () => _openCoreMemberSwitcher(context, ref, rolesState),
      ));
    }

    return entries;
  }

  void _showRolesSheet(
    BuildContext context,
    WidgetRef ref,
    UserRolesState? rolesState,
    ColorScheme colorScheme,
    Color borderColor,
    bool isStudentView,
    bool isSpecializedRep,
  ) {
    final entries = _buildRoleEntries(context, ref, rolesState, colorScheme);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text('Your Roles', style: AppTextStyles.titleMedium),
              ),
              ...entries.map((e) => ListTile(
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: e.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(e.icon, size: 18, color: e.color),
                    ),
                    title: Text(e.label,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface)),
                    trailing: Icon(Icons.chevron_right,
                        color: AppColors.adaptiveTextSecondary(
                            Theme.of(context).brightness)),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      e.onTap();
                    },
                  )),
              // Student view toggle
              if (isSpecializedRep && !isStudentView) ...[
                const Divider(height: 24),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: StudentViewButton(),
                ),
              ],
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final currentIndex = navigationShell.currentIndex;
    if (ref.read(activeShellBranchProvider) != currentIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(activeShellBranchProvider.notifier).state = currentIndex;
      });
    }
    final hasUnreadClubs = ref.watch(hasUnreadClubsAnyProvider);
    final hasUnreadAcademics = ref.watch(hasUnreadAcademicsAnyProvider);
    final hasUnreadLostFound = ref.watch(hasUnreadLostFoundProvider);
    final hasUnreadSports = ref.watch(hasUnreadSportsAnyProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final titleColor = colorScheme.onSurface;
    final mutedColor = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    final isStudentView = ref.watch(studentViewModeProvider);
    final isClubHeadView = ref.watch(clubHeadViewModeProvider);

    final rolesState = ref.watch(rawUserRolesProvider).value;
    final isAdmin = rolesState?.isAdmin ?? false;
    final isSpecializedRep =
        (rolesState?.isTnpRep ?? false) ||
        (rolesState?.isSportsSec ?? false) ||
        (rolesState?.canOpenDeptNoticesDashboard ?? false);

    // Count how many role pills there would have been
    final roleEntries = _buildRoleEntries(context, ref, rolesState, colorScheme);
    final hasRoles = roleEntries.isNotEmpty;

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
                  ? (ref.watch(activeClubRoleTypeProvider) == 'core'
                      ? 'Core Member'
                      : 'Club Head')
                  : _getTitleForIndex(currentIndex),
              style: AppTextStyles.titleMedium.copyWith(color: titleColor),
            ),
          ],
        ),
        actions: [
          // ── Club Head view ─────────────────────────────────────────────
          if (isClubHeadView) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(clubHeadViewModeProvider.notifier).state = false;
                  ref.read(activeClubRoleTypeProvider.notifier).state = '';
                  ref.read(studentViewModeProvider.notifier).state = true;
                  context.go(AppRoutes.mainPage);
                },
                icon: Icon(Icons.switch_account_outlined, size: 15, color: mutedColor),
                label: Text(
                  'Student View',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: mutedColor),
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
                    child: Text(initial,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onPrimary)),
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
            // ── Single "Roles" pill — collapses all role buttons ──────────
            if (hasRoles)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: TextButton.icon(
                  onPressed: () => _showRolesSheet(
                    context,
                    ref,
                    rolesState,
                    colorScheme,
                    borderColor,
                    isStudentView,
                    isSpecializedRep,
                  ),
                  icon: Icon(Icons.badge_outlined,
                      size: 15,
                      color: isAdmin ? AppColors.danger : colorScheme.primary),
                  label: Text(
                    // Show the "most elevated" role name as the pill label
                    isAdmin
                        ? 'Admin'
                        : (rolesState?.isCouncilMember ?? false)
                            ? 'Council'
                            : (rolesState?.isDeptCouncilLead ?? false)
                                ? 'DR'
                                : (rolesState?.isCr ?? false)
                                    ? 'CR'
                                    : 'Roles',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isAdmin ? AppColors.danger : colorScheme.primary,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: isAdmin
                        ? AppColors.danger.withValues(alpha: 0.08)
                        : colorScheme.primary.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isAdmin
                            ? AppColors.danger.withValues(alpha: 0.3)
                            : colorScheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
              ),
            // Notifications
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text('$unreadCount',
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.bold)),
                backgroundColor: colorScheme.error,
                textColor: colorScheme.onError,
                child: Icon(Icons.notifications_outlined, color: titleColor),
              ),
              onPressed: () => context.push('/notifications'),
            ),
            // Profile avatar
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
                    child: Text(initial,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onPrimary)),
                  );
                },
                orElse: () =>
                    Icon(Icons.account_circle_outlined, color: titleColor),
              ),
              onPressed: () => context.push('/profile'),
            ),
            IconButton(
              tooltip: 'Settings',
              icon: Icon(Icons.settings_outlined, color: titleColor),
              onPressed: () => context.push('/settings'),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: DevRoleSwitcher(child: UpdateChecker(child: navigationShell)),
      bottomNavigationBar: isClubHeadView
          ? null
          : Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderColor, width: 1)),
                color: colorScheme.surface,
              ),
              child: NavigationBar(
                backgroundColor: colorScheme.surface,
                selectedIndex: currentIndex,
                onDestinationSelected: _onDestinationSelected,
                indicatorColor: colorScheme.primary.withValues(alpha: 0.12),
                shadowColor: Colors.transparent,
                destinations: [
                  NavigationDestination(
                    icon: _NavDotBadge(
                      showDot: hasUnreadClubs,
                      child: const Icon(Icons.groups_outlined),
                    ),
                    selectedIcon: _NavDotBadge(
                      showDot: hasUnreadClubs,
                      child: const Icon(Icons.groups),
                    ),
                    label: 'Clubs',
                  ),
                  NavigationDestination(
                    icon: _NavDotBadge(
                      showDot: hasUnreadAcademics,
                      child: const Icon(Icons.menu_book_outlined),
                    ),
                    selectedIcon: _NavDotBadge(
                      showDot: hasUnreadAcademics,
                      child: const Icon(Icons.menu_book),
                    ),
                    label: 'Academics',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: _NavDotBadge(
                      showDot: hasUnreadLostFound,
                      child: const Icon(Icons.find_in_page_outlined),
                    ),
                    selectedIcon: _NavDotBadge(
                      showDot: hasUnreadLostFound,
                      child: const Icon(Icons.find_in_page),
                    ),
                    label: 'Lost & Found',
                  ),
                  NavigationDestination(
                    icon: _NavDotBadge(
                      showDot: hasUnreadSports,
                      child: const Icon(Icons.sports_basketball_outlined),
                    ),
                    selectedIcon: _NavDotBadge(
                      showDot: hasUnreadSports,
                      child: const Icon(Icons.sports_basketball),
                    ),
                    label: 'Sports',
                  ),
                ],
              ),
            ),
    );
  }
}

class _NavDotBadge extends StatelessWidget {
  const _NavDotBadge({
    required this.showDot,
    required this.child,
  });

  final bool showDot;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: showDot,
      backgroundColor: Theme.of(context).colorScheme.error,
      child: child,
    );
  }
}

// ── Simple data class for role sheet entries ──────────────────────────────────
class _RoleEntry {
  const _RoleEntry({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}
