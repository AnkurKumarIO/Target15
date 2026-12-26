import 'package:college_buddy/features/roles/presentation/widgets/dashboard_roster.dart';
import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/widgets/app_search_field.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dashboard_actions.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/mentor_providers.dart';
import '../../domain/mentor_models.dart';
import 'mentor_overview_tab.dart';
import 'common_mentor_feed.dart';

/// Student Mentor dashboard with four tabs:
///   1. Overview — metrics & quick actions
///   2. Members — department-assigned mentees
///   3. Posts — updates for assigned mentees
///   4. Common Feed — updates for the whole year
class MentorDashboardScreen extends ConsumerStatefulWidget {
  const MentorDashboardScreen({super.key});

  @override
  ConsumerState<MentorDashboardScreen> createState() =>
      _MentorDashboardScreenState();
}

class _MentorDashboardScreenState extends ConsumerState<MentorDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this)
    ..addListener(_onTabChanged);
  final _searchCtrl = TextEditingController();
  String _query = '';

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
    final hasAccess = !isStudentView && (rolesState?.isStudentMentor ?? false);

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

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return DevRoleSwitcher(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          automaticallyImplyLeading: Navigator.canPop(context),
          titleSpacing: Navigator.canPop(context) ? 8 : AppSpacing.md,
          title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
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
              )),
          actions: const [DashboardActions()],
          bottom: CampusTabs(
            controller: _tabs,
            tabs: [
              const Text('Overview'),
              const Text('Mentees'),
              const Text('Posts'),
              Badge(
                isLabelVisible: ref.watch(hasUnreadCommonMentorProvider),
                child: const Text('Common Feed'),
              ),
            ],
          ),
        ),
        body: ContentWidth.dashboard(
            child: SafeArea(
          child: TabBarView(
            controller: _tabs,
            children: [
              MentorOverviewTab(
                mentorId: mentorId,
                canPost: canPost,
                onMembers: () => _tabs.animateTo(1),
                onPosts: () => _tabs.animateTo(2),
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
                data: (mentees) => _membersTab(mentees),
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
              CommonMentorFeed(active: _tabs.index == 3),
            ],
          ),
        )),
      ),
    );
  }

  Widget _membersTab(
    List<MenteeAssignment> mentees,
  ) {
    final filtered = mentees.where((m) {
      if (_query.isEmpty) return true;
      return [m.fullName, m.rollNo, m.email, m.classLabel]
          .whereType<String>()
          .join(' ')
          .toLowerCase()
          .contains(_query);
    }).toList();

    return DashboardRoster(
        search: AppSearchField(
            controller: _searchCtrl,
            hint: 'Search mentees by name, roll number or email',
            onChanged: (text) =>
                setState(() => _query = text.trim().toLowerCase())),
        header: Text(
          '${mentees.length} ${mentees.length == 1 ? 'mentee' : 'mentees'}',
          style: AppTextStyles.titleSmall,
        ),
        empty: EmptyView(
          icon: Icons.groups_outlined,
          title: mentees.isEmpty
              ? 'No mentees assigned yet'
              : 'No matching mentees',
          subtitle: mentees.isEmpty
              ? 'Your department will assign students to your mentorship group.'
              : 'Try searching with a different name or roll number.',
        ),
        onRefresh: () async => ref.invalidate(myMenteesProvider),
        itemCount: filtered.length,
        itemBuilder: (context, i) => _MenteeTile(mentee: filtered[i]));
  }
}

class _MenteeTile extends StatelessWidget {
  const _MenteeTile({
    required this.mentee,
  });

  final MenteeAssignment mentee;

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
                style: AppTextStyles.bodySmall.copyWith(color: textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}
