import 'package:college_buddy/features/posts/post_layout.dart';
import 'package:college_buddy/features/saved/save_button.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import '../../core/constants/design_tokens.dart';
import 'package:college_buddy/features/posts/post_author.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';
import 'comment_sheet.dart';
import 'post_image_carousel.dart';

class FeedCard extends ConsumerWidget {
  const FeedCard({
    super.key,
    required this.post,
    required this.currentUserId,
    required this.currentUserName,
  });

  final PostModel post;
  final String currentUserId;
  final String currentUserName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final isLiked = post.likedBy.contains(currentUserId);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final typeColor = post.type == PostType.lost
        ? (dark ? Colors.red.shade200 : Colors.red.shade900)
        : (dark ? Colors.teal.shade200 : Colors.teal.shade800);

    return PostSurface(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PostAuthor(
                  name: post.userName,
                  role: 'Student',
                  showAvatar: true,
                  createdAt: post.createdAt),
              AppSpacing.gapH8,
              PostMetadata(labels: [
                PostBadge(post.type.name.toUpperCase(), typeColor),
                if (post.category.isNotEmpty)
                  PostBadge(post.category, colorScheme.onSurfaceVariant),
              ], actions: [
                SaveButton(post),
                if (watchCanDelete(ref, PostSource.lostFound, post.userId))
                  PopupMenuButton<String>(
                    tooltip: 'Post actions',
                    onSelected: (value) async {
                      if (value == 'delete') {
                        await confirmPostDeletion(
                          context,
                          PostSource.lostFound,
                          post.id,
                          post.title,
                        );
                      } else if (value == 'resolve') {
                        await ref
                            .read(feedProvider.notifier)
                            .markResolved(post.id);
                      }
                    },
                    itemBuilder: (_) => [
                      if (post.userId == currentUserId)
                        const PopupMenuItem(
                          value: 'resolve',
                          child: Text('Mark as resolved'),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete post'),
                      ),
                    ],
                  ),
              ]),
            ]),
          ),
          PostImageCarousel(imageUrls: post.imageUrls),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(post.title, style: AppTextStyles.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(post.description,
                style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.adaptiveTextSecondary(
                        Theme.of(context).brightness))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined,
                    size: 16, color: colorScheme.primary),
                const SizedBox(width: 4),
                Expanded(
                    child: Text(post.location,
                        style: Theme.of(context).textTheme.bodySmall)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Divider(height: 1),
          SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => ref
                        .read(feedProvider.notifier)
                        .toggleLike(post.id, currentUserId),
                    icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked ? const Color(0xFFE05C5C) : null),
                    label: Text('${post.likeCount}'),
                  ),
                  TextButton.icon(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) => CommentSheet(
                        post: post,
                        userId: currentUserId,
                        userName: currentUserName,
                      ),
                    ),
                    icon: const Icon(Icons.mode_comment_outlined),
                    label: Text('${post.commentCount}'),
                  ),
                  if (post.contactDetail?.isNotEmpty ?? false)
                    TextButton.icon(
                      onPressed: () => _contactPoster(context),
                      icon: Icon(post.contactDetail!.contains('@')
                          ? Icons.mail_outline
                          : Icons.call_outlined),
                      label: Text(
                          post.contactDetail!.contains('@') ? 'Email' : 'Call'),
                    ),
                ],
              )),
        ],
      ),
    );
  }

  Future<void> _contactPoster(BuildContext context) async {
    final contact = post.contactDetail?.trim();
    if (contact == null || contact.isEmpty) return;
    final uri = contact.contains('@')
        ? Uri(scheme: 'mailto', path: contact)
        : Uri(scheme: 'tel', path: contact.replaceAll(RegExp(r'[\s()-]'), ''));
    try {
      await launchUrl(uri);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppErrorHandler.message(
                error, 'We couldn’t open the contact app on this device.'))),
      );
    }
  }
}
