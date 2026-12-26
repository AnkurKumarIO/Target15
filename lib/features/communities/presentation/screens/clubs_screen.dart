import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/feed_search.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/core/widgets/unread_red_dot.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../../data/communities_providers.dart';
import '../../domain/club_model.dart';
import 'club_detail_screen.dart';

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
      skipLoadingOnReload: true,
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message: AppErrorHandler.message(
              e, 'We couldn’t load the club directory.'),
          onRetry: () => ref.invalidate(clubsListProvider)),
      data: (List<ClubModel> clubs) {
        // Filtering preserves the provider's alphabetical order.
        final visibleClubs = isClubView
            ? clubs.where((club) => allowed.contains(club.id)).toList()
            : clubs;
        if (isClubView && visibleClubs.isEmpty) {
          return const EmptyView(
              icon: Icons.groups_outlined,
              title: 'No managed clubs',
              subtitle: 'No clubs are assigned to this role.');
        }
        if (visibleClubs.isEmpty) {
          return const EmptyView(
            icon: Icons.groups_outlined,
            title: 'No Clubs Yet',
            subtitle:
                'Clubs will appear here once they are added by the admin.',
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
        return Material(
            type: MaterialType.transparency,
            child: _Directory(clubs: visibleClubs));
      },
    );
  }
}

class _Directory extends ConsumerStatefulWidget {
  const _Directory({required this.clubs});
  final List<ClubModel> clubs;
  @override
  ConsumerState<_Directory> createState() => _DirectoryState();
}

class _DirectoryState extends ConsumerState<_Directory> {
  final search = TextEditingController();
  bool following = false;
  String? category;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<ClubModel>>{};
    for (final club in widget.clubs) {
      if (following && !club.isFollowing) continue;
      if (category != null && category != club.category) continue;
      if (club.matches(search.text)) (groups[club.category] ??= []).add(club);
    }
    final count = widget.clubs.length;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(clubsListProvider.future),
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
              child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(children: [
              Expanded(
                  child: Semantics(
                      header: true,
                      child: const SectionTitle('Explore clubs'))),
              Text('$count ${count == 1 ? 'club' : 'clubs'}',
                  style: Theme.of(context).textTheme.bodySmall),
            ]),
          )),
          PinnedFeedSearch(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search clubs',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: const OutlineInputBorder(),
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(search.clear)),
              ),
            ),
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  FilterChip(
                      label: const Text('Following'),
                      selected: following,
                      onSelected: (v) => setState(() => following = v)),
                  const SizedBox(width: 8),
                  for (final c in [
                    'All categories',
                    ...clubCategories.where((category) =>
                        widget.clubs.any((club) => club.category == category))
                  ])
                    Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                            label: Text(c),
                            showCheckmark: false,
                            selected: (category ?? 'All categories') == c,
                            onSelected: (yes) => setState(() => category =
                                yes && c != 'All categories' ? c : null))),
                ])),
          ])),
          SliverList.list(children: [
            if (groups.isEmpty)
              Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(children: [
                    Text(following && search.text.isEmpty && category == null
                        ? 'Follow clubs to see them here.'
                        : 'No clubs match these filters.'),
                    TextButton(
                        onPressed: () => setState(() {
                              search.clear();
                              category = null;
                              following = false;
                            }),
                        child: const Text('Show all clubs')),
                  ])),
            for (final name in clubCategories)
              if (groups[name] case final clubs?) ...[
                Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                    child: Text('$name · ${clubs.length}',
                        style: Theme.of(context).textTheme.titleSmall)),
                for (final club in clubs)
                  _ClubCard(key: ValueKey(club.id), club: club),
              ],
          ]),
        ],
      ),
    );
  }
}

class _ClubCard extends ConsumerStatefulWidget {
  const _ClubCard({super.key, required this.club});
  final ClubModel club;

  @override
  ConsumerState<_ClubCard> createState() => _ClubCardState();
}

class _ClubCardState extends ConsumerState<_ClubCard> {
  bool get _isFollowing => widget.club.isFollowing;
  bool _loading = false;

  Future<void> _toggle() async {
    setState(() => _loading = true);
    try {
      await updateClubFollow(ref, widget.club, !_isFollowing);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t update your followed clubs. Try again.'))));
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
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Logo / Avatar
                  Container(
                    width: 44,
                    height: 44,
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
                                style: AppTextStyles.titleMedium.copyWith(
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
                                color:
                                    colorScheme.primary.withValues(alpha: 0.1),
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
                ],
              ),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                child: Row(children: [
                  Expanded(
                      child: Text(
                          club.memberCount > 0
                              ? '${club.memberCount} ${club.memberCount == 1 ? 'member' : 'members'}'
                              : '',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: textSecondary))),
                  if (club.hasInstagram)
                    TextButton.icon(
                      onPressed: () =>
                          openExternalUrl(context, club.instagramUrl!),
                      icon: const InstagramLogoIcon(size: 16),
                      label: const Text('Instagram'),
                      style: TextButton.styleFrom(
                        foregroundColor: textPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  if (_loading)
                    const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    TextButton.icon(
                        onPressed: _toggle,
                        style: TextButton.styleFrom(
                            foregroundColor: _isFollowing
                                ? textSecondary
                                : AppColors.accentInk(brightness)),
                        icon: Icon(
                            _isFollowing
                                ? Icons.check_rounded
                                : Icons.add_rounded,
                            size: 17),
                        label: Text(_isFollowing ? 'Following' : 'Follow')),
                ])),
          ],
        ),
      ),
    );
  }

  Widget _initials(String name, Color textColor) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    final initials = words.length > 1
        ? words
            .take(2)
            .map((word) => word.characters.first)
            .join()
            .toUpperCase()
        : name.characters.take(2).toString().toUpperCase();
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
