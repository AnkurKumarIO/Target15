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
          const SectionTitle('Department overview'), AppSpacing.gapH12,
          Row(
            children: [
              Expanded(
                child: DashboardMetric(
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
              ),
              AppSpacing.gapW12,
              Expanded(
                child: DashboardMetric(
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
              ),
            ],
          ),
          AppSpacing.gapH12,
          Row(
            children: [
              Expanded(
                child: DashboardMetric(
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
              ),
              AppSpacing.gapW12,
              Expanded(
                child: DashboardMetric(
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
              ),
            ],
          ),
          AppSpacing.gapH16,

          // Primary CTAs: Main Feed Request (via SC approval) & Department Notice
          if (scope.canPost) ...[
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
            AppSpacing.gapH12,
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
            AppSpacing.gapH16,
          ],

          Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                ListTile(
                    leading: Icon(Icons.badge_outlined, color: infoColor),
                    title: const Text('Manage department council',
                        style: AppTextStyles.titleSmall),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => onSwitchTab(1)),
                const Divider(indent: 56),
                ListTile(
                    leading: Icon(Icons.bar_chart_rounded, color: placement),
                    title: const Text('Student statistics',
                        style: AppTextStyles.titleSmall),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.drStudentStats))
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
    return CampusBanner(
        child: Row(children: [
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(department.toUpperCase(),
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: .7,
                color: AppColors.bannerGold(Theme.of(context).brightness))),
        const SizedBox(height: 10),
        const Text('Student adoption', style: AppTextStyles.titleLarge),
        const SizedBox(height: 4),
        Text(stats.hasError
            ? 'Statistics unavailable'
            : data == null
                ? 'Loading statistics…'
                : total == 0
                    ? 'No students listed'
                    : '$count of $total students'),
        const SizedBox(height: 8),
        TextButton.icon(
            style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor:
                    AppColors.bannerGold(Theme.of(context).brightness)),
            onPressed: () => context.push(AppRoutes.drStudentStats),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: const Text('View statistics'))
      ])),
      const SizedBox(width: 10),
      SizedBox.square(
          dimension: MediaQuery.sizeOf(context).width < 360 ? 78 : 98,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
                value: stats.isLoading && data == null ? null : fraction ?? 0,
                strokeWidth: 8,
                strokeCap: StrokeCap.round,
                color: AppColors.bannerGold(Theme.of(context).brightness),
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
          ]))
    ]));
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
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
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
