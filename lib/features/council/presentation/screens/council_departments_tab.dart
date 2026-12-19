import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../../../admin/presentation/widgets/admin_confirm_dialog.dart';
import '../widgets/user_search_delegate.dart';

class CouncilDepartmentsTab extends ConsumerWidget {
  const CouncilDepartmentsTab({
    super.key,
    this.confirmActions = false,
  });

  final bool confirmActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deptsAsync = ref.watch(councilDepartmentsProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return deptsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message: AppErrorHandler.message(e, 'We couldn’t load departments.'),
          onRetry: () => ref.invalidate(councilDepartmentsProvider)),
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
            itemCount: depts.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => i == 0
                ? CampusHeader(
                    icon: Icons.account_balance_outlined,
                    title: 'Department representatives',
                    subtitle:
                        'Manage DR and ADR assignments across ${depts.length} departments.')
                : _DeptCard(
                    departmentId: depts[i - 1].id,
                    deptName: depts[i - 1].name,
                    deptCode: depts[i - 1].code,
                    confirmActions: confirmActions,
                  ),
          ),
        );
      },
    );
  }
}

// ── Department card ───────────────────────────────────────────────────────────

class _DeptCard extends ConsumerWidget {
  const _DeptCard({
    required this.departmentId,
    required this.deptName,
    required this.deptCode,
    required this.confirmActions,
  });

  final String departmentId;
  final String deptName;
  final String deptCode;
  final bool confirmActions;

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
          // ── Department header ────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                // ── View all members button ──────────────────────────────
                TextButton.icon(
                  onPressed: () => _showAllMembers(context, ref),
                  icon: Icon(Icons.people_outline,
                      size: 14, color: theme.colorScheme.primary),
                  label: Text(
                    'All Members',
                    style: TextStyle(
                        fontSize: 11, color: theme.colorScheme.primary),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: borderColor),

          // ── DR / ADR rows ────────────────────────────────────────────────
          leadsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: LoadingView(),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(12),
              child: InlineFailure(
                  message: AppErrorHandler.message(
                      e, 'We couldn’t load department representatives.'),
                  onRetry: () =>
                      ref.invalidate(deptLeadsProvider(departmentId))),
            ),
            data: (leads) {
              final drs = leads.where((l) => l.post == 'dr').toList();
              final adrs = leads.where((l) => l.post == 'adr').toList();
              final drRows =
                  drs.isEmpty ? const <DeptCouncilAssignment?>[null] : drs;
              final adrRows =
                  adrs.isEmpty ? const <DeptCouncilAssignment?>[null] : adrs;

              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < drRows.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _buildLeadRow(
                        context: context,
                        ref: ref,
                        label: 'DR',
                        post: 'dr',
                        assignment: drRows[i],
                        existingList: drs,
                        textSecondary: textSecondary,
                        brightness: brightness,
                      ),
                    ],
                    const SizedBox(height: 8),
                    for (var i = 0; i < adrRows.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _buildLeadRow(
                        context: context,
                        ref: ref,
                        label: 'ADR',
                        post: 'adr',
                        assignment: adrRows[i],
                        existingList: adrs,
                        textSecondary: textSecondary,
                        brightness: brightness,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () => _assignLead(
                            context: context,
                            ref: ref,
                            label: 'DR',
                            post: 'dr',
                            existingList: drs,
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add DR'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _assignLead(
                            context: context,
                            ref: ref,
                            label: 'ADR',
                            post: 'adr',
                            existingList: adrs,
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add ADR'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildLeadRow({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required String post,
    required DeptCouncilAssignment? assignment,
    required List<DeptCouncilAssignment> existingList,
    required Color textSecondary,
    required Brightness brightness,
  }) {
    return _LeadRow(
      label: label,
      assignment: assignment,
      departmentId: departmentId,
      post: post,
      onRemove: assignment == null
          ? null
          : () => _removeLead(
                context: context,
                ref: ref,
                label: label,
                assignment: assignment,
              ),
      onAssign: () => _assignLead(
        context: context,
        ref: ref,
        label: label,
        post: post,
        existingList: existingList,
        replacing: assignment,
      ),
      textSecondary: textSecondary,
      brightness: brightness,
    );
  }

  Future<void> _assignLead({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required String post,
    required List<DeptCouncilAssignment> existingList,
    DeptCouncilAssignment? replacing,
  }) async {
    final profile = await showSearch(
      context: context,
      delegate: UserSearchDelegate(ref),
    );
    if (profile == null) return;

    final alreadyAssigned = existingList.any(
      (m) => m.userId == profile.id && m.id != replacing?.id,
    );
    if (alreadyAssigned) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${profile.fullName ?? 'User'} is already assigned as $label',
            ),
            backgroundColor: AppColors.warning,
          ),
        );
      }
      return;
    }

    if (confirmActions && context.mounted) {
      final targetName = profile.fullName ?? profile.email;
      final confirmed = await confirmAdminAction(
        context,
        title: replacing == null
            ? 'Confirm Add $label'
            : 'Confirm Replace $label',
        message: replacing == null
            ? 'Assign $targetName as $label of $deptCode?'
            : 'Replace ${replacing.fullName} with $targetName as $label of $deptCode?',
        confirmLabel: replacing == null ? 'Confirm Add' : 'Confirm Replace',
      );
      if (!confirmed || !context.mounted) return;
    }

    try {
      await ref.read(councilRepositoryProvider).assignDeptLead(
            departmentId: departmentId,
            userId: profile.id,
            post: post,
            replacingAssignmentId: replacing?.id,
          );
      ref.invalidate(deptLeadsProvider(departmentId));
      ref.invalidate(allDeptMembersProvider(departmentId));
      ref.invalidate(overviewStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${profile.fullName ?? 'User'} assigned as $label',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.message(e,
                'We couldn’t confirm the appointment. Refresh the department list.',
                duplicate: 'This appointment already exists.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _removeLead({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required DeptCouncilAssignment assignment,
  }) async {
    if (confirmActions) {
      final confirmed = await confirmAdminAction(
        context,
        title: 'Confirm Remove $label',
        message:
            'Remove ${assignment.fullName} (${assignment.rollNo}) as $label of $deptCode?',
        confirmLabel: 'Remove',
        isDestructive: true,
      );
      if (!confirmed || !context.mounted) return;
    }
    try {
      await ref.read(councilRepositoryProvider).removeDeptLead(assignment.id);
      ref.invalidate(deptLeadsProvider(departmentId));
      ref.invalidate(allDeptMembersProvider(departmentId));
      ref.invalidate(overviewStatsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.message(e,
                'We couldn’t confirm the removal. Refresh the department list.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  // ── All-members bottom sheet ──────────────────────────────────────────────

  void _showAllMembers(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, controller) => _DeptMembersSheet(
          departmentId: departmentId,
          deptName: deptName,
          deptCode: deptCode,
          scrollController: controller,
        ),
      ),
    );
  }
}

