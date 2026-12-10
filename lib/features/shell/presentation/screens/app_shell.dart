import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../../../notifications/presentation/notifications_controller.dart';
import '../../../profile/presentation/profile_controller.dart';
import '../../../roles/presentation/role_provider.dart';
import '../../../roles/presentation/widgets/dev_role_switcher.dart';
import '../../../update/presentation/update_checker.dart';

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
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final isAdmin = rolesState?.isAdmin ?? false;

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
              _getTitleForIndex(currentIndex),
              style: AppTextStyles.titleMedium.copyWith(color: titleColor),
            ),
          ],
        ),
        actions: [
          // Admin console shortcut — only visible to admins
          if (isAdmin)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () => context.go(AppRoutes.adminDashboard),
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
                onPressed: () => context.go(AppRoutes.councilDashboard),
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
          // CR dashboard shortcut — visible to Class Representatives when not in Student Mode
          if (!isAdmin && !(rolesState?.isCouncilMember ?? false) && (rolesState?.isCr ?? false))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: TextButton.icon(
                onPressed: () => context.go(AppRoutes.crDashboard),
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
        ],
      ),
      body: DevRoleSwitcher(child: UpdateChecker(child: navigationShell)),
      bottomNavigationBar: Container(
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
