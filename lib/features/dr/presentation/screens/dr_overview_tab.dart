import 'package:college_buddy/core/widgets/dashboard_grid.dart';
import 'package:college_buddy/core/constants/campus_accent.dart';
import 'package:college_buddy/core/widgets/dashboard_cards.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';

class DrOverviewTab extends ConsumerWidget {
  const DrOverviewTab({
    super.key,
    required this.scope,
    required this.onSwitchTab,
  });

  final DrScopeInfo scope;
  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(drRosterProvider);
    final postsAsync = ref.watch(departmentPostsProvider(scope.departmentId));
    final brightness = Theme.of(context).brightness;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final infoColor = CampusAccent.academic.ink(brightness);
    final placement = CampusAccent.placement.ink(brightness);

    final stats = ref.watch(drDeptStudentsStatsProvider);
    final roster = rosterAsync.valueOrNull;
    final crCount = roster?.totalClassRepsAssigned ?? 0;
    final tnpCount = roster?.tnpCoordinators.length ?? 0;
    final sportsCount = roster?.sportsSecretaries.length ?? 0;
    final noticesCount = postsAsync.valueOrNull?.length ?? 0;

    return RefreshIndicator(
      color: primaryColor,
      onRefresh: () async {
        ref.invalidate(drScopeProvider);
        ref.invalidate(drRosterProvider);
        ref.invalidate(drDeptStudentsStatsProvider);
        ref.invalidate(departmentPostsProvider(scope.departmentId));
      },
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          _AdoptionBanner(scope.departmentName, stats),
          AppSpacing.gapH16,
          DashboardGrid(metrics: true, children: [
            DashboardMetric(
              icon: Icons.groups_outlined,
              accentColor: infoColor,
              value: rosterAsync.hasError
                  ? '—'
                  : rosterAsync.isLoading
                      ? '...'
                      : '$crCount',
              label: 'CRs & ACRs',
              onTap: () => onSwitchTab(1),
            ),
            DashboardMetric(
              icon: Icons.work_outline,
              accentColor: placement,
              value: rosterAsync.hasError
                  ? '—'
                  : rosterAsync.isLoading
                      ? '...'
                      : '$tnpCount',
              label: 'T&P representatives',
              onTap: () => onSwitchTab(1),
            ),
            DashboardMetric(
              icon: Icons.sports_basketball_outlined,
              accentColor: AppColors.accentInk(brightness),
              value: rosterAsync.hasError
                  ? '—'
                  : rosterAsync.isLoading
                      ? '...'
                      : '$sportsCount',
              label: 'Sports secretaries',
              onTap: () => onSwitchTab(1),
            ),
            DashboardMetric(
              icon: Icons.campaign_outlined,
              accentColor: CampusAccent.announcement.ink(brightness),
              value: postsAsync.hasError
                  ? '—'
                  : postsAsync.isLoading
                      ? '...'
                      : '$noticesCount',
              label: 'Department notices',
              onTap: () => onSwitchTab(2),
            ),
          ]),
          AppSpacing.gapH16,

          // Department notices publish directly. Campus posts need SC approval.
          if (scope.canPost) ...[
            _DrActionButton(
              label: 'Post department notice',
              onPressed: () {
                if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => ComposePostSheet(
                    groupType: GroupType.department,
                    scopeId: scope.departmentId,
                  ),
                );
              },
            ),
            AppSpacing.gapH12,
            _DrActionButton(
              label: 'Post in main feed',
              onPressed: () {
                if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
                showCampusPostComposer(
                  context,
                  requireApproval: true,
                  defaultAuthorRole: scope.post.toUpperCase(),
                );
              },
            ),
            AppSpacing.gapH16,
          ],

          Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                ListTile(
                    leading: Icon(Icons.school_outlined, color: infoColor),
                    title: const Text('Mentorship',
                        style: AppTextStyles.titleSmall),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => onSwitchTab(4)),
                const Divider(indent: 56),
                ListTile(
                    leading: Icon(Icons.forum_outlined, color: placement),
                    title: const Text('Council messages',
                        style: AppTextStyles.titleSmall),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => onSwitchTab(3))
              ])),
        ],
      ),
    );
  }
}

class _AdoptionBanner extends StatelessWidget {
  const _AdoptionBanner(this.department, this.stats);
  final String department;
  final AsyncValue<DrDeptStudentsStats> stats;
  @override
  Widget build(BuildContext context) {
    final data = stats.valueOrNull;
    final total = data?.totalCount ?? 0;
    final count = data?.allStudents.where((s) => s.isOnboarded).length ?? 0;
    final fraction = total > 0 ? count / total : null;
    return Semantics(
        button: true,
        label: 'View student statistics',
        child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.push(AppRoutes.drStudentStats),
            child: CampusBanner(
                child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(department.toUpperCase(),
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .7,
                            color: AppColors.bannerGold(
                                Theme.of(context).brightness))),
                    const SizedBox(height: 6),
                    const Text('Student registration',
                        style: AppTextStyles.titleLarge),
                    const SizedBox(height: 4),
                    Text(stats.hasError
                        ? 'Statistics unavailable'
                        : data == null
                            ? 'Loading statistics…'
                            : total == 0
                                ? 'No students listed'
                                : '$count of $total students'),
                  ])),
              const SizedBox(width: 10),
              SizedBox.square(
                  dimension: MediaQuery.sizeOf(context).width < 360 ? 58 : 70,
                  child: Stack(fit: StackFit.expand, children: [
                    CircularProgressIndicator(
                        value: stats.isLoading && data == null
                            ? null
                            : fraction ?? 0,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        color:
                            AppColors.bannerGold(Theme.of(context).brightness),
                        backgroundColor: Colors.white24),
                    Center(
                        child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: FittedBox(
                                child: Text(
                                    fraction == null
                                        ? '—'
                                        : '${(fraction * 100).round()}%',
                                    style: AppTextStyles.displayMedium))))
                  ])),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: Colors.white),
            ]))));
  }
}

class _DrActionButton extends StatelessWidget {
  const _DrActionButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
        backgroundColor:
            brightness == Brightness.dark ? AppColors.gold : AppColors.primary,
        foregroundColor: brightness == Brightness.dark
            ? AppColors.backgroundDark
            : Colors.white,
      ),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      icon: const Icon(Icons.add_circle_outline, size: 18),
      onPressed: onPressed,
    );
  }
}
