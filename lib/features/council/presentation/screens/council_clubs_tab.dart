import '../../../communities/domain/club_model.dart';
import '../../../communities/data/communities_providers.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import '../widgets/management_heading.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../../../admin/presentation/widgets/admin_confirm_dialog.dart';
import '../widgets/user_search_delegate.dart';

class CouncilClubsTab extends ConsumerWidget {
  const CouncilClubsTab({
    super.key,
    this.confirmActions = false,
  });

  final bool confirmActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(clubsWithHeadsProvider);
    final theme = Theme.of(context);

    return clubsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message:
              AppErrorHandler.message(e, 'We couldn’t load the club list.'),
          onRetry: () => ref.invalidate(clubsWithHeadsProvider)),
      data: (clubs) {
        final unassigned = clubs.where((c) => !c.hasHead).toList();
        final assigned = clubs.where((c) => c.hasHead).toList();
        final sorted = [...unassigned, ...assigned];

        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async => ref.invalidate(clubsWithHeadsProvider),
          child: CustomScrollView(
            slivers: [
              // ── Header: count + create button ────────────────────────────
              SliverToBoxAdapter(
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ManagementHeading('Clubs (${clubs.length})',
                                action: FilledButton.icon(
                                    onPressed: () =>
                                        _showCreateDialog(context, ref),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text('New Club'),
                                    style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.bannerGold(
                                            Theme.of(context).brightness),
                                        foregroundColor: AppColors.primary,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12)))),
                            if (unassigned.isNotEmpty)
                              Text('${unassigned.length} without a head',
                                  style: theme.textTheme.bodySmall),
                          ]))),
              // ── Club list ─────────────────────────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverList.separated(
                  itemCount: sorted.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _ClubHeadCard(
                    club: sorted[i],
                    confirmActions: confirmActions,
                  ),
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
    var category = 'Others';
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          scrollable: true,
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
                  hint: 'Enter club name',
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
                DropdownButtonFormField<String>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in clubCategories)
                      DropdownMenuItem(value: c, child: Text(c))
                  ],
                  onChanged: (value) {
                    if (value != null) category = value;
                  },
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
                final clubName = nameCtrl.text.trim();
                if (confirmActions) {
                  final confirmed = await confirmAdminAction(
                    dialogCtx,
                    title: 'Confirm Create Club',
                    message: 'Create new campus club "$clubName"?',
                    confirmLabel: 'Confirm Create',
                  );
                  if (!confirmed) return;
                }
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                try {
                  await ref.read(councilRepositoryProvider).createClub(
                        name: clubName,
                        category: category,
                        description: descCtrl.text.trim().isEmpty
                            ? null
                            : descCtrl.text.trim(),
                      );
                  ref.invalidate(clubsWithHeadsProvider);
                  ref.invalidate(overviewStatsProvider);
                  ref.invalidate(clubsListProvider);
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
                        content: Text(AppErrorHandler.message(e,
                            'We couldn’t create this club. Please try again.',
                            duplicate:
                                'A club with these details already exists.')),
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
  const _ClubHeadCard({
    required this.club,
    required this.confirmActions,
  });
  final ClubHeadAssignment club;
  final bool confirmActions;

  @override
  ConsumerState<_ClubHeadCard> createState() => _ClubHeadCardState();
}

class _ClubHeadCardState extends ConsumerState<_ClubHeadCard> {
  bool _loading = false;

  Future<void> _setCategory(String category) async {
    if (category == widget.club.category) return;
    if (widget.confirmActions) {
      final ok = await confirmAdminAction(context,
          title: 'Change category?',
          message: 'Move ${widget.club.clubName} to $category?',
          confirmLabel: 'Move club');
      if (!mounted || !ok) return;
    }
    setState(() => _loading = true);
    try {
      final scope = ProviderScope.containerOf(context, listen: false);
      await ref
          .read(councilRepositoryProvider)
          .setClubCategory(widget.club.clubId, category);
      scope.invalidate(clubsWithHeadsProvider);
      scope.invalidate(clubsListProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'Couldn’t change the category. Try again.'))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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

    if (widget.confirmActions && existingHeadships.isEmpty && mounted) {
      final targetName = profile.fullName ?? profile.email;
      final confirmed = await confirmAdminAction(
        context,
        title: widget.club.hasHead
            ? 'Confirm Replace Club Head'
            : 'Confirm Assign Club Head',
        message: widget.club.hasHead
            ? 'Replace ${widget.club.headName ?? 'current head'} with $targetName as head of ${widget.club.clubName}?'
            : 'Assign $targetName as head of ${widget.club.clubName}?',
        confirmLabel: 'Confirm',
      );
      if (!confirmed || !mounted) return;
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
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t assign the club head. Refresh the club list.',
                duplicate: 'This appointment already exists.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _removeHead() async {
    if (widget.confirmActions) {
      final confirmed = await confirmAdminAction(
        context,
        title: 'Confirm Remove Club Head',
        message:
            'Remove ${widget.club.headName ?? 'this student'} as head of ${widget.club.clubName}?',
        confirmLabel: 'Remove',
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;
    }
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
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t remove the club head. Refresh the club list.')),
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
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final colorScheme = theme.colorScheme;
    final hasHead = widget.club.hasHead;
    final successColor = AppColors.adaptiveSuccess(brightness);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color:
              !hasHead ? AppColors.danger.withValues(alpha: 0.3) : borderColor,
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
                PopupMenuButton<String>(
                  tooltip: 'Change category',
                  enabled: !_loading,
                  initialValue: widget.club.category,
                  onSelected: _setCategory,
                  itemBuilder: (_) => [
                    for (final c in clubCategories)
                      PopupMenuItem(value: c, child: Text(c))
                  ],
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: [
                        Flexible(
                            child: Text(widget.club.category,
                                style: TextStyle(
                                    fontSize: 12, color: colorScheme.primary))),
                        const Icon(Icons.arrow_drop_down, size: 18),
                      ])),
                ),
                if (hasHead)
                  Row(
                    children: [
                      Icon(Icons.check_circle, size: 12, color: successColor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${widget.club.headName} · ${widget.club.headRollNo ?? '—'}',
                          style: TextStyle(fontSize: 11, color: textSecondary),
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
                  size: 18, color: AppColors.adaptiveTextSecondary(brightness)),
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
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t deactivate the club. Refresh the club list.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}
