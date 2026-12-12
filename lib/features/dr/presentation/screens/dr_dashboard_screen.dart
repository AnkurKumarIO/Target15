import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import '../../data/dr_providers.dart';
import 'dr_class_reps_tab.dart';
import 'dr_coordinators_tab.dart';
import 'dr_overview_tab.dart';

/// Department Representative (DR / ADR) management dashboard, modeled after the
/// Student Council dashboard with seamless switching to normal Student View.
class DrDashboardScreen extends ConsumerStatefulWidget {
  const DrDashboardScreen({super.key});

  @override
  ConsumerState<DrDashboardScreen> createState() => _DrDashboardScreenState();
}

class _DrDashboardScreenState extends ConsumerState<DrDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  static const _tabLabels = [
    'Overview',
    'CRs & ACRs',
    'TnP & Sports',
    'Dept Notices',
  ];

  static const _tabIcons = [
    Icons.dashboard_outlined,
    Icons.how_to_reg_outlined,
    Icons.groups_outlined,
    Icons.campaign_outlined,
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
    final hasDrAccess =
        !isStudentView && (rolesState?.isDeptCouncilLead ?? false);

    if (rolesState != null && !hasDrAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutes.mainPage);
        }
      });
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final scopeAsync = ref.watch(drScopeProvider);
    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final deptCode = scopeAsync.value?.departmentCode;

    return DevRoleSwitcher(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deptCode != null ? 'Dept Rep · $deptCode' : 'Department Rep',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.primary,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'DR Dashboard',
                style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.mainPage),
              icon: Icon(
                Icons.switch_account_outlined,
                size: 16,
                color: textSecondary,
              ),
              label: Text(
                'Student View',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
            ),
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text(
                  '$unreadCount',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                backgroundColor: colorScheme.error,
                textColor: colorScheme.onError,
                child: Icon(Icons.notifications_outlined, color: textPrimary),
              ),
              onPressed: () => context.push(AppRoutes.notifications),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => context.push(AppRoutes.profile),
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.15),
                  child: Text(
                    profileAsync.value?.fullName?.isNotEmpty == true
                        ? profileAsync.value!.fullName![0].toUpperCase()
                        : 'D',
                    style: TextStyle(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: Column(
              children: [
                TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: colorScheme.primary,
                  unselectedLabelColor: textSecondary,
                  indicatorColor: colorScheme.primary,
                  indicatorWeight: 2.5,
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.normal,
                  ),
                  tabs: List.generate(_tabLabels.length, (i) {
                    return Tab(
                      height: 44,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_tabIcons[i], size: 15),
                          const SizedBox(width: 5),
                          Text(_tabLabels[i]),
                        ],
                      ),
                    );
                  }),
                ),
                Divider(height: 1, color: borderColor),
              ],
            ),
          ),
        ),
        body: scopeAsync.when(
          loading: () => const LoadingView(message: 'Loading department scope...'),
          error: (e, _) => ErrorView(
            message: 'Could not load DR dashboard: $e',
            onRetry: () => ref.invalidate(drScopeProvider),
          ),
          data: (scope) {
            if (scope == null) {
              return const EmptyView(
                icon: Icons.business_outlined,
                title: 'No department assigned',
                subtitle:
                    'Ask Student Council or Admin to assign you as DR for your department.',
              );
            }

            final deptPostsAsync =
                ref.watch(departmentPostsProvider(scope.departmentId));

            return TabBarView(
              controller: _tabs,
              children: [
                DrOverviewTab(
                  scope: scope,
                  onSwitchTab: (idx) => _tabs.animateTo(idx),
                ),
                DrClassRepsTab(scope: scope),
                DrCoordinatorsTab(scope: scope),
                GroupFeed(
                  postsAsync: deptPostsAsync,
                  canPost: !isStudentView && scope.canPost,
                  groupType: GroupType.department,
                  scopeId: scope.departmentId,
                  emptyIcon: Icons.campaign_outlined,
                  emptyTitle: 'No department notices yet',
                  emptySubtitle:
                      'Tap Post to publish a notice visible to all ${scope.departmentCode} students under Academics -> Department.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
