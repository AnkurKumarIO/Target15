import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import '../../data/council_providers.dart';

class CouncilOverviewTab extends ConsumerWidget {
  const CouncilOverviewTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync       = ref.watch(overviewStatsProvider);
    final allClassesAsync  = ref.watch(allClassesSummaryProvider);
    final theme            = Theme.of(context);
    final colorScheme      = theme.colorScheme;
    final brightness       = theme.brightness;
    final textPrimary      = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary    = AppColors.adaptiveTextSecondary(brightness);
    final borderColor      = AppColors.adaptiveBorder(brightness);

    return RefreshIndicator(
      color: colorScheme.primary,
      onRefresh: () async {
        ref.invalidate(overviewStatsProvider);
        ref.invalidate(allClassesSummaryProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // ── Stats strip ──────────────────────────────────────────────────
          statsAsync.when(
            loading: () => const SizedBox(height: 90, child: LoadingView()),
            error:   (e, _) => ErrorView(message: e.toString()),
            data:    (stats) => _StatsStrip(stats: stats),
          ),

          // ── Last updated ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(Icons.update, size: 12, color: textSecondary),
                const SizedBox(width: 4),
                Text(
                  'Updated just now · tap a card to act',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),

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
                onPressed: () => context.push(AppRoutes.adoptionDashboard),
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
            error:   (e, _) => ErrorView(message: e.toString()),
            data:    (classes) {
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

              return Column(
                children: byDept.entries.map((entry) {
                  final deptClasses = entry.value;
                  final avg = deptClasses.isEmpty
                      ? 0.0
                      : deptClasses.fold<double>(
                              0.0,
                              (sum, c) => sum + (c.adoptionRate as double)) /
                          deptClasses.length;
                  final successColor = AppColors.adaptiveSuccess(brightness);
                  final warningColor = AppColors.adaptiveWarning(brightness);
                  final barColor = avg >= 75 ? successColor : warningColor;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusMd),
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
                              '${avg.toStringAsFixed(0)}% avg',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: barColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: avg / 100,
                            minHeight: 5,
                            backgroundColor: borderColor,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(barColor),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${deptClasses.length} class sections',
                          style:
                              TextStyle(fontSize: 11, color: textSecondary),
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

// ── Stats strip ───────────────────────────────────────────────────────────────

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.stats});
  final Map<String, int> stats;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final theme       = Theme.of(context);
        final brightness  = theme.brightness;
        final borderColor = AppColors.adaptiveBorder(brightness);
        final colorScheme = theme.colorScheme;

        final pendingApprovals = stats['pendingApprovals'] ?? 0;
        final deptsMissing     = stats['deptsMissingDr']   ?? 0;
        final clubsMissing     = stats['clubsMissingHead']  ?? 0;
        final totalStudents    = stats['totalStudents']     ?? 0;

        return Row(
          children: [
            _StatCard(
              label:      'Students',
              value:      '$totalStudents',
              icon:       Icons.people_outline,
              color:      colorScheme.primary,
              borderColor: borderColor,
              brightness: brightness,
              onTap:      null,
            ),
            const SizedBox(width: 10),
            _StatCard(
              label: 'Pending',
              value: '$pendingApprovals',
              icon:  Icons.pending_actions_outlined,
              color: pendingApprovals > 0
                  ? AppColors.adaptiveWarning(brightness)
                  : AppColors.adaptiveSuccess(brightness),
              borderColor: borderColor,
              brightness: brightness,
              // Tap → jump to Approvals tab (index 1)
              onTap: pendingApprovals > 0
                  ? () => DefaultTabController.of(context).animateTo(1)
                  : null,
            ),
            const SizedBox(width: 10),
            _StatCard(
              label: 'No DR',
              value: '$deptsMissing',
              icon:  Icons.business_outlined,
              color: deptsMissing > 0
                  ? AppColors.danger
                  : AppColors.adaptiveSuccess(brightness),
              borderColor: borderColor,
              brightness: brightness,
              // Tap → jump to Departments tab (index 2)
              onTap: deptsMissing > 0
                  ? () => DefaultTabController.of(context).animateTo(2)
                  : null,
            ),
            const SizedBox(width: 10),
            _StatCard(
              label: 'No Head',
              value: '$clubsMissing',
              icon:  Icons.groups_outlined,
              color: clubsMissing > 0
                  ? AppColors.danger
                  : AppColors.adaptiveSuccess(brightness),
              borderColor: borderColor,
              brightness: brightness,
              // Tap → jump to Clubs tab (index 3)
              onTap: clubsMissing > 0
                  ? () => DefaultTabController.of(context).animateTo(3)
                  : null,
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.borderColor,
    required this.brightness,
    required this.onTap,
  });

  final String    label;
  final String    value;
  final IconData  icon;
  final Color     color;
  final Color     borderColor;
  final Brightness brightness;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: onTap != null ? color.withValues(alpha: 0.4) : borderColor,
              width: onTap != null ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Fix →',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
