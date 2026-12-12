import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../widgets/user_search_delegate.dart';

class CouncilMembersTab extends ConsumerWidget {
  const CouncilMembersTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(scMembersProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);

    return membersAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (members) {
        return RefreshIndicator(
          color: colorScheme.primary,
          onRefresh: () async => ref.invalidate(scMembersProvider),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Header info card ──────────────────────────────────
                      Container(
                        padding: AppSpacing.paddingMd,
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.06),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(
                            color: colorScheme.primary.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            AppSpacing.gapW12,
                            Expanded(
                              child: Text(
                                'SC members can approve/reject campus feed posts and assign DRs. '
                                'They sign in with their regular student account — no separate login needed.',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.adaptiveTextPrimary(
                                      brightness),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── Count + Add button row ────────────────────────────
                      Row(
                        children: [
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Council Members  ',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.adaptiveTextPrimary(
                                          brightness),
                                    ),
                                  ),
                                  TextSpan(
                                    text: '${members.length}',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => _addMember(context, ref, members),
                            icon: const Icon(Icons.person_add_outlined,
                                size: 16),
                            label: const Text('Add Member'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),

              // ── Member list ───────────────────────────────────────────────
              if (members.isEmpty)
                const SliverFillRemaining(
                  child: EmptyView(
                    icon: Icons.group_outlined,
                    title: 'No Members Yet',
                    subtitle:
                        'Tap "Add Member" to assign students to the Student Council.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverList.separated(
                    itemCount: members.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, i) => _MemberCard(
                      member: members[i],
                      borderColor: borderColor,
                      brightness: brightness,
                      onRemove: () =>
                          _removeMember(context, ref, members[i]),
                      onEditPortfolio: () =>
                          _editPortfolio(context, ref, members[i]),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ── Add member ─────────────────────────────────────────────────────────────

  Future<void> _addMember(
    BuildContext context,
    WidgetRef ref,
    List<ScMemberAssignment> existing,
  ) async {
    final profile = await showSearch(
      context: context,
      delegate: UserSearchDelegate(ref),
    );
    if (profile == null || !context.mounted) return;

    // Guard: already an SC member
    if (existing.any((m) => m.userId == profile.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${profile.fullName ?? 'This user'} is already a Council member.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    try {
      await ref.read(councilRepositoryProvider).assignScMember(profile.id);
      ref.invalidate(scMembersProvider);
      ref.invalidate(overviewStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${profile.fullName ?? 'User'} added to Student Council.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add member: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  // ── Remove member ──────────────────────────────────────────────────────────

  Future<void> _removeMember(
    BuildContext context,
    WidgetRef ref,
    ScMemberAssignment member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Remove Council Member?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '${member.fullName} (${member.rollNo}) will lose all Student Council permissions immediately.',
            style: TextStyle(
              color: AppColors.adaptiveTextSecondary(brightness),
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(
                'Cancel',
                style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(brightness)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(councilRepositoryProvider)
          .removeScMember(member.rowId);
      ref.invalidate(scMembersProvider);
      ref.invalidate(overviewStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${member.fullName} removed from Council.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to remove member: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  // ── Edit portfolio ─────────────────────────────────────────────────────────

  Future<void> _editPortfolio(
    BuildContext context,
    WidgetRef ref,
    ScMemberAssignment member,
  ) async {
    final ctrl    = TextEditingController(text: member.portfolio ?? '');
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Set Portfolio',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enter ${member.fullName}\'s role in the Student Council.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: ctrl,
                  decoration: InputDecoration(
                    labelText: 'Portfolio',
                    hintText: 'e.g. President, Secretary, Joint Secretary…',
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                'Cancel',
                style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(brightness)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    Theme.of(dialogCtx).colorScheme.primary,
                foregroundColor:
                    Theme.of(dialogCtx).colorScheme.onPrimary,
              ),
              onPressed: () =>
                  Navigator.pop(dialogCtx, ctrl.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result == null || !context.mounted) return;

    try {
      await ref
          .read(councilRepositoryProvider)
          .updateScMemberPortfolio(member.rowId, result);
      ref.invalidate(scMembersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.isEmpty
                ? 'Portfolio cleared.'
                : 'Portfolio set to "$result".'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update portfolio: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}

// ── Member card ───────────────────────────────────────────────────────────────

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.borderColor,
    required this.brightness,
    required this.onRemove,
    required this.onEditPortfolio,
  });

  final ScMemberAssignment member;
  final Color borderColor;
  final Brightness brightness;
  final VoidCallback onRemove;
  final VoidCallback onEditPortfolio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final initial = member.fullName.isNotEmpty
        ? member.fullName[0].toUpperCase()
        : 'S';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 20,
            backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
            child: Text(
              initial,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Name + roll + email
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        member.fullName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // SC badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color:
                              colorScheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        'SC',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  member.rollNo,
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
                Text(
                  member.email,
                  style: TextStyle(fontSize: 11, color: textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
                if (member.portfolio != null && member.portfolio!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: colorScheme.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: colorScheme.secondary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      member.portfolio!,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.secondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Edit portfolio button
          IconButton(
            icon: Icon(Icons.edit_outlined,
                size: 16,
                color: AppColors.adaptiveTextSecondary(brightness)),
            tooltip: 'Set portfolio',
            visualDensity: VisualDensity.compact,
            onPressed: onEditPortfolio,
          ),

          // Remove button
          IconButton(
            icon: const Icon(Icons.person_remove_outlined,
                size: 18, color: AppColors.danger),
            tooltip: 'Remove from Council',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
