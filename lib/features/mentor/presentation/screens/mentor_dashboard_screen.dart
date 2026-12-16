import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/mentor_providers.dart';
import '../../data/mentor_repository.dart';
import '../../domain/mentor_models.dart';
import 'mentor_overview_tab.dart';

/// Student Mentor dashboard with three tabs:
///   1. Overview — metrics & quick actions
///   2. Members — mentees manually selected by the mentor
///   3. Posts — mentorship announcements & resources posted by the mentor
class MentorDashboardScreen extends ConsumerStatefulWidget {
  const MentorDashboardScreen({super.key});

  @override
  ConsumerState<MentorDashboardScreen> createState() =>
      _MentorDashboardScreenState();
}

class _MentorDashboardScreenState extends ConsumerState<MentorDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(_onTabChanged);
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _busy = false;

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String? _currentMentorId() {
    final isDev = ref.read(devModeProvider);
    return ref.read(currentUserProvider)?.id ?? (isDev ? devUser.id : null);
  }

  Future<void> _addMentee(MenteeCandidate candidate) async {
    final mentorId = _currentMentorId();
    if (mentorId == null) return;
    if (ref.read(devModeProvider)) {
      final list = ref.read(devMenteesProvider).toList();
      if (list.any((m) => m.menteeId == candidate.userId)) return;
      list.insert(
        0,
        MenteeAssignment(
          rowId: 'dev-mm-${DateTime.now().microsecondsSinceEpoch}',
          mentorId: mentorId,
          menteeId: candidate.userId,
          fullName: candidate.fullName,
          rollNo: candidate.rollNo,
          email: candidate.email,
          year: candidate.year,
          departmentCode: candidate.departmentCode,
          classLabel: candidate.classLabel,
          createdAt: DateTime.now(),
        ),
      );
      ref.read(devMenteesProvider.notifier).state = list;
    } else {
      await ref.read(mentorRepositoryProvider).addMentee(
            mentorId: mentorId,
            menteeId: candidate.userId,
          );
    }
    ref.invalidate(myMenteesProvider);
  }

  Future<void> _removeMentee(MenteeAssignment mentee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Remove Mentee?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '${mentee.fullName} (${mentee.rollNo}) will be removed from your mentees list.',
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
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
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

    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      if (ref.read(devModeProvider)) {
        ref.read(devMenteesProvider.notifier).state = ref
            .read(devMenteesProvider)
            .where((m) => m.rowId != mentee.rowId)
            .toList();
      } else {
        await ref.read(mentorRepositoryProvider).removeMentee(mentee.rowId);
      }
      ref.invalidate(myMenteesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${mentee.fullName} removed from mentees.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                e,
                'We couldn’t remove this mentee. Refresh and try again.',
              ),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openAddMenteeSheet(List<MenteeAssignment> currentMentees) {
    final mentorId = _currentMentorId();
    if (mentorId == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddMenteeSheet(
        mentorId: mentorId,
        initialMenteeIds: currentMentees.map((m) => m.menteeId).toSet(),
        onAdd: _addMentee,
      ),
    );
  }

  void _openComposePost() {
    final mentorId = _currentMentorId();
    if (mentorId == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ComposePostSheet(
        groupType: GroupType.mentor,
        scopeId: mentorId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final hasAccess = !isStudentView &&
        ((rolesState?.isStudentMentor ?? false) ||
            (rolesState?.isAdmin ?? false));

    if (rolesState != null && !hasAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.mainPage);
      });
      return const Scaffold(body: LoadingView());
    }

    final mentorId = _currentMentorId();
    final menteesAsync = ref.watch(myMenteesProvider);
    final postsAsync = ref.watch(mentorPostsProvider(mentorId));
    final canPost = ref.watch(canPostMentorProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).width <
        (Navigator.canPop(context) ? 440 : 390);
    final addMenteeCallback = menteesAsync.hasValue && !_busy
        ? () => _openAddMenteeSheet(menteesAsync.requireValue)
        : null;

    return DevRoleSwitcher(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          automaticallyImplyLeading: Navigator.canPop(context),
          titleSpacing: Navigator.canPop(context) ? 8 : AppSpacing.md,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Student Mentor',
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: colors.primary),
              ),
              Text(
                'Dashboard',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          actions: [
            StudentViewButton(compact: compact),
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text('$unreadCount'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () => context.push(AppRoutes.notifications),
            ),
            IconButton(
              tooltip: 'My Profile',
              onPressed: () => context.push(AppRoutes.profileView),
              icon: const Icon(Icons.account_circle_outlined),
            ),
            const SignOutIconButton(),
          ],
          bottom: CampusTabs(
            controller: _tabs,
            tabs: const [
              Text('Overview'),
              Text('Members'),
              Text('Posts'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            controller: _tabs,
            children: [
              MentorOverviewTab(
                mentorId: mentorId,
                canPost: canPost,
                onMembers: () => _tabs.animateTo(1),
                onPosts: () => _tabs.animateTo(2),
                onAddMentee: addMenteeCallback,
                onCreatePost: _openComposePost,
              ),
              menteesAsync.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: AppErrorHandler.message(
                    e,
                    'We couldn’t load your mentees list.',
                  ),
                  onRetry: () => ref.invalidate(myMenteesProvider),
                ),
                data: (mentees) =>
                    _membersTab(mentees, addMenteeCallback),
              ),
              GroupFeed(
                postsAsync: postsAsync,
                canPost: canPost,
                allowDelete: !isStudentView,
                showMarkAsRead: false,
                showReadCount: !isStudentView,
                groupType: GroupType.mentor,
                scopeId: mentorId,
                emptyTitle: 'No mentor posts yet',
                emptySubtitle: canPost
                    ? 'Tap Post to share updates, resources, or schedules with your mentees.'
                    : 'Mentorship updates will appear here.',
                emptyIcon: Icons.campaign_outlined,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _membersTab(
    List<MenteeAssignment> mentees,
    VoidCallback? onAdd,
  ) {
    final filtered = mentees.where((m) {
      if (_query.isEmpty) return true;
      return [m.fullName, m.rollNo, m.email, m.classLabel]
          .whereType<String>()
          .join(' ')
          .toLowerCase()
          .contains(_query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (text) =>
                setState(() => _query = text.trim().toLowerCase()),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search mentees by name, roll number or email',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                '${mentees.length} ${mentees.length == 1 ? 'mentee' : 'mentees'}',
                style: AppTextStyles.titleSmall,
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt, size: 17),
                label: const Text('Add Mentee'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(myMenteesProvider),
            child: filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 48),
                      EmptyView(
                        icon: Icons.groups_outlined,
                        title: mentees.isEmpty
                            ? 'No mentees selected yet'
                            : 'No matching mentees',
                        subtitle: mentees.isEmpty
                            ? 'Tap "Add Mentee" to select students manually for your mentorship group.'
                            : 'Try searching with a different name or roll number.',
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _MenteeTile(
                      mentee: filtered[i],
                      busy: _busy,
                      onRemove: () => _removeMentee(filtered[i]),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _MenteeTile extends StatelessWidget {
  const _MenteeTile({
    required this.mentee,
    required this.busy,
    required this.onRemove,
  });

  final MenteeAssignment mentee;
  final bool busy;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final cardColor = AppColors.adaptiveCard(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final initial =
        mentee.fullName.isNotEmpty ? mentee.fullName[0].toUpperCase() : 'M';

    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
          child: Text(
            initial,
            style: TextStyle(
              color: colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          mentee.fullName,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                mentee.rollNo,
                if (mentee.classLabel != null) mentee.classLabel!,
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            if (mentee.email.isNotEmpty)
              Text(
                mentee.email,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: textSecondary),
              ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Remove mentee',
          icon: const Icon(
            Icons.person_remove_outlined,
            size: 19,
            color: AppColors.danger,
          ),
          onPressed: busy ? null : onRemove,
        ),
      ),
    );
  }
}

class _AddMenteeSheet extends ConsumerStatefulWidget {
  const _AddMenteeSheet({
    required this.mentorId,
    required this.initialMenteeIds,
    required this.onAdd,
  });

  final String mentorId;
  final Set<String> initialMenteeIds;
  final Future<void> Function(MenteeCandidate candidate) onAdd;

  @override
  ConsumerState<_AddMenteeSheet> createState() => _AddMenteeSheetState();
}

class _AddMenteeSheetState extends ConsumerState<_AddMenteeSheet> {
  final _searchCtrl = TextEditingController();
  late Set<String> _addedIds;
  List<MenteeCandidate> _results = const [];
  bool _loading = true;
  String? _error;
  String? _addingUserId;

  @override
  void initState() {
    super.initState();
    _addedIds = {...widget.initialMenteeIds};
    _runSearch('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<MenteeCandidate> list;
      if (ref.read(devModeProvider)) {
        final q = query.trim().toLowerCase();
        list = devMenteeCandidates.where((c) {
          if (c.userId == widget.mentorId) return false;
          if (q.isEmpty) return true;
          return '${c.fullName} ${c.rollNo} ${c.email}'
              .toLowerCase()
              .contains(q);
        }).toList();
      } else {
        final raw = await ref
            .read(mentorRepositoryProvider)
            .searchStudentsForMentee(query: query);
        list = raw.where((c) => c.userId != widget.mentorId).toList();
      }
      if (mounted) {
        setState(() {
          _results = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AppErrorHandler.message(
            e,
            'We couldn’t search for students. Try again.',
          );
        });
      }
    }
  }

  Future<void> _handleAdd(MenteeCandidate candidate) async {
    if (_addingUserId != null || _addedIds.contains(candidate.userId)) return;
    setState(() => _addingUserId = candidate.userId);
    try {
      await widget.onAdd(candidate);
      if (mounted) {
        setState(() {
          _addedIds.add(candidate.userId);
          _addingUserId = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${candidate.fullName} added as mentee.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _addingUserId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                e,
                'Could not add mentee. Please try again.',
                duplicate: 'This student is already your mentee.',
              ),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottom),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Mentees',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Search and add students manually to your mentorship group.',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            onChanged: _runSearch,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search by name, roll number or email',
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _runSearch('');
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorView(
                        message: _error!,
                        onRetry: () => _runSearch(_searchCtrl.text),
                      )
                    : _results.isEmpty
                        ? const EmptyView(
                            icon: Icons.person_search_outlined,
                            title: 'No students found',
                            subtitle:
                                'Try searching with a different name, roll number or email.',
                          )
                        : ListView.separated(
                            itemCount: _results.length,
                            separatorBuilder: (_, __) =>
                                Divider(height: 1, color: borderColor),
                            itemBuilder: (context, i) {
                              final c = _results[i];
                              final isAdded = _addedIds.contains(c.userId);
                              final isAdding = _addingUserId == c.userId;
                              return ListTile(
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 2),
                                leading: CircleAvatar(
                                  backgroundColor: theme.colorScheme.primary
                                      .withValues(alpha: 0.12),
                                  child: Text(
                                    c.fullName.isNotEmpty
                                        ? c.fullName[0].toUpperCase()
                                        : 'S',
                                    style: TextStyle(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  c.fullName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    c.rollNo,
                                    if (c.classLabel != null) c.classLabel!,
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                trailing: isAdding
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : isAdded
                                        ? Chip(
                                            avatar: Icon(
                                              Icons.check_circle,
                                              size: 16,
                                              color: AppColors.adaptiveSuccess(
                                                brightness,
                                              ),
                                            ),
                                            label: const Text('Added'),
                                            visualDensity: VisualDensity.compact,
                                          )
                                        : FilledButton.tonal(
                                            onPressed: () => _handleAdd(c),
                                            child: const Text('Add'),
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
