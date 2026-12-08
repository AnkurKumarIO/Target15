import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/screens/council_approvals_screen.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'council_clubs_tab.dart';
import 'council_departments_tab.dart';
import 'council_overview_tab.dart';

class CouncilDashboardScreen extends ConsumerStatefulWidget {
  const CouncilDashboardScreen({super.key});

  @override
  ConsumerState<CouncilDashboardScreen> createState() =>
      _CouncilDashboardScreenState();
}

class _CouncilDashboardScreenState
    extends ConsumerState<CouncilDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  static const _tabLabels = [
    'Overview',
    'Approvals',
    'Departments',
    'Clubs',
  ];

  static const _tabIcons = [
    Icons.dashboard_outlined,
    Icons.pending_actions_outlined,
    Icons.business_outlined,
    Icons.groups_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _tabLabels.length, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final pendingAsync = ref.watch(pendingApprovalsProvider);
    final pendingCount = pendingAsync.value?.length ?? 0;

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
              'Student Council',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: colorScheme.primary,
                letterSpacing: 0.5,
              ),
            ),
            Text(
              'Dashboard',
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
          ],
        ),
        actions: [
          // Switch to student view
          TextButton.icon(
            onPressed: () => context.go(AppRoutes.mainPage),
            icon: Icon(Icons.switch_account_outlined,
                size: 16, color: textSecondary),
            label: Text(
              'Campus View',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ),

          // Notifications
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text(
                '$unreadCount',
                style: const TextStyle(
                    fontSize: 10, fontWeight: FontWeight.bold),
              ),
              backgroundColor: colorScheme.error,
              textColor: colorScheme.onError,
              child: Icon(Icons.notifications_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.notifications),
          ),

          // Profile avatar
          IconButton(
            tooltip: 'Profile',
            icon: profileAsync.maybeWhen(
              data: (profile) {
                final initial = (profile?.fullName?.isNotEmpty ?? false)
                    ? profile!.fullName![0].toUpperCase()
                    : 'C';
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
                  Icon(Icons.account_circle_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.profile),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: borderColor, width: 1)),
            ),
            child: TabBar(
              controller: _tabs,
              labelColor: colorScheme.primary,
              unselectedLabelColor: textSecondary,
              indicatorColor: colorScheme.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600),
              unselectedLabelStyle: const TextStyle(fontSize: 12),
              tabs: List.generate(_tabLabels.length, (i) {
                // Show pending badge on Approvals tab
                final showBadge = i == 1 && pendingCount > 0;
                return Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_tabIcons[i], size: 15),
                      const SizedBox(width: 5),
                      Text(_tabLabels[i]),
                      if (showBadge) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$pendingCount',
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          CouncilOverviewTab(),
          // Embed the existing CouncilApprovalsScreen directly —
          // it has its own scaffold-less body content, so we wrap it in a Scaffold
          // with no AppBar to give it a surface.
          _ApprovalsTabWrapper(),
          CouncilDepartmentsTab(),
          CouncilClubsTab(),
        ],
      ),
    );
  }
}

/// Thin wrapper that embeds CouncilApprovalsScreen body without its AppBar,
/// since the dashboard already provides the chrome.
class _ApprovalsTabWrapper extends ConsumerWidget {
  const _ApprovalsTabWrapper();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Re-use the screen but as a plain widget — just drop in the body.
    return const CouncilApprovalsScreen();
  }
}
