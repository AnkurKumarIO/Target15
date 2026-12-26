import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import '../../domain/group_post_model.dart';
import '../../data/communities_providers.dart';
import 'group_post_card.dart';
import 'compose_post_sheet.dart';

/// Reusable feed used by class, department, TNP, sports, intramural, and club sections.
/// Configuration via parameters; no subclassing needed.
class GroupFeed extends ConsumerWidget {
  const GroupFeed({
    super.key,
    required this.postsAsync,
    required this.canPost,
    required this.groupType,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.emptyIcon,
    this.scopeId,
    this.mentorYear,
    this.headerWidget,
    this.readOnly = false,
    this.canDeleteAny = false,
    this.allowDelete = true,
    this.showMarkAsRead = true,
    this.showReadCount = false,
  });

  final AsyncValue<List<GroupPostModel>> postsAsync;

  /// Whether the current user can create a post in this feed.
  /// Synchronous — resolved from local role state (no async loading).
  final bool canPost;

  final GroupType groupType;
  final String emptyTitle;
  final String emptySubtitle;
  final IconData emptyIcon;
  final String? scopeId;
  final int? mentorYear;
  final Widget? headerWidget;
  final bool readOnly;
  final bool canDeleteAny;
  final bool allowDelete;
  final bool showMarkAsRead;
  final bool showReadCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return postsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message:
              AppErrorHandler.message(e, 'We couldn’t load announcements.'),
          onRetry: () {
            switch (groupType) {
              case GroupType.club:
                if (scopeId != null) {
                  ref.invalidate(clubPostsProvider(scopeId!));
                }
              case GroupType.classGroup:
                ref.invalidate(classPostsProvider(scopeId));
              case GroupType.department:
                ref.invalidate(departmentPostsProvider(scopeId));
              case GroupType.tnp:
                ref.invalidate(tnpPostsProvider(scopeId));
              case GroupType.sports:
                ref.invalidate(sportsPostsProvider(scopeId));
              case GroupType.intramural:
                ref.invalidate(intramuralPostsProvider);
              case GroupType.mentorYear:
                ref.invalidate(commonMentorPostsProvider);
              case GroupType.mentor:
                ref.invalidate(mentorPostsProvider(scopeId));
                ref.invalidate(menteeMentorPostsProvider);
            }
          }),
      data: (posts) {
        final showPost = !readOnly && canPost;
        return Stack(
          children: [
            posts.isEmpty
                ? CustomScrollView(
                    slivers: [
                      if (headerWidget != null)
                        SliverToBoxAdapter(child: headerWidget),
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyView(
                          icon: emptyIcon,
                          title: emptyTitle,
                          subtitle: emptySubtitle,
                        ),
                      ),
                    ],
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(groupPostReadStatsProvider);
                      if (groupType == GroupType.mentorYear) {
                        ref.invalidate(commonMentorPostsProvider);
                      }
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(top: 8, bottom: 100),
                      itemCount: posts.length + (headerWidget != null ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (headerWidget != null && index == 0) {
                          return headerWidget!;
                        }
                        final post =
                            posts[headerWidget != null ? index - 1 : index];
                        return GroupPostCard(
                          post: post,
                          allowDelete: !readOnly && allowDelete,
                          canDeleteAny: !readOnly && allowDelete && canDeleteAny,
                          showMarkAsRead: showMarkAsRead,
                          showReadCount: showReadCount,
                        );
                      },
                    ),
                  ),
            if (showPost)
              Positioned(
                right: 16,
                bottom: 24,
                child: FloatingActionButton.extended(
                  heroTag: 'fab_${groupType.apiValue}',
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Post',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => ComposePostSheet(
                        groupType: groupType,
                        scopeId: scopeId,
                        mentorYear: mentorYear,
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
