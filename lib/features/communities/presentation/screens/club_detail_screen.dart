import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/club_model.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

class ClubDetailScreen extends ConsumerStatefulWidget {
  const ClubDetailScreen({super.key, required this.clubId});
  final String clubId;

  @override
  ConsumerState<ClubDetailScreen> createState() => _ClubDetailScreenState();
}

class _ClubDetailScreenState extends ConsumerState<ClubDetailScreen> {
  bool? _isFollowing;
  bool _followLoading = false;

  Future<void> _toggleFollow(ClubModel club) async {
    setState(() => _followLoading = true);
    try {
      final repo = ref.read(communitiesRepositoryProvider);
      final following = _isFollowing ?? club.isFollowing;
      if (following) {
        await repo.unfollowClub(club.id);
      } else {
        await repo.followClub(club.id);
      }
      setState(() => _isFollowing = !following);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final postsAsync = ref.watch(clubPostsProvider(widget.clubId));
    final canPostAsync = ref.watch(canPostClubProvider(widget.clubId));
    final followedAsync = ref.watch(clubFollowedIdsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          'Club',
          style: AppTextStyles.titleMedium.copyWith(color: AppColors.textPrimary),
        ),
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      body: followedAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (followedIds) {
          final isFollowing = _isFollowing ?? followedIds.contains(widget.clubId);
          return GroupFeed(
            postsAsync: postsAsync,
            canPostAsync: canPostAsync,
            groupType: GroupType.club,
            scopeId: widget.clubId,
            emptyTitle: 'No Posts Yet',
            emptySubtitle: 'The club hasn\'t posted anything yet.',
            emptyIcon: Icons.article_outlined,
            headerWidget: _ClubHeader(
              clubId: widget.clubId,
              isFollowing: isFollowing,
              followLoading: _followLoading,
              onToggleFollow: _toggleFollow,
            ),
          );
        },
      ),
    );
  }
}

class _ClubHeader extends ConsumerWidget {
  const _ClubHeader({
    required this.clubId,
    required this.isFollowing,
    required this.followLoading,
    required this.onToggleFollow,
  });

  final String clubId;
  final bool isFollowing;
  final bool followLoading;
  final void Function(ClubModel) onToggleFollow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(clubsListProvider);
    return clubsAsync.maybeWhen(
      data: (List<ClubModel> clubs) {
        ClubModel? club;
        try {
          club = clubs.firstWhere((c) => c.id == clubId);
        } catch (_) {}

        if (club == null) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: club.logoUrl != null
                        ? Image.network(club.logoUrl!, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _fallback(club!.name))
                        : _fallback(club.name),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          club.name,
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (club.headName != null)
                          Text(
                            'Head: ${club.headName}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (club.memberCount > 0)
                          Text(
                            '${club.memberCount} members',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textTertiary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (club.description != null) ...[
                const SizedBox(height: 14),
                Text(
                  club.description!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isFollowing
                        ? AppColors.textSecondary
                        : AppColors.white,
                    side: BorderSide(
                      color: isFollowing
                          ? AppColors.border
                          : AppColors.white,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                  onPressed: followLoading ? null : () => onToggleFollow(club!),
                  child: followLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isFollowing
                                  ? Icons.check
                                  : Icons.add,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isFollowing ? 'Following' : 'Follow',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }

  Widget _fallback(String name) {
    final words = name.trim().split(' ');
    final initials = words.length >= 2
        ? '${words[0][0]}${words[1][0]}'.toUpperCase()
        : name.substring(0, 2).toUpperCase();
    return Center(
      child: Text(
        initials,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.bold,
          fontSize: 20,
        ),
      ),
    );
  }
}
