import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../widgets/user_search_delegate.dart';

class CouncilClubsTab extends ConsumerWidget {
  const CouncilClubsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(clubsWithHeadsProvider);
    final theme      = Theme.of(context);
    final brightness = theme.brightness;

    return clubsAsync.when(
      loading: () => const LoadingView(),
      error:   (e, _) => ErrorView(message: e.toString()),
      data:    (clubs) {
        final unassigned = clubs.where((c) => !c.hasHead).toList();
        final assigned   = clubs.where((c) =>  c.hasHead).toList();
        final sorted     = [...unassigned, ...assigned];

        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async => ref.invalidate(clubsWithHeadsProvider),
          child: CustomScrollView(
            slivers: [
              // ── Header: count + create button ────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: 'Clubs  ',
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.adaptiveTextPrimary(
                                      brightness),
                                ),
                              ),
                              TextSpan(
                                text: '${clubs.length}',
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              if (unassigned.isNotEmpty)
                                TextSpan(
                                  text: '  •  ${unassigned.length} need head',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _showCreateDialog(context, ref),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('New Club'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          textStyle: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Club list ─────────────────────────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverList.separated(
                  itemCount: sorted.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) =>
                      _ClubHeadCard(club: sorted[i]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Create club dialog ──────────────────────────────────────────────────────

  void _showCreateDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final formKey  = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Create New Club',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: nameCtrl,
                  label: 'Club Name *',
                  hint: 'e.g. ACM Student Chapter',
                  prefixIcon: const Icon(Icons.groups_outlined),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Club name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: descCtrl,
                  label: 'Description (optional)',
                  hint: 'What does this club do?',
                  prefixIcon: const Icon(Icons.description_outlined),
                  maxLines: 2,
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
                backgroundColor: Theme.of(dialogCtx).colorScheme.primary,
                foregroundColor: Theme.of(dialogCtx).colorScheme.onPrimary,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogCtx);
                try {
                  await ref.read(councilRepositoryProvider).createClub(
                        name:        nameCtrl.text.trim(),
                        description: descCtrl.text.trim().isEmpty
                            ? null
                            : descCtrl.text.trim(),
                      );
                  ref.invalidate(clubsWithHeadsProvider);
                  ref.invalidate(overviewStatsProvider);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            '${nameCtrl.text.trim()} created successfully.'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to create club: $e'),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                }
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }
}

// ── Club card ─────────────────────────────────────────────────────────────────

class _ClubHeadCard extends ConsumerStatefulWidget {
  const _ClubHeadCard({required this.club});
  final ClubHeadAssignment club;

  @override
  ConsumerState<_ClubHeadCard> createState() => _ClubHeadCardState();
}

class _ClubHeadCardState extends ConsumerState<_ClubHeadCard> {
  bool _loading = false;

  Future<void> _assignHead() async {
    final profile = await showSearch(
      context: context,
      delegate: UserSearchDelegate(ref),
    );
    if (profile == null || !mounted) return;

    // Capture the messenger before async gaps so it's safe to use after awaits.
    final messenger = ScaffoldMessenger.of(context);

    // Check if this person is already head of another club
    List<String> existingHeadships = [];
    try {
      existingHeadships = await ref
          .read(councilRepositoryProvider)
          .getUserClubHeadships(profile.id);
      // Remove the current club from the list (replacing existing head is fine)
      existingHeadships.removeWhere((name) => name == widget.club.clubName);
    } catch (_) {}

    if (existingHeadships.isNotEmpty && mounted) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final brightness = Theme.of(ctx).brightness;
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            title: Text(
              'Already a Club Head',
              style: TextStyle(
                color: AppColors.adaptiveTextPrimary(brightness),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              '${profile.fullName ?? 'This person'} is already head of: '
              '${existingHeadships.join(', ')}.\n\n'
              'They will hold both positions simultaneously. Continue?',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.adaptiveTextSecondary(brightness),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Cancel',
                    style: TextStyle(
                        color: AppColors.adaptiveTextSecondary(brightness))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.primary,
                  foregroundColor: Theme.of(ctx).colorScheme.onPrimary,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Assign Anyway'),
              ),
            ],
          );
        },
      );
      if (proceed != true || !mounted) return;
    }

    setState(() => _loading = true);
    try {
      await ref.read(councilRepositoryProvider).assignClubHead(
            clubId: widget.club.clubId,
            userId: profile.id,
          );
      ref.invalidate(clubsWithHeadsProvider);
      ref.invalidate(overviewStatsProvider);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
                '${profile.fullName ?? 'User'} assigned as head of ${widget.club.clubName}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to assign head: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _removeHead() async {
    setState(() => _loading = true);
    try {
      await ref
          .read(councilRepositoryProvider)
          .removeClubHead(widget.club.clubMemberId);
      ref.invalidate(clubsWithHeadsProvider);
      ref.invalidate(overviewStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Club head removed.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to remove head: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme       = Theme.of(context);
    final brightness  = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final colorScheme = theme.colorScheme;
    final hasHead     = widget.club.hasHead;
    final successColor = AppColors.adaptiveSuccess(brightness);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: !hasHead
              ? AppColors.danger.withValues(alpha: 0.3)
              : borderColor,
          width: !hasHead ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          // Club avatar
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: widget.club.logoUrl != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      widget.club.logoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.groups_outlined,
                        color: colorScheme.primary,
                        size: 22,
                      ),
                    ),
                  )
                : Icon(Icons.groups_outlined,
                    color: colorScheme.primary, size: 22),
          ),
          const SizedBox(width: 12),

          // Club name + head info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.club.clubName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                if (hasHead)
                  Row(
                    children: [
                      Icon(Icons.check_circle, size: 12, color: successColor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${widget.club.headName} · ${widget.club.headRollNo ?? '—'}',
                          style: TextStyle(
                              fontSize: 11, color: textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                else
                  const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          size: 12, color: AppColors.danger),
                      SizedBox(width: 4),
                      Text(
                        'No head assigned',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Loading indicator or action buttons
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else ...[
            // Remove head
            if (hasHead)
              IconButton(
                icon: const Icon(Icons.person_remove_outlined,
                    size: 18, color: AppColors.danger),
                tooltip: 'Remove head',
                visualDensity: VisualDensity.compact,
                onPressed: _removeHead,
              ),

            // Assign / swap head
            IconButton(
              icon: Icon(
                hasHead ? Icons.swap_horiz : Icons.person_add_outlined,
                size: 18,
                color: colorScheme.primary,
              ),
              tooltip: hasHead ? 'Replace head' : 'Assign head',
              visualDensity: VisualDensity.compact,
              onPressed: _assignHead,
            ),

            // Deactivate club
            IconButton(
              icon: Icon(Icons.block_outlined,
                  size: 18,
                  color: AppColors.adaptiveTextSecondary(brightness)),
              tooltip: 'Deactivate club',
              visualDensity: VisualDensity.compact,
              onPressed: () => _confirmDeactivate(),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDeactivate() async {
    // Capture the messenger before any async gap — avoids use_build_context_synchronously.
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Deactivate ${widget.club.clubName}?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'The club will be hidden from students. This can be reversed in Supabase.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.adaptiveTextSecondary(brightness),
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
              child: const Text('Deactivate'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(councilRepositoryProvider)
          .deactivateClub(widget.club.clubId);
      ref.invalidate(clubsWithHeadsProvider);
      ref.invalidate(overviewStatsProvider);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('${widget.club.clubName} deactivated.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to deactivate: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}
