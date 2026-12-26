import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/mentor_providers.dart';
import 'common_mentor_feed.dart';
import '../../domain/mentor_models.dart';

class MentorshipScreen extends ConsumerStatefulWidget {
  const MentorshipScreen({super.key, this.openCommon = false});
  final bool openCommon;

  @override
  ConsumerState<MentorshipScreen> createState() => _MentorshipScreenState();
}

class _MentorshipScreenState extends ConsumerState<MentorshipScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
      length: 2, initialIndex: widget.openCommon ? 1 : 0, vsync: this)
    ..addListener(_changed);

  void _changed() => setState(() {});

  @override
  void dispose() {
    _tabs.removeListener(_changed);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final available =
        ref.watch(commonMentorYearProvider) != null || widget.openCommon;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mentorship'),
        bottom: available
            ? CampusTabs(controller: _tabs, tabs: [
                Badge(
                    isLabelVisible: ref.watch(hasUnreadPersonalMentorProvider),
                    child: const Text('My Mentor')),
                Badge(
                    isLabelVisible: ref.watch(hasUnreadCommonMentorProvider),
                    child: const Text('Common Feed')),
              ])
            : null,
      ),
      body: ContentWidth(
          child: available
              ? TabBarView(controller: _tabs, children: [
                  _PersonalFeed(active: _tabs.index == 0),
                  CommonMentorFeed(active: _tabs.index == 1, studentView: true),
                ])
              : const _PersonalFeed(active: true)),
    );
  }
}

class _PersonalFeed extends ConsumerWidget {
  const _PersonalFeed({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mentorsAsync = ref.watch(myAssignedMentorsProvider);
    final postsAsync = ref.watch(menteeMentorPostsProvider);
    ref.watch(hasUnreadPersonalMentorProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: active && postsAsync.hasValue && mentorsAsync.hasValue,
      routes: const ['/mentorship'],
    );

    return mentorsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        message: AppErrorHandler.message(
          e,
          'We couldn’t load your mentorship details.',
        ),
        onRetry: () => ref.invalidate(myAssignedMentorsProvider),
      ),
      data: (mentors) {
        if (mentors.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myAssignedMentorsProvider);
              ref.invalidate(menteeMentorPostsProvider);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyView(
                  icon: Icons.supervisor_account_outlined,
                  title: 'No Student Mentor Assigned',
                  subtitle:
                      'When your department assigns a mentor, their details and updates will appear here.',
                ),
              ],
            ),
          );
        }

        return GroupFeed(
          postsAsync: postsAsync,
          canPost: false,
          readOnly: true,
          allowDelete: false,
          showMarkAsRead: true,
          showReadCount: false,
          groupType: GroupType.mentor,
          scopeId: mentors.first.mentorId,
          emptyTitle: 'No Mentor Updates Yet',
          emptySubtitle:
              'Guidance, resources, and updates from your Student Mentor will appear here.',
          emptyIcon: Icons.campaign_outlined,
          headerWidget: _MentorHeaderList(mentors: mentors),
        );
      },
    );
  }
}

class _MentorHeaderList extends StatelessWidget {
  const _MentorHeaderList({required this.mentors});

  final List<AssignedMentorInfo> mentors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final mentor in mentors) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.supervisor_account_outlined),
              title: Text(mentor.fullName, style: theme.textTheme.titleMedium),
              subtitle: Text(
                  [
                    [
                      if (mentor.departmentCode != null) mentor.departmentCode!,
                      if (mentor.year != null) 'Year ${mentor.year}',
                      mentor.rollNo,
                    ].join(' · '),
                    if (mentor.email.isNotEmpty) mentor.email,
                  ].join('\n'),
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.adaptiveTextSecondary(brightness))),
            ),
          ],
        ],
      ),
    );
  }
}
