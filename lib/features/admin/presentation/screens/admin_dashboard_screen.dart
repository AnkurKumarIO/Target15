import 'package:college_buddy/core/widgets/content_width.dart';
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
import 'package:college_buddy/features/roles/presentation/widgets/dashboard_actions.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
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
          if (MediaQuery.sizeOf(context).width >= 620 &&
              MediaQuery.textScalerOf(context).scale(10) <= 13)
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

          const DashboardActions(),
        ],
        bottom: CampusTabs(scrollable: true, tabs: [
          for (final destination in _destinations)
            destination.tab(pendingCount),
        ]),
      ),
      body: ContentWidth.dashboard(
          child: DevRoleSwitcher(
        child: TabBarView(
          children: [
            CouncilOverviewTab(
              destinations: _destinations,
              pendingCount: pendingAsync.valueOrNull?.length,
            ),
            ..._pages.values,
          ],
        ),
      )),
    );
  }
}
