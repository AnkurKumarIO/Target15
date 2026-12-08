import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../widgets/user_search_delegate.dart';

class CouncilDepartmentsTab extends ConsumerWidget {
  const CouncilDepartmentsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deptsAsync = ref.watch(councilDepartmentsProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return deptsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (depts) {
        if (depts.isEmpty) {
          return Center(
            child: Text('No departments found.',
                style: TextStyle(color: textSecondary)),
          );
        }
        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async => ref.invalidate(councilDepartmentsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: depts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              return _DeptCard(
                departmentId: depts[i].id,
                deptName: depts[i].name,
                deptCode: depts[i].code,
              );
            },
          ),
        );
      },
    );
  }
}

class _DeptCard extends ConsumerWidget {
  const _DeptCard({
    required this.departmentId,
    required this.deptName,
    required this.deptCode,
  });

  final String departmentId;
  final String deptName;
  final String deptCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leadsAsync = ref.watch(deptLeadsProvider(departmentId));
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Department header
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    deptCode,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    deptName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: borderColor),

          leadsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Error: $e',
                  style: TextStyle(color: AppColors.danger, fontSize: 12)),
            ),
            data: (leads) {
              final dr = leads.where((l) => l.post == 'dr').firstOrNull;
              final adr = leads.where((l) => l.post == 'adr').firstOrNull;

              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _LeadRow(
                      label: 'DR',
                      assignment: dr,
                      departmentId: departmentId,
                      post: 'dr',
                      onRemove: dr == null
                          ? null
                          : () async {
                              await ref
                                  .read(councilRepositoryProvider)
                                  .removeDeptLead(dr.id);
                              ref.invalidate(deptLeadsProvider(departmentId));
                              ref.invalidate(overviewStatsProvider);
                            },
                      onAssign: () async {
                        final profile = await showSearch(
                          context: context,
                          delegate: UserSearchDelegate(ref),
                        );
                        if (profile == null) return;
                        await ref
                            .read(councilRepositoryProvider)
                            .assignDeptLead(
                              departmentId: departmentId,
                              userId: profile.id,
                              post: 'dr',
                            );
                        ref.invalidate(deptLeadsProvider(departmentId));
                        ref.invalidate(overviewStatsProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${profile.fullName ?? 'User'} assigned as DR',
                              ),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      },
                      textSecondary: textSecondary,
                      brightness: brightness,
                    ),
                    const SizedBox(height: 8),
                    _LeadRow(
                      label: 'ADR',
                      assignment: adr,
                      departmentId: departmentId,
                      post: 'adr',
                      onRemove: adr == null
                          ? null
                          : () async {
                              await ref
                                  .read(councilRepositoryProvider)
                                  .removeDeptLead(adr.id);
                              ref.invalidate(deptLeadsProvider(departmentId));
                              ref.invalidate(overviewStatsProvider);
                            },
                      onAssign: () async {
                        final profile = await showSearch(
                          context: context,
                          delegate: UserSearchDelegate(ref),
                        );
                        if (profile == null) return;
                        await ref
                            .read(councilRepositoryProvider)
                            .assignDeptLead(
                              departmentId: departmentId,
                              userId: profile.id,
                              post: 'adr',
                            );
                        ref.invalidate(deptLeadsProvider(departmentId));
                        ref.invalidate(overviewStatsProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${profile.fullName ?? 'User'} assigned as ADR',
                              ),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      },
                      textSecondary: textSecondary,
                      brightness: brightness,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LeadRow extends StatelessWidget {
  const _LeadRow({
    required this.label,
    required this.assignment,
    required this.departmentId,
    required this.post,
    required this.onAssign,
    required this.onRemove,
    required this.textSecondary,
    required this.brightness,
  });

  final String label;
  final DeptCouncilAssignment? assignment;
  final String departmentId;
  final String post;
  final VoidCallback onAssign;
  final VoidCallback? onRemove;
  final Color textSecondary;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final isAssigned = assignment != null;

    return Row(
      children: [
        // Label chip
        Container(
          width: 36,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isAssigned
                ? AppColors.adaptiveSuccess(brightness).withValues(alpha: 0.12)
                : borderColor.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isAssigned
                  ? AppColors.adaptiveSuccess(brightness).withValues(alpha: 0.4)
                  : borderColor,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isAssigned
                  ? AppColors.adaptiveSuccess(brightness)
                  : textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Name / Unassigned
        Expanded(
          child: isAssigned
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment!.fullName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      assignment!.rollNo,
                      style: TextStyle(
                        fontSize: 11,
                        color: textSecondary,
                      ),
                    ),
                  ],
                )
              : Text(
                  'Unassigned',
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: textSecondary,
                  ),
                ),
        ),

        // Action buttons
        if (isAssigned && onRemove != null)
          IconButton(
            icon: Icon(Icons.person_remove_outlined,
                size: 18, color: AppColors.danger),
            tooltip: 'Remove $label',
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
          ),
        IconButton(
          icon: Icon(
            isAssigned ? Icons.swap_horiz : Icons.person_add_outlined,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          tooltip: isAssigned ? 'Replace $label' : 'Assign $label',
          onPressed: onAssign,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}
