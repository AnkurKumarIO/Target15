import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import '../../domain/campus_post_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';

class MyPostsScreen extends ConsumerWidget {
  const MyPostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(myPostsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: const Text('My Submissions', style: AppTextStyles.titleMedium),
      ),
      body: ContentWidth(
          child: postsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            message: AppErrorHandler.message(
                e, 'We couldn’t load your submissions.'),
            onRetry: () => ref.invalidate(myPostsProvider)),
        data: (posts) {
          if (posts.isEmpty) {
            return const EmptyView(
              icon: Icons.post_add_outlined,
              title: 'No Submissions Yet',
              subtitle:
                  'Posts you submit for campus approval will appear here.',
            );
          }

          return RefreshIndicator(
            color: colorScheme.primary,
            backgroundColor: colorScheme.surface,
            onRefresh: () async {
              ref.invalidate(campusPostReadStatsProvider);
              return ref.refresh(myPostsProvider);
            },
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: posts.length + 1,
              itemBuilder: (context, i) => i == 0
                  ? CampusHeader(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      icon: Icons.fact_check_outlined,
                      title: 'Submission status',
                      subtitle:
                          '${posts.where((p) => p.status == PostStatus.pending).length} pending · ${posts.where((p) => p.status == PostStatus.approved).length} approved · ${posts.where((p) => p.status == PostStatus.rejected).length} rejected')
                  : CampusPostCard(
                      post: posts[i - 1],
                      showStatusBadge: true,
                      allowDelete: true,
                      showMarkAsRead: false,
                      showReadCount: true,
                    ),
            ),
          );
        },
      )),
    );
  }
}
