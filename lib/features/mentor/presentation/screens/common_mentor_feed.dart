import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/mentor_providers.dart';

class CommonMentorFeed extends ConsumerWidget {
  const CommonMentorFeed(
      {super.key, required this.active, this.studentView = false});
  final bool studentView;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(commonMentorYearProvider);
    if (year == null) {
      return const EmptyView(
        icon: Icons.groups_outlined,
        title: 'Common feed unavailable',
        subtitle:
            'This feed is for first- and second-year students and their appointed mentors.',
      );
    }
    final posts = ref.watch(commonMentorPostsProvider);
    final canPost = ref.watch(canPostMentorProvider) &&
        ref.watch(currentProfileProvider).valueOrNull?.year == year + 2;
    ref.watch(hasUnreadCommonMentorProvider);
    scheduleMarkRoutesRead(context, ref,
        shouldMark: active && posts.hasValue,
        routes: const [AppRoutes.commonMentorship]);
    return GroupFeed(
      postsAsync: posts,
      groupType: GroupType.mentorYear,
      mentorYear: year,
      canPost: canPost,
      readOnly: !canPost,
      allowDelete: canPost,
      showMarkAsRead: true,
      searchTitle: studentView ? 'Year $year · All departments' : null,
      headerWidget: studentView
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: CampusHeader(
                icon: Icons.groups_outlined,
                title: 'Year $year · All departments',
                subtitle:
                    'Shared with all Year $year students. Only appointed Year ${year + 2} mentors can post.',
              ),
            ),
      emptyTitle: 'No common updates yet',
      emptySubtitle: canPost
          ? 'Tap Post to share an update across departments.'
          : 'Updates from mentors across the institute will appear here.',
      emptyIcon: Icons.campaign_outlined,
    );
  }
}
