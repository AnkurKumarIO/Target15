import 'package:college_buddy/features/posts/feed_search.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import '../../../roles/presentation/role_provider.dart';
import '../../data/campus_feed_providers.dart';
import '../widgets/feed_pages.dart';
import 'create_post_sheet.dart';

class MainFeedTab extends ConsumerWidget {
  const MainFeedTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(effectiveUserRolesProvider).valueOrNull;
    if (roles == null ||
        !(roles.isAdmin || roles.isCouncilMember) ||
        ref.watch(studentViewModeProvider)) {
      return const SizedBox.shrink();
    }
    final feed = ref.watch(dashboardFeedProvider);
    final search = ref.watch(dashboardSearchProvider);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: FilledButton.icon(
              onPressed: () => showCampusPostComposer(
                context,
                // A user can hold both Council and department roles. Posts
                // created from this dashboard are Council communications and
                // must retain that public designation.
                defaultAuthorRole:
                    roles.isCouncilMember ? 'Council Member' : 'Admin',
              ),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Create post'),
            )),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () => context.push('/my-posts'),
              child: const Text('My Posts'),
            ),
          ]),
          if (!roles.isTrustedCampusPoster)
            Text('New posts go to Student Council for approval.',
                style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          FeedSearch(
              title: 'Published Posts',
              hint: 'Search published posts',
              initialQuery: search,
              onChanged: (value) =>
                  ref.read(dashboardSearchProvider.notifier).state = value),
        ]),
      ),
      Expanded(
          child: feed.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(
          message: 'Could not load campus posts.',
          onRetry: () => ref.invalidate(dashboardFeedProvider),
        ),
        data: (posts) => RefreshIndicator(
          onRefresh: () {
            ref.invalidate(campusPostReadStatsProvider);
            return ref.refresh(dashboardFeedProvider.future);
          },
          child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (posts.isEmpty && search.isNotEmpty)
                  const SliverFillRemaining(
                      child: EmptyView(
                          icon: Icons.search_off,
                          title: 'No matching posts',
                          subtitle: 'Try another search.'))
                else if (posts.isEmpty)
                  const SliverFillRemaining(
                      child: EmptyView(
                          icon: Icons.dynamic_feed_outlined,
                          title: 'No published posts',
                          subtitle: 'Approved campus posts will appear here.'))
                else
                  FeedPages(posts, dashboard: true)
              ]),
        ),
      )),
    ]);
  }
}
