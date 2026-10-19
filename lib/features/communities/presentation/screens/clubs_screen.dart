import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/club_model.dart';

class ClubsScreen extends ConsumerWidget {
  const ClubsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(clubsListProvider);

    return clubsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (List<ClubModel> clubs) {
        if (clubs.isEmpty) {
          return const EmptyView(
            icon: Icons.groups_outlined,
            title: 'No Clubs Yet',
            subtitle: 'Clubs will appear here once they are added by the admin.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: clubs.length,
          itemBuilder: (context, i) => _ClubCard(club: clubs[i]),
        );
      },
    );
  }
}

class _ClubCard extends ConsumerStatefulWidget {
  const _ClubCard({required this.club});
  final ClubModel club;

  @override
  ConsumerState<_ClubCard> createState() => _ClubCardState();
}

class _ClubCardState extends ConsumerState<_ClubCard> {
  late bool _isFollowing;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _isFollowing = widget.club.isFollowing;
  }

  Future<void> _toggle() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(communitiesRepositoryProvider);
      if (_isFollowing) {
        await repo.unfollowClub(widget.club.id);
      } else {
        await repo.followClub(widget.club.id);
      }
      setState(() => _isFollowing = !_isFollowing);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final club = widget.club;
    return GestureDetector(
      onTap: () => context.push('/clubs/${club.id}'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Logo / Avatar
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.border,
                ),
                clipBehavior: Clip.antiAlias,
                child: club.logoUrl != null
                    ? Image.network(
                        club.logoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _initials(club.name),
                      )
                    : _initials(club.name),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      club.name,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (club.headName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Head: ${club.headName}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (club.description != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        club.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textTertiary,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (club.memberCount > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${club.memberCount} members',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Follow button
              _loading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : GestureDetector(
                      onTap: _toggle,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: _isFollowing
                              ? AppColors.border
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _isFollowing ? 'Following' : 'Follow',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _isFollowing
                                ? AppColors.textSecondary
                                : AppColors.background,
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _initials(String name) {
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
          fontSize: 16,
        ),
      ),
    );
  }
}
