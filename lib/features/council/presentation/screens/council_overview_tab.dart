import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/dashboard_cards.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import '../../data/council_providers.dart';

class CouncilOverviewTab extends ConsumerWidget {
  const CouncilOverviewTab({super.key, this.onSwitchTab});
  final ValueChanged<int>? onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(overviewStatsProvider);
    final allClassesAsync = ref.watch(allClassesSummaryProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    return RefreshIndicator(
      color: colorScheme.primary,
      onRefresh: () async {
        ref.invalidate(overviewStatsProvider);
        ref.invalidate(allClassesSummaryProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          statsAsync.when(
              loading: () => const SizedBox(height: 90, child: LoadingView()),
              error: (e, _) => ErrorView(
                  message: AppErrorHandler.message(
                      e, 'Institute statistics are unavailable.'),
                  onRetry: () => ref.invalidate(overviewStatsProvider)),
              data: (stats) {
                final pending = stats['pendingApprovals'] ?? 0;
                final depts = stats['deptsMissingDr'] ?? 0;
                final clubs = stats['clubsMissingHead'] ?? 0;
                void switchTab(int index) {
                  if (onSwitchTab != null) {
                    onSwitchTab!(index);
                  } else {
                    DefaultTabController.of(context).animateTo(index);
                  }
                }

                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CampusHeader(
                          icon: Icons.account_balance_outlined,
                          title: 'Institute overview',
                          subtitle:
                              'VNIT Nagpur · ${stats['totalStudents'] ?? 0} students'),
                      AppSpacing.gapH16,
                      DashboardAction(
                          icon: Icons.pending_actions_rounded,
                          accentColor: AppColors.adaptiveInfo(brightness),
                          title: 'Pending approvals',
                          subtitle: pending == 0
                              ? 'No posts awaiting review'
                              : '$pending ${pending == 1 ? 'post' : 'posts'} awaiting review',
                          onTap: () => switchTab(2)),
                      AppSpacing.gapH12,
                      Row(children: [
                        Expanded(
                            child: DashboardMetric(
                                icon: Icons.business_outlined,
                                accentColor: depts > 0
                                    ? AppColors.adaptiveWarning(brightness)
                                    : AppColors.adaptiveSuccess(brightness),
                                value: '$depts',
                                label: 'Missing DR',
                                onTap: () => switchTab(3))),
                        AppSpacing.gapW12,
                        Expanded(
                            child: DashboardMetric(
                                icon: Icons.groups_outlined,
                                accentColor: clubs > 0
                                    ? AppColors.adaptiveWarning(brightness)
                                    : AppColors.adaptiveSuccess(brightness),
                                value: '$clubs',
                                label: 'Missing club head',
                                onTap: () => switchTab(4)))
                      ]),
                      AppSpacing.gapH12,
                      DashboardAction(
                          icon: Icons.supervisor_account_outlined,
                          accentColor: colorScheme.primary,
                          title: 'Student mentors',
                          subtitle: 'Select and manage campus student mentors',
                          onTap: () => switchTab(6)),
                      AppSpacing.gapH12
                    ]);
              }),
          // ── Institute adoption ───────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: Text(
                  'Institute Adoption',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push(AppRoutes.councilAdoption),
                child: Text(
                  'Full View',
                  style: TextStyle(fontSize: 12, color: colorScheme.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          allClassesAsync.when(
            loading: () => const SizedBox(height: 120, child: LoadingView()),
            error: (e, _) => ErrorView(
                message: AppErrorHandler.message(
                    e, 'Registration statistics are unavailable.'),
                onRetry: () => ref.invalidate(allClassesSummaryProvider)),
            data: (classes) {
              if (classes.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'No class data available.',
                    style: TextStyle(color: textSecondary),
                  ),
                );
              }

              final byDept = <String, List<dynamic>>{};
              for (final c in classes) {
                byDept.putIfAbsent(c.departmentCode, () => []).add(c);
              }
              final deptEntries = byDept.entries.toList()
                ..sort((a, b) => a.key.compareTo(b.key));

              return Column(
                children: deptEntries.map((entry) {
                  final deptClasses = entry.value;
                  final totalReg = deptClasses.fold<int>(
                      0, (sum, c) => sum + (c.totalRegistered as int));
                  final successColor = AppColors.adaptiveSuccess(brightness);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.key,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '$totalReg registered',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: successColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const SizedBox(height: 6),
                        Text(
                          '${deptClasses.length} class ${deptClasses.length == 1 ? 'section' : 'sections'}',
                          style: TextStyle(fontSize: 11, color: textSecondary),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
