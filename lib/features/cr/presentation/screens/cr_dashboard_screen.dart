import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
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

    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final cohort = ref.watch(crCohortProvider).valueOrNull;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final classId = cohort?.classId ?? 'cls-cse-3a';
    final classPostsAsync = ref.watch(classPostsProvider(classId));

    final theme = Theme.of(context);
    final brightness = theme.brightness;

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
          actions: [
            StudentViewButton(compact: MediaQuery.sizeOf(context).width < 430),
            IconButton(
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text('$unreadCount'),
                child: Icon(
                  Icons.notifications_none_rounded,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              onPressed: () => context.push(AppRoutes.notifications),
            ),
            const SignOutIconButton(),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: GestureDetector(
                onTap: () => context.push(AppRoutes.profileView),
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: AppColors.adaptiveSurfaceVariant(brightness),
                  child: Text(
                    (profile?.fullName?.isNotEmpty == true)
                        ? profile!.fullName![0].toUpperCase()
                        : 'C',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
          bottom: CampusTabs(controller: _tabController, tabs: const [
            Text('Overview'),
            Text('Announcements'),
            Text('Students')
          ]),
        ),
        body: TabBarView(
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
        ),
      ),
    );
  }
}
