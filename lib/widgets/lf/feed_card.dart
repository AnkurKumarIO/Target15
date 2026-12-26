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

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.16),
                  child: Text(post.userName.isEmpty
                      ? '?'
                      : post.userName.characters.first.toUpperCase()),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PostAuthor(name: post.userName, role: 'Student'),
                      const SizedBox(height: 2),
                      Text(_relativeTime(post.createdAt),
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: typeColor.withValues(alpha: 0.14),
                  ),
                  child: Text(
                    post.type.name.toUpperCase(),
                    style: TextStyle(
                        color: typeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ),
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
              ],
            ),
          ),
          PostImageCarousel(imageUrls: post.imageUrls),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                _Tag(text: post.category),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(post.title, style: AppTextStyles.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(post.description,
                style: Theme.of(context).textTheme.bodyMedium),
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
          Row(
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
              const Spacer(),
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
          ),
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

  static String _relativeTime(DateTime date) {
    final elapsed = DateTime.now().difference(date);
    if (elapsed.inMinutes < 1) return 'just now';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}m ago';
    if (elapsed.inDays < 1) return '${elapsed.inHours}h ago';
    if (elapsed.inDays == 1) return 'yesterday';
    return '${elapsed.inDays}d ago';
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