// ── Dept members bottom sheet ─────────────────────────────────────────────────

class _DeptMembersSheet extends ConsumerWidget {
  const _DeptMembersSheet({
    required this.departmentId,
    required this.deptName,
    required this.deptCode,
    required this.scrollController,
  });

  final String departmentId;
  final String deptName;
  final String deptCode;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(allDeptMembersProvider(departmentId));
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Column(
      children: [
        // Handle bar
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: borderColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  deptCode,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Council Members',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            deptName,
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
        ),
        Divider(height: 20, color: borderColor),

        // Member list
        Expanded(
          child: membersAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                message: AppErrorHandler.message(
                    e, 'We couldn’t load department members.'),
                onRetry: () =>
                    ref.invalidate(allDeptMembersProvider(departmentId))),
            data: (members) {
              if (members.isEmpty) {
                return Center(
                  child: Text(
                    'No council members assigned yet.',
                    style: TextStyle(color: textSecondary),
                  ),
                );
              }

              // Group by post category
              final leads = members
                  .where((m) => m.post == 'dr' || m.post == 'adr')
                  .toList();
              final crs = members.where((m) => m.post == 'cr').toList();
              final others = members
                  .where((m) =>
                      m.post != 'dr' && m.post != 'adr' && m.post != 'cr')
                  .toList();

              return ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  if (leads.isNotEmpty) ...[
                    _SectionHeader('Leadership', leads.length),
                    ...leads.map((m) => _MemberRow(
                          member: m,
                          borderColor: borderColor,
                          brightness: brightness,
                        )),
                    const SizedBox(height: 12),
                  ],
                  if (crs.isNotEmpty) ...[
                    _SectionHeader('Class Representatives', crs.length),
                    ...crs.map((m) => _MemberRow(
                          member: m,
                          borderColor: borderColor,
                          brightness: brightness,
                        )),
                    const SizedBox(height: 12),
                  ],
                  if (others.isNotEmpty) ...[
                    _SectionHeader('Other Posts', others.length),
                    ...others.map((m) => _MemberRow(
                          member: m,
                          borderColor: borderColor,
                          brightness: brightness,
                        )),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, this.count);
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.adaptiveTextSecondary(brightness),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.adaptiveBorder(brightness),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: AppColors.adaptiveTextSecondary(brightness),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.borderColor,
    required this.brightness,
  });

  final DeptCouncilAssignment member;
  final Color borderColor;
  final Brightness brightness;

  String _postLabel(String post) {
    switch (post) {
      case 'dr':
        return 'DR';
      case 'adr':
        return 'ADR';
      case 'cr':
        return 'CR';
      case 'tnp_rep':
        return 'TNP';
      case 'sports_secretary':
        return 'Sports';
      default:
        return post
            .split('_')
            .map(
                (w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final initial =
        member.fullName.isNotEmpty ? member.fullName[0].toUpperCase() : 'M';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: colorScheme.primary.withValues(alpha: 0.1),
            child: Text(
              initial,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.fullName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                Text(
                  member.rollNo,
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Text(
              _postLabel(member.post),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Lead row (DR / ADR assignment row) ───────────────────────────────────────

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
                      style: TextStyle(fontSize: 11, color: textSecondary),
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
        if (isAssigned && onRemove != null)
          IconButton(
            icon: const Icon(Icons.person_remove_outlined,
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
