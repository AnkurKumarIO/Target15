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
import '../../domain/mentor_models.dart';

/// Read-only mentorship view for normal students (mentees).
/// Shows their assigned Student Mentor(s) and all posts published by them.
class MentorshipScreen extends ConsumerWidget {
  const MentorshipScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mentorsAsync = ref.watch(myAssignedMentorsProvider);
    final postsAsync = ref.watch(menteeMentorPostsProvider);
    ref.watch(hasUnreadMentorshipProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postsAsync.hasValue,
      routes: const ['/mentorship'],
    );

    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'My Mentor',
          style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
        ),
      ),
      body: mentorsAsync.when(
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
                        'When a Student Mentor adds you as their mentee, their details and updates will appear here.',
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
            emptyTitle: 'No Mentor Updates Yet',
            emptySubtitle:
                'Guidance, resources, and updates from your Student Mentor will appear here.',
            emptyIcon: Icons.campaign_outlined,
            headerWidget: _MentorHeaderList(mentors: mentors),
          );
        },
      ),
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
            CampusHeader(
              margin: const EdgeInsets.only(bottom: 8),
              icon: Icons.supervisor_account_outlined,
              title: mentor.fullName,
              subtitle: [
                'Student Mentor',
                if (mentor.departmentCode != null) mentor.departmentCode!,
                if (mentor.year != null) 'Year ${mentor.year}',
                mentor.rollNo,
              ].join(' · '),
            ),
            if (mentor.email.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  mentor.email,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
