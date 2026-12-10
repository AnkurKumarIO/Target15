import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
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
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final hasCrAccess = !isStudentView && (rolesState?.isCr ?? false);

    if (rolesState != null && !hasCrAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutes.mainPage);
        }
      });
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final profile = ref.watch(currentProfileProvider).value;
    final cohort = ref.watch(crCohortProvider).value;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final classId = cohort?.classId ?? 'cls-cse-3a';
    final classPostsAsync = ref.watch(classPostsProvider(classId));

    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final primaryColor = AppColors.adaptivePrimary(brightness);
    final mutedColor = AppColors.adaptiveTextMuted(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    final subtitle = cohort?.hasDeptAndYear == true
        ? cohort!.classDisplayLabel
        : 'Class Representative';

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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'CR Dashboard',
                style: AppTextStyles.titleLarge.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              Text(
                subtitle,
                style: AppTextStyles.labelSmall.copyWith(color: mutedColor),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: () {
                  ref.read(studentViewModeProvider.notifier).state = true;
                  context.go(AppRoutes.mainPage);
                },
                icon: Icon(
                  Icons.person_outline_rounded,
                  size: 16,
                  color: infoColor,
                ),
                label: Text(
                  'Student Mode',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: infoColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.mainPage),
              icon: Icon(Icons.home_outlined, size: 17, color: primaryColor),
              label: Text(
                'Campus',
                style: AppTextStyles.labelSmall.copyWith(
                  color: primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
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
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: GestureDetector(
                onTap: () => context.push(AppRoutes.profile),
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor:
                      AppColors.adaptiveSurfaceVariant(brightness),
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
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              child: TabBar(
                controller: _tabController,
                labelColor: primaryColor,
                unselectedLabelColor: mutedColor,
                indicatorColor: primaryColor,
                indicatorWeight: 2.5,
                labelStyle: AppTextStyles.labelMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(text: 'Overview'),
                  Tab(text: 'Announcements'),
                  Tab(text: 'Students'),
                ],
              ),
            ),
          ),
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
