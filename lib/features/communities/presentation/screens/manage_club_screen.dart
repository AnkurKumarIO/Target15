import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/domain/club_member_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/club_model.dart';
import '../../domain/group_post_model.dart';
import '../widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';
import '../widgets/group_feed.dart';
import 'club_overview_tab.dart';

/// Club Head / delegated core member interface.
///
/// Shows the club roster and lets the head:
///   • add members from the students who follow the club
///   • promote / demote between 'member' and 'core_member'
///   • grant or revoke posting rights (can_post)
///   • delegate member management (can_manage_members, core members only)
///   • remove members
///
/// Everyone here signed in with their normal student account — the head
/// powers come from their `club_members` row (see AUTH_AND_ROLES_GUIDE.md).
class ManageClubScreen extends ConsumerStatefulWidget {
  const ManageClubScreen({super.key, required this.clubId});
  final String clubId;

  @override
  ConsumerState<ManageClubScreen> createState() => _ManageClubScreenState();
}

class _ManageClubScreenState extends ConsumerState<ManageClubScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this)
    ..addListener(_tabChanged);
  void _tabChanged() => setState(() {});
  bool _busy = false;

  ClubModel? _club() {
    final clubs = ref.watch(clubsListProvider).valueOrNull;
    if (clubs == null) return null;
    for (final c in clubs) {
      if (c.id == widget.clubId) return c;
    }
    return null;
  }

  Future<void> _run(Future<void> Function() action, String okMsg) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(okMsg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t confirm this change. Refresh the member list.',
                duplicate: 'This student is already a member.'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refreshRoster() {
    if (!mounted) return;
    ref.invalidate(clubStatsProvider(widget.clubId));
    ref.invalidate(clubMembersProvider(widget.clubId));
  }

  // ── Member actions ──────────────────────────────────────────────────────────

  Future<void> _setRole(ClubMemberModel member, String newRole) async {
    final isDev = ref.read(devModeProvider);
    await _run(() async {
      if (isDev) {
        final list = ref.read(devClubMembersProvider).toList();
        final i = list.indexWhere((m) => m.id == member.id);
        if (i == -1) return;
        final canPost = newRole == 'core_member';
        list[i] = list[i].copyWith(
          role: newRole,
          canPost: canPost,
          canManageMembers: false,
        );
        ref.read(devClubMembersProvider.notifier).state = list;
      } else {
        await ref.read(communitiesRepositoryProvider).updateClubMember(
              memberRowId: member.id,
              role: newRole,
            );
      }
    }, '${member.fullName ?? 'Member'} is now ${newRole == 'core_member' ? 'a Core Member' : 'a Member'}');
    _refreshRoster();
  }

  Future<void> _setFlag(
    ClubMemberModel member, {
    required bool canPost,
    required bool canManage,
  }) async {
    final isDev = ref.read(devModeProvider);
    await _run(() async {
      if (isDev) {
        final list = ref.read(devClubMembersProvider).toList();
        final i = list.indexWhere((m) => m.id == member.id);
        if (i == -1) return;
        list[i] = list[i].copyWith(
          canPost: canPost,
          canManageMembers: canManage,
        );
        ref.read(devClubMembersProvider.notifier).state = list;
      } else {
        await ref.read(communitiesRepositoryProvider).updateClubMember(
              memberRowId: member.id,
              canPost: canPost,
              canManageMembers: canManage,
            );
      }
    }, 'Permissions updated');
    _refreshRoster();
  }

  Future<void> _removeMember(ClubMemberModel member) async {
    final isDev = ref.read(devModeProvider);
    await _run(() async {
      if (isDev) {
        ref.read(devClubMembersProvider.notifier).state = ref
            .read(devClubMembersProvider)
            .where((m) => m.id != member.id)
            .toList();
      } else {
        await ref
            .read(communitiesRepositoryProvider)
            .removeClubMember(member.id);
      }
    }, '${member.fullName ?? 'Member'} removed from the club');
    _refreshRoster();
  }

  Future<void> _addMember(String userId, String fullName, String role) async {
    final isDev = ref.read(devModeProvider);
    await _run(() async {
      if (isDev) {
        final list = ref.read(devClubMembersProvider).toList();
        list.add(ClubMemberModel(
          id: 'dev-cm-${DateTime.now().millisecondsSinceEpoch}',
          clubId: widget.clubId,
          userId: userId,
          role: role,
          canPost: role == 'core_member',
          fullName: fullName,
        ));
        ref.read(devClubMembersProvider.notifier).state = list;
      } else {
        await ref.read(communitiesRepositoryProvider).addClubMember(
              clubId: widget.clubId,
              userId: userId,
              role: role,
            );
      }
    }, '$fullName added to the club');
    _refreshRoster();
  }

  // ── UI ─────────────────────────────────────────────────────────────────────

  void _openMemberSheet(ClubMemberModel member, bool canManage) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MemberActionSheet(
        member: member,
        canManage: canManage,
        busy: _busy,
        onSetRole: (role) => _setRole(member, role),
        onSetFlags: (canPost, canManageM) =>
            _setFlag(member, canPost: canPost, canManage: canManageM),
        onRemove: () => _removeMember(member),
      ),
    );
  }

  void _openAddMemberSheet(List<ClubMemberModel> currentMembers) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddFollowerSheet(
        clubId: widget.clubId,
        existingMemberIds: currentMembers.map((m) => m.userId).toSet(),
        onAdd: (userId, name, role) => _addMember(userId, name, role),
      ),
    );
  }

  void _openPost() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          ComposePostSheet(groupType: GroupType.club, scopeId: widget.clubId),
    );
  }
  void _openCampusPost() {
    // Campus-wide announcement on behalf of this club, authored under the
    // manager's club designation and sent to Student Council for approval.
    final rolesState = ref.read(effectiveUserRolesProvider).asData?.value;
    final postingRole = (rolesState?.isClubHeadOf(widget.clubId) ?? false)
        ? 'Club Head'
        : 'Core Member';
    showCampusPostComposer(
      context,
      requireApproval: true,
      defaultAuthorRole: postingRole,
      clubId: widget.clubId,
    );
  }

  bool _coreOnly = false;
  String _query = '';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _showMembers({bool coreOnly = false}) {
    _search.clear();
    setState(() {
      _query = '';
      _coreOnly = coreOnly;
    });
    _tabs.animateTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(effectiveUserRolesProvider);
    if (roles.isLoading && !roles.hasValue) {
      return const Scaffold(body: LoadingView());
    }
    final isHead = ref.watch(isClubHeadProvider(widget.clubId));
    final canManage = ref.watch(canManageClubProvider(widget.clubId));
    if (!canManage) {
      return Scaffold(
        appBar: AppBar(
            title: const Text('Manage Club'),
            actions: const [StudentViewButton()]),
        body: const ErrorView(
            message:
                'Only the club head or a delegated core member can access this screen.'),
      );
    }
    final canPost = ref.watch(canPostClubProvider(widget.clubId));
    final members = ref.watch(clubMembersProvider(widget.clubId));
    final posts = ref.watch(clubPostsProvider(widget.clubId));
    final club = _club();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).width <
        (Navigator.canPop(context) ? 440 : 390);
    final unread = ref.watch(unreadNotificationsCountProvider);
    final unreadClub = ref.watch(unreadClubIdsProvider).contains(widget.clubId);
    if (unreadClub && _tabs.index == 2 && !_tabs.indexIsChanging) {
      scheduleMarkRoutesRead(context, ref,
          shouldMark: posts.hasValue, routes: ['/clubs/${widget.clubId}']);
    }
    final addMember = members.hasValue && !_busy
        ? () => _openAddMemberSheet(members.requireValue)
        : null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        automaticallyImplyLeading: Navigator.canPop(context),
        titleSpacing: 8,
        leadingWidth: 42,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isHead ? 'Club Head' : 'Core Member',
              style:
                  theme.textTheme.labelMedium?.copyWith(color: colors.primary)),
          Text('Dashboard',
              style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurface, fontWeight: FontWeight.w700)),
        ]),
        actions: [
          StudentViewButton(compact: compact),
          IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.notifications_outlined)),
              onPressed: () => context.push(AppRoutes.notifications)),
          IconButton(
              tooltip: 'My Profile',
              onPressed: () => context.push(AppRoutes.profileView),
              icon: const Icon(Icons.account_circle_outlined)),
          const SignOutIconButton(),
        ],
        bottom: CampusTabs(controller: _tabs, tabs: [
          const Text('Overview'),
          const Text('Members'),
          Badge(isLabelVisible: unreadClub, child: const Text('Club Posts'))
        ]),
      ),
      body: SafeArea(
          child: Column(children: [
        if (_tabs.index != 0 && club != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(club.name, style: theme.textTheme.titleSmall))),
        Expanded(
            child: TabBarView(controller: _tabs, children: [
          ClubOverviewTab(
            clubId: widget.clubId,
            club: club,
            isHead: isHead,
            canPost: canPost,
            onMembers: () => _showMembers(),
            onCore: () => _showMembers(coreOnly: true),
            onPosts: () => _tabs.animateTo(2),
            onAdd: addMember,
            onPost: _openPost,
            onCampusPost: _openCampusPost,
          ),
          members.when(
            loading: () => const LoadingView(),
            error: (_, __) => ErrorView(
                message: 'Could not load the club roster.',
                onRetry: () =>
                    ref.invalidate(clubMembersProvider(widget.clubId))),
            data: (roster) => _membersTab(roster, isHead, addMember),
          ),
          GroupFeed(
              postsAsync: posts,
              canPost: canPost,
              showMarkAsRead: false,
              showReadCount: true,
              groupType: GroupType.club,
              scopeId: widget.clubId,
              emptyTitle: 'No club posts yet',
              emptySubtitle: canPost
                  ? 'Publish the first update for your followers.'
                  : 'Published club updates will appear here.',
              emptyIcon: Icons.campaign_outlined),
        ])),
      ])),
    );
  }

  Widget _membersTab(
      List<ClubMemberModel> members, bool isHead, VoidCallback? onAdd) {
    final filtered = members
        .where((m) =>
            (!_coreOnly || m.isCoreMember) &&
            [m.fullName, m.rollNo, m.email]
                .whereType<String>()
                .join(' ')
                .toLowerCase()
                .contains(_query))
        .toList();
    return Column(children: [
      Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _search,
            onChanged: (text) =>
                setState(() => _query = text.trim().toLowerCase()),
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search by name, roll number or email',
                isDense: true,
                border: OutlineInputBorder()),
          )),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            FilterChip(
                label: const Text('Core only'),
                selected: _coreOnly,
                onSelected: (value) => setState(() => _coreOnly = value)),
            const Spacer(),
            FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt, size: 17),
                label: const Text('Add Member')),
          ])),
      Expanded(
          child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(clubMembersProvider(widget.clubId));
          try {
            await ref.read(clubMembersProvider(widget.clubId).future);
          } catch (_) {
            // The roster's AsyncValue shows the retry action.
          }
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: filtered.isEmpty ? 1 : filtered.length,
          itemBuilder: (context, i) {
            if (filtered.isEmpty) {
              return Center(
                  child: Text(members.isEmpty
                      ? 'No members yet'
                      : 'No matching members'));
            }
            final member = filtered[i];
            return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _MemberTile(
                  member: member,
                  busy: _busy,
                  canManage: isHead,
                  onTap: isHead && !member.isHead && !_busy
                      ? () => _openMemberSheet(member, isHead)
                      : null,
                ));
          },
        ),
      )),
    ]);
  }
}

