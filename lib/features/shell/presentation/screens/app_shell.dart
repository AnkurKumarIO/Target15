import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../../../notifications/presentation/notifications_controller.dart';
import '../../../profile/presentation/profile_controller.dart';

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
    final titleColor = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'College Buddy',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              _getTitleForIndex(currentIndex),
              style: AppTextStyles.titleMedium.copyWith(color: titleColor),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text(
                '$unreadCount',
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
              backgroundColor: AppColors.danger,
              child: const Icon(Icons.notifications_outlined, color: AppColors.white),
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
                  backgroundColor: AppColors.white,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.background,
                    ),
                  ),
                );
              },
              orElse: () => const Icon(Icons.account_circle_outlined, color: AppColors.white),
            ),
            onPressed: () => context.push('/profile'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined, color: AppColors.white),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
          color: AppColors.surface,
        ),
        child: NavigationBar(
          backgroundColor: AppColors.surface,
          selectedIndex: currentIndex,
          onDestinationSelected: _onDestinationSelected,
          indicatorColor: AppColors.white.withValues(alpha: 0.12),
          shadowColor: Colors.transparent,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.groups_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.groups, color: AppColors.white),
              label: 'Clubs',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.menu_book, color: AppColors.white),
              label: 'Academics',
            ),
            NavigationDestination(
              icon: Icon(Icons.home_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.home, color: AppColors.white),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.find_in_page_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.find_in_page, color: AppColors.white),
              label: 'Lost & Found',
            ),
            NavigationDestination(
              icon: Icon(Icons.sports_basketball_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.sports_basketball, color: AppColors.white),
              label: 'Sports',
            ),
          ],
        ),
      ),
    );
  }
}
