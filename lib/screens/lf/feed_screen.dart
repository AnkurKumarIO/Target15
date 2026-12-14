import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:flutter/material.dart';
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
    final colors = Theme.of(context).colorScheme;
    final activeBranch = ref.watch(activeShellBranchProvider);
    ref.watch(hasUnreadLostFoundProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: (activeBranch == null || activeBranch == 3) &&
          !feed.isLoading,
      routes: const ['/lost-found'],
    );

    ref.listen<String?>(feedProvider.select((state) => state.error),
        (previous, error) {
      if (error != null && error != previous) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
    });

    return Scaffold(
      body: feed.isLoading && feed.posts.isEmpty
          ? const LoadingView()
          : feed.error != null && feed.posts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load Lost & Found posts.'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => ref
                            .read(feedProvider.notifier)
                            .refresh(showLoading: true),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => ref
                      .read(feedProvider.notifier)
                      .refresh(showLoading: true),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text('Find what’s missing',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                  ),
                                  IconButton(
                                    tooltip: 'Search posts',
                                    onPressed: () => showSearch<void>(
                                      context: context,
                                      delegate: _PostSearchDelegate(ref),
                                    ),
                                    icon: const Icon(Icons.search),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SegmentedButton<PostType?>(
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
                              const SizedBox(height: 14),
                              Text(
                                '${posts.length} open ${posts.length == 1 ? 'post' : 'posts'}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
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
                            content: const Text(
                                'Could not refresh Lost & Found data.'),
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
                      if (posts.isEmpty)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                              child: Text(
                                  'No matching posts. Try another filter.')),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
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
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.lostFoundCreate),
        icon: const Icon(Icons.add),
        label: const Text('Post item'),
      ),
    );
  }
}

class _PostSearchDelegate extends SearchDelegate<void> {
  _PostSearchDelegate(this.ref);

  final WidgetRef ref;

  @override
  List<Widget>? buildActions(BuildContext context) => [
        IconButton(
          tooltip: 'Clear search',
          onPressed: () => query = '',
          icon: const Icon(Icons.clear),
        ),
      ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
        tooltip: 'Back',
        onPressed: () => close(context, null),
        icon: const Icon(Icons.arrow_back),
      );

  @override
  Widget buildResults(BuildContext context) {
    ref.read(feedSearchProvider.notifier).state = query;
    close(context, null);
    return const SizedBox.shrink();
  }

  @override
  Widget buildSuggestions(BuildContext context) => ListTile(
        leading: const Icon(Icons.search),
        title:
            Text(query.isEmpty ? 'Search title, category, or location' : query),
        onTap: () {
          ref.read(feedSearchProvider.notifier).state = query;
          close(context, null);
        },
      );
}