// ── Member tile ──────────────────────────────────────────────────────────────

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.busy,
    required this.canManage,
    required this.onTap,
  });

  final ClubMemberModel member;
  final bool busy;
  final bool canManage;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final cardColor = AppColors.adaptiveCard(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);

    final name = member.fullName ?? 'Unnamed';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'S';

    Color roleColor(Color c) => member.isHead
        ? colorScheme.primary
        : member.isCoreMember
            ? AppColors.accentInk(brightness)
            : c;

    return Opacity(
      opacity: busy ? 0.55 : 1,
      child: Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: roleColor(textSecondary).withValues(alpha: .12),
            child: Text(
              initial,
              style: TextStyle(
                color: roleColor(textSecondary),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: member.isHead
                      ? colorScheme.primary.withValues(alpha: 0.12)
                      : member.isCoreMember
                          ? AppColors.accentInk(brightness)
                              .withValues(alpha: 0.12)
                          : surfaceVariant,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  member.displayRole,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: roleColor(textMuted),
                  ),
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  if (member.rollNo != null && member.rollNo!.isNotEmpty)
                    member.rollNo!,
                  if (member.email != null) member.email!,
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              if (member.canPost || member.canManageMembers) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: [
                    if (member.canPost)
                      _flagChip('can post', Icons.edit_outlined, textSecondary,
                          surfaceVariant),
                    if (member.canManageMembers)
                      _flagChip('can manage', Icons.manage_accounts_outlined,
                          textSecondary, surfaceVariant),
                  ],
                ),
              ],
            ],
          ),
          trailing: member.isHead
              ? Icon(Icons.workspace_premium_outlined,
                  color: colorScheme.primary)
              : onTap != null
                  ? const Icon(Icons.chevron_right)
                  : null,
        ),
      ),
    );
  }

  Widget _flagChip(String label, IconData icon, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Member action sheet ───────────────────────────────────────────────────────

class _MemberActionSheet extends StatefulWidget {
  const _MemberActionSheet({
    required this.member,
    required this.canManage,
    required this.busy,
    required this.onSetRole,
    required this.onSetFlags,
    required this.onRemove,
  });

  final ClubMemberModel member;
  final bool canManage;
  final bool busy;
  final Future<void> Function(String role) onSetRole;
  final Future<void> Function(bool canPost, bool canManage) onSetFlags;
  final Future<void> Function() onRemove;

  @override
  State<_MemberActionSheet> createState() => _MemberActionSheetState();
}

class _MemberActionSheetState extends State<_MemberActionSheet> {
  late String _role;
  late bool _canPost;
  late bool _canManage;

  @override
  void initState() {
    super.initState();
    _role = widget.member.role;
    _canPost = widget.member.canPost;
    _canManage = widget.member.canManageMembers;
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.member;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              member.fullName ?? 'Member',
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
            Text(
              [
                if (member.rollNo != null) member.rollNo!,
                member.displayRole,
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            const SizedBox(height: 20),
            if (member.isHead) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surfaceVariant,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 18, color: textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This is the club head, assigned by the Student '
                        'Council. Only SC can change the head.',
                        style: TextStyle(
                          fontSize: 12,
                          color: textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Text(
                'Role',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'member',
                    label: Text('Member'),
                    icon: Icon(Icons.person_outline, size: 16),
                  ),
                  ButtonSegment(
                    value: 'core_member',
                    label: Text('Core'),
                    icon: Icon(Icons.star_outline, size: 16),
                  ),
                ],
                selected: {_role},
                onSelectionChanged: (s) => setState(() {
                  _role = s.first;
                  if (_role == 'member') {
                    _canPost = false;
                    _canManage = false;
                  }
                }),
              ),
              const SizedBox(height: 18),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Can post to club feed',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: textPrimary)),
                subtitle: Text(
                  'Publish directly to the club feed without approval.',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
                value: _canPost,
                onChanged: (v) => setState(() => _canPost = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Can manage members',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: textPrimary)),
                subtitle: Text(
                  _role == 'core_member'
                      ? 'Delegate full member management (deputy head).'
                      : 'Only Core Members can be delegated this.',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
                value: _canManage,
                onChanged: _role == 'core_member'
                    ? (v) => setState(() => _canManage = v)
                    : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                      ),
                      onPressed: widget.busy
                          ? null
                          : () async {
                              await widget.onRemove();
                              if (context.mounted) Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.person_remove_outlined, size: 18),
                      label: const Text('Remove from Club'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: widget.busy
                          ? null
                          : () async {
                              if (_role != member.role) {
                                await widget.onSetRole(_role);
                              }
                              if (_canPost != member.canPost ||
                                  _canManage != member.canManageMembers) {
                                await widget.onSetFlags(_canPost, _canManage);
                              }
                              if (context.mounted) Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Add follower sheet ───────────────────────────────────────────────────────

class _AddFollowerSheet extends ConsumerStatefulWidget {
  const _AddFollowerSheet({
    required this.clubId,
    required this.existingMemberIds,
    required this.onAdd,
  });

  final String clubId;
  final Set<String> existingMemberIds;
  final Future<void> Function(String userId, String name, String role) onAdd;

  @override
  ConsumerState<_AddFollowerSheet> createState() => _AddFollowerSheetState();
}

class _AddFollowerSheetState extends ConsumerState<_AddFollowerSheet> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;
  bool _searched = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _searched = true;
    });
    try {
      if (ref.read(devModeProvider)) {
        // Dev mode: fake a few followers.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final q = _searchCtrl.text.trim().toLowerCase();
        final all = [
          {
            'user_id': 'dev-user-004',
            'profile': {
              'id': 'dev-user-004',
              'full_name': 'Student 03',
              'roll_no': 'BT23CSE031',
              'email': 'student03@example.com',
            },
          },
          {
            'user_id': 'dev-user-005',
            'profile': {
              'id': 'dev-user-005',
              'full_name': 'Student 04',
              'roll_no': 'BT23CSE044',
              'email': 'student04@example.com',
            },
          },
        ];
        _results = all
            .where((r) => !widget.existingMemberIds.contains(r['user_id']))
            .where((r) {
          final p = r['profile'] as Map<String, dynamic>;
          if (q.isEmpty) return true;
          return (p['full_name'] as String).toLowerCase().contains(q) ||
              (p['roll_no'] as String).toLowerCase().contains(q);
        }).toList();
      } else {
        _results =
            await ref.read(communitiesRepositoryProvider).searchClubFollowers(
                  widget.clubId,
                  query: _searchCtrl.text,
                );
        _results = _results
            .where((r) => !widget.existingMemberIds.contains(r['user_id']))
            .toList();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t search club followers. Please try again.'))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickRoleAndAdd(Map<String, dynamic> follower) async {
    final profile = follower['profile'] as Map<String, dynamic>;
    final name = (profile['full_name'] as String?) ?? 'Student';
    final role = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Add $name as'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'member'),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.person_outline),
              title: Text('Member'),
              subtitle: Text('No posting rights by default'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'core_member'),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.star_outline),
              title: Text('Core Member'),
              subtitle: Text('Can post to the club feed'),
            ),
          ),
        ],
      ),
    );
    if (role == null) return;
    await widget.onAdd(follower['user_id'] as String, name, role);
    if (mounted) {
      setState(() {
        _results.removeWhere((r) => r['user_id'] == follower['user_id']);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Add Member',
            style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Only students who follow this club can be added.',
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Search followers by name or roll number',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward, size: 20),
                onPressed: _loading ? null : _search,
              ),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                borderSide: BorderSide(color: borderColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: LoadingView(),
            )
          else if (!_searched)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Type a name and tap search',
                  style: TextStyle(color: textSecondary, fontSize: 13),
                ),
              ),
            )
          else if (_results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No eligible followers found.\nStudents must follow the '
                  'club from the Clubs tab first.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textSecondary, fontSize: 13),
                ),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, i) {
                  final follower = _results[i];
                  final profile = follower['profile'] as Map<String, dynamic>;
                  final name = (profile['full_name'] as String?) ?? 'Student';
                  final roll = (profile['roll_no'] as String?) ?? '—';
                  final email = (profile['email'] as String?) ?? '';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: surfaceVariant,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'S',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: textSecondary,
                        ),
                      ),
                    ),
                    title: Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '$roll · $email',
                      style: TextStyle(fontSize: 11, color: textSecondary),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.add_circle, color: colorScheme.primary),
                      onPressed: () => _pickRoleAndAdd(follower),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
