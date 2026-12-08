import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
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
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    return clubsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (clubs) {
        if (clubs.isEmpty) {
          return Center(
            child: Text(
              'No clubs found.',
              style: TextStyle(
                  color: AppColors.adaptiveTextSecondary(brightness)),
            ),
          );
        }

        // Separate unassigned from assigned for visual priority
        final unassigned = clubs.where((c) => !c.hasHead).toList();
        final assigned   = clubs.where((c) =>  c.hasHead).toList();
        final sorted     = [...unassigned, ...assigned];

        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async => ref.invalidate(clubsWithHeadsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: sorted.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) =>
                _ClubHeadCard(club: sorted[i]),
          ),
        );
      },
    );
  }
}

class _ClubHeadCard extends ConsumerWidget {
  const _ClubHeadCard({required this.club});
  final ClubHeadAssignment club;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final colorScheme = theme.colorScheme;
    final hasHead = club.hasHead;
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
          // Club avatar / logo
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: club.logoUrl != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      club.logoUrl!,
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
                  club.clubName,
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
                          '${club.headName} · ${club.headRollNo ?? '—'}',
                          style: TextStyle(
                              fontSize: 11, color: textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          size: 12, color: AppColors.danger),
                      const SizedBox(width: 4),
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

          // Remove button (if head exists)
          if (hasHead)
            IconButton(
              icon: Icon(Icons.person_remove_outlined,
                  size: 18, color: AppColors.danger),
              tooltip: 'Remove head',
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                await ref
                    .read(councilRepositoryProvider)
                    .removeClubHead(club.clubMemberId);
                ref.invalidate(clubsWithHeadsProvider);
                ref.invalidate(overviewStatsProvider);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Club head removed.'),
                      backgroundColor: AppColors.warning,
                    ),
                  );
                }
              },
            ),

          // Assign / swap button
          IconButton(
            icon: Icon(
              hasHead ? Icons.swap_horiz : Icons.person_add_outlined,
              size: 18,
              color: colorScheme.primary,
            ),
            tooltip: hasHead ? 'Replace head' : 'Assign head',
            visualDensity: VisualDensity.compact,
            onPressed: () async {
              final profile = await showSearch(
                context: context,
                delegate: UserSearchDelegate(ref),
              );
              if (profile == null) return;
              await ref
                  .read(councilRepositoryProvider)
                  .assignClubHead(clubId: club.clubId, userId: profile.id);
              ref.invalidate(clubsWithHeadsProvider);
              ref.invalidate(overviewStatsProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${profile.fullName ?? 'User'} assigned as head of ${club.clubName}',
                    ),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
