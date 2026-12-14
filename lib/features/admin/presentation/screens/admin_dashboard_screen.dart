import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import '../../../council/presentation/screens/council_clubs_tab.dart';
import '../../../council/presentation/screens/council_departments_tab.dart';
import '../../../council/presentation/screens/council_members_tab.dart';
import '../../../council/presentation/screens/council_overview_tab.dart';
import '../../../main_page/presentation/screens/council_approvals_screen.dart'
    show CouncilApprovalsBody;
import '../../data/admin_providers.dart';
import 'admin_users_tab.dart';
import 'admin_settings_tab.dart';
import 'admin_structure_tab.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  static const _tabLabels = [
    'Overview',
    'Approvals',
    'Departments',
    'Clubs',
    'SC Members',
    'Users',
    'Structure',
    'Settings',
  ];

  static const _tabIcons = [
    Icons.dashboard_outlined,
    Icons.pending_actions_outlined,
    Icons.business_outlined,
    Icons.groups_outlined,
    Icons.how_to_reg_outlined,
    Icons.manage_accounts_outlined,
    Icons.account_tree_outlined,
    Icons.settings_outlined,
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
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    if (rolesState != null && (isStudentView || !rolesState.isAdmin)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.mainPage);
      });
      return const Scaffold(
        body: LoadingView(),
      );
    }

    final theme         = Theme.of(context);
    final colorScheme   = theme.colorScheme;
    final brightness    = theme.brightness;
    final textPrimary   = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor   = AppColors.adaptiveBorder(brightness);
    final profileAsync  = ref.watch(currentProfileProvider);
    final unreadCount   = ref.watch(unreadNotificationsCountProvider);
    final pendingAsync  = ref.watch(pendingApprovalsProvider);
    final pendingCount  = pendingAsync.value?.length ?? 0;
    final statsAsync    = ref.watch(adminStatsProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'ADMIN',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: AppColors.danger,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'System Console',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.primary,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            Text(
              'Dashboard',
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
          ],
        ),
        actions: [
          // Quick stats pill (shown on wider layouts so mobile AppBar stays roomy)
          if (MediaQuery.sizeOf(context).width >= 440)
            statsAsync.maybeWhen(
              data: (s) => Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color:
                          colorScheme.primary.withValues(alpha: 0.2)),
                ),
                child: Text(
                  '${s.totalStudents} students  •  '
                  '${s.onboardingRate.toStringAsFixed(0)}% onboarded',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              orElse: () => const SizedBox.shrink(),
            ),

          // Switch to normal student view
          const StudentViewButton(),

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
                  Icon(Icons.notifications_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.notifications),
          ),

          // Sign Out
          const SignOutIconButton(),

          // Profile
          IconButton(
            tooltip: 'Profile',
            icon: profileAsync.maybeWhen(
              data: (profile) {
                final initial =
                    (profile?.fullName?.isNotEmpty ?? false)
                        ? profile!.fullName![0].toUpperCase()
                        : 'A';
                return CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.danger,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                );
              },
              orElse: () => Icon(Icons.account_circle_outlined,
                  color: textPrimary),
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
              controller:    _tabs,
              isScrollable:  true,
              tabAlignment:  TabAlignment.start,
              labelColor:    colorScheme.primary,
              unselectedLabelColor: textSecondary,
              indicatorColor: colorScheme.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600),
              unselectedLabelStyle:
                  const TextStyle(fontSize: 12),
              tabs: List.generate(_tabLabels.length, (i) {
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
      body: DevRoleSwitcher(
        child: TabBarView(
          controller: _tabs,
          children: const [
            CouncilOverviewTab(),    // 0 — Overview (reused)
            CouncilApprovalsBody(),  // 1 — Approvals (reused)
            CouncilDepartmentsTab(), // 2 — Departments (reused)
            CouncilClubsTab(),       // 3 — Clubs (reused)
            CouncilMembersTab(),     // 4 — SC Members (reused)
            AdminUsersTab(),         // 5 — All Users ★ admin-only
            AdminStructureTab(),     // 6 — Dept & Class structure ★ admin-only
            AdminSettingsTab(),      // 7 — Platform settings ★ admin-only
          ],
        ),
      ),
    );
  }
}
