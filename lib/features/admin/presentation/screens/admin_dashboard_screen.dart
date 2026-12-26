import 'package:college_buddy/features/council/presentation/widgets/institute_destination.dart';
import 'admin_health_tab.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_feed_tab.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/moderation_tab.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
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
import 'admin_admins_tab.dart';
import 'admin_announcements_tab.dart';
import 'admin_feedback_tabs.dart';
import '../../../council/presentation/screens/council_mentors_tab.dart';
import 'admin_users_tab.dart';
import 'admin_team_tab.dart';
import 'admin_settings_tab.dart';
import 'admin_structure_tab.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  static const _pages = <InstituteDestination, Widget>{
    InstituteDestination.feed: MainFeedTab(),
    InstituteDestination.approvals: CouncilApprovalsBody(),
    InstituteDestination.departments:
        CouncilDepartmentsTab(confirmActions: true),
    InstituteDestination.mentors: CouncilMentorsTab(),
    InstituteDestination.clubs: CouncilClubsTab(confirmActions: true),
    InstituteDestination.announcements: AdminAnnouncementsTab(),
    InstituteDestination.members: CouncilMembersTab(),
    InstituteDestination.admins: AdminAdminsTab(),
    InstituteDestination.users: AdminUsersTab(),
    InstituteDestination.structure: AdminStructureTab(),
    InstituteDestination.settings: AdminSettingsTab(),
    InstituteDestination.moderation: ModerationTab(),
    InstituteDestination.team: AdminTeamTab(),
    InstituteDestination.reviews: AdminReviewsTab(),
    InstituteDestination.reports: AdminProblemReportsTab(),
    InstituteDestination.health: AdminHealthTab(),
  };
  static final _destinations = [InstituteDestination.overview, ..._pages.keys];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: _destinations.length,
      child: _dashboard(context, ref),
    );
  }

  Widget _dashboard(BuildContext context, WidgetRef ref) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    if (rolesState != null && (isStudentView || !rolesState.isAdmin)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(AppRoutes.mainPage);
      });
      return const Scaffold(
        body: LoadingView(),
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);

    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final pendingAsync = ref.watch(pendingApprovalsProvider);
    final pendingCount = pendingAsync.valueOrNull?.length ?? 0;
    final statsAsync = ref.watch(adminStatsProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Admin Dashboard',
                style: AppTextStyles.titleLarge
                    .copyWith(fontWeight: FontWeight.w800))),
        actions: [
          // Quick stats pill (shown on wider layouts so mobile AppBar stays roomy)
          if (MediaQuery.sizeOf(context).width >= 620)
            statsAsync.maybeWhen(
              data: (s) => Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.2)),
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
          StudentViewButton(compact: MediaQuery.sizeOf(context).width < 430),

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
              child: Icon(Icons.notifications_outlined, color: textPrimary),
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
                final initial = (profile?.fullName?.isNotEmpty ?? false)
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
              orElse: () =>
                  Icon(Icons.account_circle_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.profileView),
          ),
          const SizedBox(width: 8),
        ],
        bottom: CampusTabs(scrollable: true, tabs: [
          for (final destination in _destinations)
            destination.tab(pendingCount),
        ]),
      ),
      body: DevRoleSwitcher(
        child: TabBarView(
          children: [
            CouncilOverviewTab(
              destinations: _destinations,
              pendingCount: pendingAsync.valueOrNull?.length,
            ),
            ..._pages.values,
          ],
        ),
      ),
    );
  }
}
