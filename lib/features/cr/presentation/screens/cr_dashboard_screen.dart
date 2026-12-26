import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dashboard_actions.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import '../../data/cr_providers.dart';
import '../widgets/dept_year_students_view.dart';
import 'cr_overview_tab.dart';

/// Dedicated dashboard for Class Representatives (CRs), matching the Student Council
/// dashboard UX while exposing Overview, Class Announcements, and Dept/Year Students.
class CrDashboardScreen extends ConsumerStatefulWidget {
  const CrDashboardScreen({super.key});

  @override
  ConsumerState<CrDashboardScreen> createState() => _CrDashboardScreenState();
}

class _CrDashboardScreenState extends ConsumerState<CrDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final hasCrAccess = !isStudentView && (rolesState?.isCr ?? false);

    if (rolesState != null && !hasCrAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutes.mainPage);
        }
      });
      return const Scaffold(
        body: LoadingView(),
      );
    }

    final cohort = ref.watch(crCohortProvider).valueOrNull;
    final classId = cohort?.classId ?? 'cls-cse-3a';
    final classPostsAsync = ref.watch(classPostsProvider(classId));

    final theme = Theme.of(context);

    return DevRoleSwitcher(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          titleSpacing: AppSpacing.md,
          title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('CR Dashboard',
                  style: AppTextStyles.titleLarge
                      .copyWith(fontWeight: FontWeight.w800))),
          actions: const [DashboardActions()],
          bottom: CampusTabs(controller: _tabController, tabs: const [
            Text('Overview'),
            Text('Announcements'),
            Text('Students')
          ]),
        ),
        body: ContentWidth.dashboard(
            child: TabBarView(
          controller: _tabController,
          children: [
            CrOverviewTab(
              onSwitchTab: (index) => _tabController.animateTo(index),
            ),
            GroupFeed(
              postsAsync: classPostsAsync,
              canPost: !isStudentView && (rolesState?.isCr ?? true),
              canDeleteAny: !isStudentView && (rolesState?.isCr ?? false),
              showMarkAsRead: isStudentView,
              showReadCount: !isStudentView,
              groupType: GroupType.classGroup,
              scopeId: cohort?.classId,
              emptyIcon: Icons.campaign_outlined,
              emptyTitle: 'No class announcements yet',
              emptySubtitle:
                  'Tap Post to share schedules, deadlines, links, or PDFs with your class.',
            ),
            const DeptYearStudentsBody(),
          ],
        )),
      ),
    );
  }
}
