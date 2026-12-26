import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/dashboard_shortcuts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/feedback/data/feedback_repository.dart';
import '../widgets/institute_destination.dart';
import '../../data/council_providers.dart';

class CouncilOverviewTab extends ConsumerWidget {
  const CouncilOverviewTab(
      {super.key,
      required this.destinations,
      this.onSwitchTab,
      this.pendingCount});
  final List<InstituteDestination> destinations;
  final int? pendingCount;
  final ValueChanged<int>? onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(overviewStatsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    final admin = destinations.contains(InstituteDestination.admins);
    final stats = statsAsync.valueOrNull;
    final pending = pendingCount ?? stats?['pendingApprovals'];
    final missingDr = stats?['deptsMissingDr'];
    final missingHeads = stats?['clubsMissingHead'];
    final reports =
        admin ? ref.watch(unresolvedReportCountProvider).valueOrNull : null;

    void open(InstituteDestination destination) {
      if (destination == InstituteDestination.adoption) {
        context.push(AppRoutes.councilAdoption);
        return;
      }
      final index = destinations.indexOf(destination);
      if (onSwitchTab != null) {
        onSwitchTab!(index);
      } else {
        DefaultTabController.of(context).animateTo(index);
      }
    }

    final counts = {
      InstituteDestination.approvals: pending,
      InstituteDestination.departments: missingDr,
      InstituteDestination.clubs: missingHeads,
    };
    DashboardShortcuts section(
            String title, List<InstituteDestination> items) =>
        DashboardShortcuts(title: title, tiles: [
          for (final item in items)
            DashboardShortcut(
              key: ValueKey(item),
              label: item.shortLabel ?? item.label,
              icon: item.icon,
              count: item == InstituteDestination.reports ? reports ?? 0 : 0,
              onTap: () => open(item),
            ),
        ]);

    Widget metric(String label, InstituteDestination item) {
      final value = counts[item];
      final color = switch (value) {
        null => textSecondary,
        0 => AppColors.adaptiveSuccess(brightness),
        _ when item == InstituteDestination.approvals =>
          AppColors.adaptiveInfo(brightness),
        _ => AppColors.adaptiveWarning(brightness),
      };
      return Expanded(
          child: Semantics(
              button: true,
              child: InkWell(
                  onTap: () => open(item),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 10),
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(value?.toString() ?? '—',
                                style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800, color: color)),
                            const SizedBox(height: 4),
                            Text(label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary)),
                          ])))));
    }

    final total = stats?['totalStudents'];
    return RefreshIndicator(
      color: colorScheme.primary,
      onRefresh: () async {
        if (admin) ref.invalidate(unresolvedReportCountProvider);
        ref.invalidate(overviewStatsProvider);
        ref.invalidate(allClassesSummaryProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text('VNIT Nagpur', style: AppTextStyles.sectionTitle),
              if (total != null)
                Text('$total registered ${total == 1 ? 'profile' : 'profiles'}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: textSecondary)),
            ],
          ),
          AppSpacing.gapH8,
          Material(
            color: AppColors.adaptiveCard(brightness),
            shape: RoundedRectangleBorder(
                side: BorderSide(color: borderColor),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  metric('Pending approvals', InstituteDestination.approvals),
                  VerticalDivider(
                      width: 1, indent: 14, endIndent: 14, color: borderColor),
                  metric('Missing DR', InstituteDestination.departments),
                  VerticalDivider(
                      width: 1, indent: 14, endIndent: 14, color: borderColor),
                  metric('Missing club head', InstituteDestination.clubs),
                ])),
          ),
          if (statsAsync.hasError)
            InlineFailure(
                message: 'Institute statistics are unavailable.',
                onRetry: () => ref.invalidate(overviewStatsProvider)),
          if (admin) ...[
            section('Content & communication', const [
              InstituteDestination.feed,
              InstituteDestination.approvals,
              InstituteDestination.announcements,
            ]),
            section('People & organisation', const [
              InstituteDestination.departments,
              InstituteDestination.clubs,
              InstituteDestination.mentors,
              InstituteDestination.members,
              InstituteDestination.admins,
              InstituteDestination.users,
            ]),
            section('Management', const [
              InstituteDestination.structure,
              InstituteDestination.moderation,
              InstituteDestination.team,
              InstituteDestination.reviews,
              InstituteDestination.reports,
            ]),
            section('System', const [
              InstituteDestination.settings,
              InstituteDestination.health
            ]),
          ] else
            section('Quick access', const [
              InstituteDestination.feed,
              InstituteDestination.approvals,
              InstituteDestination.moderation,
              InstituteDestination.departments,
              InstituteDestination.clubs,
              InstituteDestination.mentors,
              InstituteDestination.members,
            ]),
          AppSpacing.gapH16,
          _AdoptionCard(onTap: () => open(InstituteDestination.adoption)),
        ],
      ),
    );
  }
}

class _AdoptionCard extends ConsumerWidget {
  const _AdoptionCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allClassesAsync = ref.watch(allClassesSummaryProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              key: const ValueKey(InstituteDestination.adoption),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(InstituteDestination.adoption.icon,
                    size: 20, color: AppColors.adaptivePrimary(brightness)),
                AppSpacing.gapW8,
                const Expanded(
                    child: Text('Institute Adoption',
                        style: AppTextStyles.sectionTitle)),
                const Icon(Icons.chevron_right),
              ]),
            ),
            allClassesAsync.when(
              loading: () => const LinearProgressIndicator(minHeight: 2),
              error: (e, _) => InlineFailure(
                  message: AppErrorHandler.message(
                      e, 'Registration statistics are unavailable.'),
                  onRetry: () => ref.invalidate(allClassesSummaryProvider)),
              data: (classes) {
                if (classes.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Text('No class data available.',
                        style: TextStyle(color: textSecondary)),
                  );
                }
                final totals = <String, ({int sections, int registered})>{};
                for (final c in classes) {
                  final previous = totals[c.departmentCode];
                  totals[c.departmentCode] = (
                    sections: (previous?.sections ?? 0) + 1,
                    registered: (previous?.registered ?? 0) + c.totalRegistered,
                  );
                }
                final codes = totals.keys.toList()..sort();
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final code in codes) ...[
                        Divider(height: 1, color: borderColor),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Text(
                                  '$code · ${totals[code]!.sections} ${totals[code]!.sections == 1 ? 'section' : 'sections'}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600)),
                              Text('${totals[code]!.registered} registered',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          AppColors.adaptiveSuccess(brightness),
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                    ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
