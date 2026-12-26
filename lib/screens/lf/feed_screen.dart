import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/features/posts/feed_search.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_routes.dart';
import '../../core/supabase/supabase_client.dart';
import '../../features/notifications/presentation/notifications_controller.dart';
import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';
import '../../widgets/lf/feed_card.dart';

class LostFoundFeedScreen extends ConsumerWidget {
  const LostFoundFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(filteredPostsProvider);
    final feed = ref.watch(feedProvider);
    final selectedType = ref.watch(selectedPostTypeProvider);
    final user = ref.watch(currentUserProvider);
    final userId = user?.id ?? 'demo-current-user';
    final email = user?.email;
    final userName = email == null ? 'Campus member' : email.split('@').first;

    ref.watch(hasUnreadLostFoundProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: !feed.isLoading,
      routes: const ['/lost-found'],
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const Flexible(
              child: Text('Lost & Found', overflow: TextOverflow.ellipsis)),
          if (feed.posts.isNotEmpty || (!feed.isLoading && feed.error == null))
            Text('  ·  ${posts.length} open',
                style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      body: ContentWidth(
          child: feed.isLoading && feed.posts.isEmpty
              ? const LoadingView()
              : feed.error != null && feed.posts.isEmpty
                  ? ErrorView(
                      message: feed.error!,
                      retryLabel: 'Try again',
                      onRetry: () => ref
                          .read(feedProvider.notifier)
                          .refresh(showLoading: true))
                  : RefreshIndicator(
                      onRefresh: () => ref
                          .read(feedProvider.notifier)
                          .refresh(showLoading: true),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          PinnedFeedSearch(
                            child: FeedSearch(
                                alwaysVisible: true,
                                hint: 'Search items, categories or locations',
                                initialQuery: ref.watch(feedSearchProvider),
                                onChanged: (value) => ref
                                    .read(feedSearchProvider.notifier)
                                    .state = value),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                              child: SegmentedButton<PostType?>(
                                expandedInsets: EdgeInsets.zero,
                                segments: const [
                                  ButtonSegment(
                                      value: null, label: Text('All')),
                                  ButtonSegment(
                                      value: PostType.lost,
                                      label: Text('Lost')),
                                  ButtonSegment(
                                      value: PostType.found,
                                      label: Text('Found')),
                                ],
                                selected: {selectedType},
                                onSelectionChanged: (selection) => ref
                                    .read(selectedPostTypeProvider.notifier)
                                    .state = selection.first,
                                showSelectedIcon: false,
                              ),
                            ),
                          ),
                          if (feed.isLoading)
                            const SliverToBoxAdapter(
                              child: LinearProgressIndicator(minHeight: 2),
                            ),
                          if (feed.error != null && feed.posts.isNotEmpty)
                            SliverToBoxAdapter(
                              child: MaterialBanner(
                                content: Text(feed.error!),
                                actions: [
                                  TextButton(
                                    onPressed: () => ref
                                        .read(feedProvider.notifier)
                                        .refresh(showLoading: true),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          if (feed.posts.isEmpty)
                            const SliverFillRemaining(
                                hasScrollBody: false,
                                child: EmptyView(
                                    icon: Icons.find_in_page_outlined,
                                    title: 'No open items',
                                    subtitle:
                                        'Lost and found reports will appear here.'))
                          else if (posts.isEmpty)
                            const SliverFillRemaining(
                              hasScrollBody: false,
                              child: EmptyView(
                                  icon: Icons.search_off,
                                  title: 'No matching posts',
                                  subtitle: 'Try another filter.'),
                            )
                          else
                            SliverPadding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 100),
                              sliver: SliverList.builder(
                                itemCount: posts.length,
                                itemBuilder: (context, index) => FeedCard(
                                  post: posts[index],
                                  currentUserId: userId,
                                  currentUserName: userName,
                                ),
                              ),
                            ),
                        ],
                      ),
                    )),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.lostFoundCreate),
        icon: const Icon(Icons.add),
        label: const Text('Post item'),
      ),
    );
  }
}
