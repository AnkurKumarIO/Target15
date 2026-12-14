import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/core/widgets/unread_red_dot.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/club_model.dart';

class ClubsScreen extends ConsumerWidget {
  const ClubsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(clubsListProvider);
    final isClubView = ref.watch(clubHeadViewModeProvider);
    final allowed = <String>{};
    if (isClubView) {
      final roles = ref.watch(effectiveUserRolesProvider);
      if (roles.isLoading) return const LoadingView();
      if (roles.hasError) {
        return const ErrorView(message: 'Could not load club assignments.');
      }
      final state = roles.valueOrNull;
      if (state != null) {
        allowed.addAll(switch (ref.watch(activeClubRoleTypeProvider)) {
          'head' => state.clubsLedBy,
          'core' => state.coreManagedClubIds,
          _ => state.managedClubIds,
        });
      }
    }
    return clubsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (List<ClubModel> clubs) {
        // Filtering preserves the provider's alphabetical order.
        final visibleClubs = isClubView
            ? clubs.where((club) => allowed.contains(club.id)).toList()
            : clubs;
        if (isClubView && visibleClubs.isEmpty) {
          return const EmptyView(icon: Icons.groups_outlined,
            title: 'No managed clubs', subtitle: 'No clubs are assigned to this role.');
        }
        if (visibleClubs.isEmpty) {
          return const EmptyView(
            icon: Icons.groups_outlined,
            title: 'No Clubs Yet',
            subtitle: 'Clubs will appear here once they are added by the admin.',
          );
        }
        if (isClubView) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: visibleClubs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final club = visibleClubs[i];
              return ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(club.name),
                subtitle: const Text('Open dashboard'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(AppRoutes.clubDashboard(club.id)),
              );
            },
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: visibleClubs.length,
          itemBuilder: (context, i) => _ClubCard(club: visibleClubs[i]),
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
      if (!ref.read(devModeProvider)) {
        final repo = ref.read(communitiesRepositoryProvider);
        if (_isFollowing) {
          await repo.unfollowClub(widget.club.id);
        } else {
          await repo.followClub(widget.club.id);
        }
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final cardColor = AppColors.adaptiveCard(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final canManage = ref.watch(canManageClubProvider(club.id));
    final isCoreMgr = ref.watch(isClubCoreMemberManagerProvider(club.id));
    final isHead = ref.watch(isClubHeadProvider(club.id));
    final showBadge = canManage || isCoreMgr;
    final hasUnread = ref.watch(unreadClubIdsProvider).contains(club.id);

    return GestureDetector(
      onTap: () => context.push('/clubs/${club.id}'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (club.coverUrl != null)
              SizedBox(
                height: 92,
                width: double.infinity,
                child: SmartPostImage(
                  url: club.coverUrl!,
                  fit: BoxFit.cover,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Logo / Avatar
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: surfaceVariant,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: club.logoUrl != null
                        ? SmartPostImage(
                            url: club.logoUrl!,
                            fit: BoxFit.cover,
                            errorWidget: _initials(club.name, textSecondary),
                          )
                        : _initials(club.name, textSecondary),
                  ),
                  const SizedBox(width: 14),
                  // Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                club.name,
                                style: AppTextStyles.titleSmall.copyWith(
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            if (hasUnread) ...[
                              const SizedBox(width: 8),
                              const UnreadRedDot(size: 9),
                            ],
                          ],
                        ),
                        if (club.headName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Head: ${club.headName}',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                        if (club.description != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            club.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: textMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                        if (club.memberCount > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${club.memberCount} members',
                            style: TextStyle(
                              fontSize: 11,
                              color: textMuted,
                            ),
                          ),
                        ],
                        if (showBadge) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () =>
                                context.push('/clubs/${club.id}/manage'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: colorScheme.primary
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isHead
                                        ? Icons.manage_accounts_outlined
                                        : Icons.group_add_outlined,
                                    size: 13,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Your club — Manage',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _isFollowing
                                  ? surfaceVariant
                                  : colorScheme.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _isFollowing ? 'Following' : 'Follow',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _isFollowing
                                    ? textSecondary
                                    : colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _initials(String name, Color textColor) {
    final words = name.trim().split(' ');
    final initials = words.length >= 2
        ? '${words[0][0]}${words[1][0]}'.toUpperCase()
        : name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }
}
