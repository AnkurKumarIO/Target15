import 'package:college_buddy/features/posts/feed_search.dart';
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
class GroupFeed extends ConsumerStatefulWidget {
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
  ConsumerState<GroupFeed> createState() => _GroupFeedState();
}

class _GroupFeedState extends ConsumerState<GroupFeed> {
  String query = '';
  @override
  void didUpdateWidget(GroupFeed old) {
    super.didUpdateWidget(old);
    if (old.groupType != widget.groupType ||
        old.scopeId != widget.scopeId ||
        old.mentorYear != widget.mentorYear) {
      query = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.groupType;
    final hint = switch (type) {
      GroupType.club => 'Search club posts',
      GroupType.classGroup => 'Search class notices',
      GroupType.department => 'Search department notices',
      GroupType.tnp => 'Search companies and opportunities',
      GroupType.sports => 'Search sports notices',
      GroupType.intramural => 'Search intramural events',
      GroupType.mentor => 'Search mentor updates',
      GroupType.mentorYear => 'Search common feed',
    };
    final source = widget.postsAsync.asData?.value;
    final search = (
      type: type,
      scope: widget.scopeId,
      year: widget.mentorYear,
      query: query,
      source: source ?? const <GroupPostModel>[]
    );
    final searching = query.isNotEmpty && source != null;
    final postsAsync =
        searching ? ref.watch(groupSearchProvider(search)) : widget.postsAsync;
    return Column(children: [
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: FeedSearch(
              key: ValueKey((type, widget.scopeId, widget.mentorYear)),
              hint: hint,
              onChanged: (value) => setState(() => query = value))),
      Expanded(child: _body(postsAsync, searching ? search : null)),
    ]);
  }

  Widget _body(
      AsyncValue<List<GroupPostModel>> postsAsync, GroupSearch? search) {
    final groupType = widget.groupType;
    final scopeId = widget.scopeId;
    final headerWidget = search == null ? widget.headerWidget : null;
    return postsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message:
              AppErrorHandler.message(e, 'We couldn’t load announcements.'),
          onRetry: () {
            if (search != null) {
              ref.invalidate(groupSearchProvider(search));
              return;
            }
            switch (groupType) {
              case GroupType.club:
                if (scopeId != null) {
                  ref.invalidate(clubPostsProvider(scopeId));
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
        final showPost = !widget.readOnly && widget.canPost;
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
                          icon: search == null
                              ? widget.emptyIcon
                              : Icons.search_off,
                          title: search == null
                              ? widget.emptyTitle
                              : 'No matching posts',
                          subtitle: search == null
                              ? widget.emptySubtitle
                              : 'Try another keyword or filename.',
                        ),
                      ),
                    ],
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(groupPostReadStatsProvider);
                      if (search != null) {
                        ref.invalidate(groupSearchProvider(search));
                      }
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
                          return headerWidget;
                        }
                        final post =
                            posts[headerWidget != null ? index - 1 : index];
                        return GroupPostCard(
                          key: ValueKey(post.id),
                          post: post,
                          allowDelete: !widget.readOnly && widget.allowDelete,
                          canDeleteAny: !widget.readOnly &&
                              widget.allowDelete &&
                              widget.canDeleteAny,
                          showMarkAsRead: widget.showMarkAsRead,
                          showReadCount: widget.showReadCount,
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
                        mentorYear: widget.mentorYear,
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
