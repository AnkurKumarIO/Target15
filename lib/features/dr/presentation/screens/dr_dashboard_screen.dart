import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import '../../data/dr_providers.dart';
import 'dr_council_messages_tab.dart';
import 'dr_department_council_tab.dart';
import 'dr_overview_tab.dart';
import 'dr_mentorship_tab.dart';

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
    'Dept Council',
    'Notices',
    'Council Messages',
    'Mentorship',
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
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final hasDrAccess =
        !isStudentView && (rolesState?.isDeptCouncilLead ?? false);

    if (rolesState != null && !hasDrAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutes.mainPage);
        }
      });
      return const Scaffold(
        body: LoadingView(),
      );
    }

    final scopesAsync = ref.watch(drScopesProvider);
    final scopeAsync = ref.watch(drScopeProvider);
    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final scopes = scopesAsync.valueOrNull ?? const [];
    final activeScope = scopeAsync.valueOrNull;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    return DevRoleSwitcher(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
            backgroundColor: theme.scaffoldBackgroundColor,
            elevation: 0,
            automaticallyImplyLeading: false,
            title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('DR Dashboard',
                    style: AppTextStyles.titleLarge.copyWith(
                        color: textPrimary, fontWeight: FontWeight.w800))),
            actions: [
              StudentViewButton(
                  compact: MediaQuery.sizeOf(context).width < 396),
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
              const SignOutIconButton(),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GestureDetector(
                  onTap: () => context.push(AppRoutes.profileView),
                  child: CircleAvatar(
                    radius: 15,
                    backgroundColor:
                        colorScheme.primary.withValues(alpha: 0.15),
                    child: Text(
                      profileAsync.valueOrNull?.fullName?.isNotEmpty == true
                          ? profileAsync.valueOrNull!.fullName![0].toUpperCase()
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
                preferredSize: Size.fromHeight(scopes.length > 1 ? 104 : 60),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (scopes.length > 1 && activeScope != null)
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md, vertical: 4),
                          scrollDirection: Axis.horizontal,
                          itemCount: scopes.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final s = scopes[index];
                            final selected =
                                s.departmentId == activeScope.departmentId;
                            return ChoiceChip(
                              label: Text(s.departmentCode),
                              selected: selected,
                              onSelected: (_) {
                                ref
                                    .read(selectedDrDepartmentIdProvider
                                        .notifier)
                                    .state = s.departmentId;
                              },
                            );
                          },
                        ),
                      ),
                    CampusTabs(
                        controller: _tabs,
                        scrollable: true,
                        tabs: [for (final label in _tabLabels) Text(label)]),
                  ],
                ))),
        body: scopeAsync.when(
          loading: () =>
              const LoadingView(message: 'Loading department scope...'),
          error: (e, _) => ErrorView(
            message:
                AppErrorHandler.message(e, 'We couldn’t load your dashboard.'),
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
                DrDepartmentCouncilTab(scope: scope),
                GroupFeed(
                  postsAsync: deptPostsAsync,
                  canPost: !isStudentView && scope.canPost,
                  showMarkAsRead: isStudentView,
                  showReadCount: !isStudentView,
                  groupType: GroupType.department,
                  scopeId: scope.departmentId,
                  emptyIcon: Icons.campaign_outlined,
                  emptyTitle: 'No department notices yet',
                  emptySubtitle:
                      'Tap Post to publish a notice visible to all ${scope.departmentCode} students under Academics -> Department.',
                ),
                const DrCouncilMessagesTab(),
                DrMentorshipTab(key: ValueKey(scope.departmentId), scope: scope),
              ],
            );
          },
        ),
      ),
    );
  }
}
