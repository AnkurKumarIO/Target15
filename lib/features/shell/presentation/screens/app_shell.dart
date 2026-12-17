import 'package:college_buddy/core/widgets/app_logo.dart';
import 'package:material_ui/material_ui.dart';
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

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _isEndDrawerOpen = false;

  void _onDestinationSelected(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  void _openClubDashboard(
      BuildContext context, WidgetRef ref, String role, List<String> ids) {
    final location = AppRoutes.clubEntry(ids);
    ref.read(studentViewModeProvider.notifier).state = false;
    ref.read(activeClubRoleTypeProvider.notifier).state = role;
    ref.read(clubHeadViewModeProvider.notifier).state = true;
    ref.read(activeDashboardProvider.notifier).state = location;
    context.go(location);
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
        return 'Sports';
      case 4:
        return 'My Profile';
      default:
        return 'College Buddy';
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

    if (!(rolesState?.isAdmin ?? false) &&
        (rolesState?.isCouncilMember ?? false)) {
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

    if (!(rolesState?.isAdmin ?? false) &&
        (rolesState?.isDeptCouncilLead ?? false)) {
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

    if (!(rolesState?.isAdmin ?? false) &&
        (rolesState?.isStudentMentor ?? false)) {
      entries.add(_RoleEntry(
        icon: Icons.supervisor_account_outlined,
        label: 'Mentor Dashboard',
        color: colorScheme.primary,
        onTap: () {
          ref.read(studentViewModeProvider.notifier).state = false;
          context.go(AppRoutes.mentorDashboard);
        },
      ));
    }

    if (rolesState != null && rolesState.clubsLedBy.isNotEmpty) {
      entries.add(_RoleEntry(
        icon: Icons.workspace_premium_outlined,
        label: 'Club Head Dashboard',
        color: colorScheme.primary,
        onTap: () =>
            _openClubDashboard(context, ref, 'head', rolesState.clubsLedBy),
      ));
    }

    if (rolesState != null && rolesState.coreManagedClubIds.isNotEmpty) {
      entries.add(_RoleEntry(
        icon: Icons.group_add_outlined,
        label: 'Core Member Dashboard',
        color: colorScheme.primary,
        onTap: () => _openClubDashboard(
            context, ref, 'core', rolesState.coreManagedClubIds),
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
    bool hasAnyRole,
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
              if (hasAnyRole && !isStudentView) ...[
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
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final currentIndex = widget.navigationShell.currentIndex;
    if (ref.read(activeShellBranchProvider) != currentIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(activeShellBranchProvider.notifier).state = currentIndex;
      });
    }
    final hasUnreadClubs = ref.watch(hasUnreadClubsAnyProvider);
    final hasUnreadAcademics = ref.watch(hasUnreadAcademicsAnyProvider);
    final hasUnreadLostFound = ref.watch(hasUnreadLostFoundProvider);
    final hasUnreadSports = ref.watch(hasUnreadSportsAnyProvider);
    final hasUnreadMentorship = ref.watch(hasUnreadMentorshipProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final titleColor = colorScheme.onSurface;
    final mutedColor = colorScheme.onSurfaceVariant;

    final borderColor = AppColors.adaptiveBorder(brightness);

    final isStudentView = ref.watch(studentViewModeProvider);
    final isClubHeadView = ref.watch(clubHeadViewModeProvider);

    final rolesState = ref.watch(rawUserRolesProvider).asData?.value;
    final isAdmin = rolesState?.isAdmin ?? false;

    // Count how many role pills there would have been
    final roleEntries =
        _buildRoleEntries(context, ref, rolesState, colorScheme);
    final hasRoles = roleEntries.isNotEmpty;

    final shouldReturnHomeOnBack =
        !isClubHeadView && currentIndex != 2 && !_isEndDrawerOpen;

    return PopScope(
        canPop: !shouldReturnHomeOnBack,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop &&
              !isClubHeadView &&
              currentIndex != 2 &&
              !_isEndDrawerOpen) {
            _onDestinationSelected(2);
          }
        },
        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          onEndDrawerChanged: (isOpen) {
            if (mounted && _isEndDrawerOpen != isOpen) {
              setState(() => _isEndDrawerOpen = isOpen);
            }
          },
          appBar: AppBar(
            backgroundColor: theme.scaffoldBackgroundColor,
            elevation: 0,
            title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!isClubHeadView && currentIndex == 2) ...[
                    const AppLogo(width: 46),
                    const SizedBox(width: 10)
                  ],
                  Text(
                      isClubHeadView && currentIndex != 4
                          ? (ref.watch(activeClubRoleTypeProvider) == 'core'
                              ? 'Core Member'
                              : 'Club Head')
                          : currentIndex == 2
                              ? 'College Buddy'
                              : _getTitleForIndex(currentIndex),
                      style: AppTextStyles.titleLarge.copyWith(
                          color: titleColor, fontWeight: FontWeight.w800)),
                ])),
            actions: [
              // ── Club Head view ─────────────────────────────────────────────
              if (isClubHeadView) ...[
                const StudentViewButton(),
                Builder(
                  builder: (menuCtx) => IconButton(
                    tooltip: 'Menu',
                    icon: _NavDotBadge(
                        showDot: hasUnreadLostFound,
                        child: Icon(Icons.menu, color: titleColor)),
                    onPressed: () => Scaffold.of(menuCtx).openEndDrawer(),
                  ),
                ),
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
                        hasRoles,
                      ),
                      icon: Icon(Icons.badge_outlined,
                          size: 15,
                          color:
                              isAdmin ? AppColors.danger : colorScheme.primary),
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
                                        : (rolesState?.isStudentMentor ?? false)
                                            ? 'Mentor'
                                            : 'Roles',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color:
                              isAdmin ? AppColors.danger : colorScheme.primary,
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
                    child:
                        Icon(Icons.notifications_outlined, color: titleColor),
                  ),
                  onPressed: () => context.push('/notifications'),
                ),
                Builder(
                  builder: (menuCtx) => IconButton(
                    tooltip: 'Menu',
                    icon: _NavDotBadge(
                        showDot: hasUnreadLostFound,
                        child: Icon(Icons.menu, color: titleColor)),
                    onPressed: () => Scaffold.of(menuCtx).openEndDrawer(),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          endDrawer: Drawer(
            backgroundColor: colorScheme.surface,
            surfaceTintColor: Colors.transparent,
            shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.horizontal(left: Radius.circular(20))),
            child: SafeArea(
              child: Column(
                children: [
                  // User header
                  Container(
                    width: double.infinity,
                    padding: AppSpacing.paddingMd,
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: borderColor)),
                    ),
                    child: profileAsync.maybeWhen(
                      data: (profile) {
                        final fullName =
                            (profile?.fullName?.isNotEmpty ?? false)
                                ? profile!.fullName!
                                : 'College Buddy';
                        final email = profile?.email ?? '';
                        final initial = fullName
                            .trim()
                            .split(RegExp(r'\s+'))
                            .where((part) => part.isNotEmpty)
                            .take(2)
                            .map((part) => part.characters.first)
                            .join()
                            .toUpperCase();
                        return Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor:
                                  AppColors.navigationHighlight(brightness),
                              child: Text(
                                initial,
                                style: AppTextStyles.titleMedium.copyWith(
                                  color: AppColors.accentInk(brightness),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            AppSpacing.gapW12,
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: titleColor,
                                    ),
                                  ),
                                  if (email.isNotEmpty)
                                    Text(
                                      email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: mutedColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                      orElse: () => Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor:
                                AppColors.navigationHighlight(brightness),
                            child: Icon(
                              Icons.person_outline,
                              color: AppColors.accentInk(brightness),
                            ),
                          ),
                          AppSpacing.gapW12,
                          Text(
                            'College Buddy',
                            style: AppTextStyles.titleMedium.copyWith(
                              color: titleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Main features list
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Column(
                        children: [
                          _DrawerNavTile(
                            icon: Icons.groups_outlined,
                            selectedIcon: Icons.groups,
                            label: 'Clubs',
                            selected: currentIndex == 0,
                            showDot: hasUnreadClubs,
                            onTap: () {
                              Navigator.of(context).pop();
                              _onDestinationSelected(0);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.menu_book_outlined,
                            selectedIcon: Icons.menu_book,
                            label: 'Academics',
                            selected: currentIndex == 1,
                            showDot: hasUnreadAcademics,
                            onTap: () {
                              Navigator.of(context).pop();
                              _onDestinationSelected(1);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.home_outlined,
                            selectedIcon: Icons.home,
                            label: 'Home',
                            selected: currentIndex == 2,
                            onTap: () {
                              Navigator.of(context).pop();
                              _onDestinationSelected(2);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.sports_basketball_outlined,
                            selectedIcon: Icons.sports_basketball,
                            label: 'Sports',
                            selected: currentIndex == 3,
                            showDot: hasUnreadSports,
                            onTap: () {
                              Navigator.of(context).pop();
                              _onDestinationSelected(3);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.find_in_page_outlined,
                            selectedIcon: Icons.find_in_page,
                            label: 'Lost & Found',
                            showDot: hasUnreadLostFound,
                            onTap: () {
                              Navigator.of(context).pop();
                              context.push(AppRoutes.lostFound);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.account_balance_outlined,
                            selectedIcon: Icons.account_balance,
                            label: 'Student Council',
                            onTap: () {
                              Navigator.of(context).pop();
                              context.push(AppRoutes.studentCouncilDirectory);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.supervisor_account_outlined,
                            selectedIcon: Icons.supervisor_account,
                            label: 'My Mentor',
                            showDot: hasUnreadMentorship,
                            onTap: () {
                              Navigator.of(context).pop();
                              context.push(AppRoutes.mentorship);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.event_available_outlined,
                            selectedIcon: Icons.event_available,
                            label: 'Attendance Tracker',
                            onTap: () {
                              Navigator.of(context).pop();
                              context.push(AppRoutes.attendanceTracker);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.notifications_active_outlined,
                            selectedIcon: Icons.notifications_active,
                            label: 'Set reminders',
                            onTap: () {
                              Navigator.of(context).pop();
                              context.push(AppRoutes.setReminders);
                            },
                          ),
                          _DrawerNavTile(
                            icon: Icons.person_outline,
                            selectedIcon: Icons.person,
                            label: 'Profile',
                            selected: currentIndex == 4,
                            onTap: () {
                              Navigator.of(context).pop();
                              _onDestinationSelected(4);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.settings_outlined, color: titleColor),
                    title: Text(
                      'Settings',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: titleColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(AppRoutes.settings);
                    },
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.logout_rounded,
                      color: AppColors.adaptiveDanger(brightness),
                    ),
                    title: Text(
                      'Log Out',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.adaptiveDanger(brightness),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      confirmAndSignOut(context, ref);
                    },
                  ),
                  AppSpacing.gapH8,
                ],
              ),
            ),
          ),
          body: DevRoleSwitcher(child: widget.navigationShell),
          bottomNavigationBar: isClubHeadView
              ? null
              : SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.sm,
                      AppSpacing.xxs,
                      AppSpacing.sm,
                      AppSpacing.xs,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusXl),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha:
                                  brightness == Brightness.dark ? 0.35 : 0.08,
                            ),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusXl),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusXl - 1),
                        child: MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          removeBottom: true,
                          child: NavigationBar(
                            backgroundColor: colorScheme.surface,
                            selectedIndex: currentIndex,
                            onDestinationSelected: _onDestinationSelected,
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
                                  showDot: hasUnreadSports,
                                  child: const Icon(
                                    Icons.sports_basketball_outlined,
                                  ),
                                ),
                                selectedIcon: _NavDotBadge(
                                  showDot: hasUnreadSports,
                                  child: const Icon(Icons.sports_basketball),
                                ),
                                label: 'Sports',
                              ),
                              const NavigationDestination(
                                icon: Icon(Icons.person_outline),
                                selectedIcon: Icon(Icons.person),
                                label: 'Profile',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ));
  }
}

class _DrawerNavTile extends StatelessWidget {
  const _DrawerNavTile({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.showDot = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = selected
        ? AppColors.accentInk(colorScheme.brightness)
        : colorScheme.onSurface;
    return ListTile(
      selected: selected,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selectedTileColor: AppColors.navigationHighlight(colorScheme.brightness),
      leading: _NavDotBadge(
        showDot: showDot,
        child: Icon(selected ? selectedIcon : icon, color: foreground),
      ),
      title: Text(
        label,
        style: AppTextStyles.bodyMedium.copyWith(
          color: foreground,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      onTap: onTap,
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
