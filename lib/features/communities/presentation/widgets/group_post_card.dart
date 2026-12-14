import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';
import '../screens/group_post_detail_screen.dart';
import 'schedule_metadata_card.dart';

/// Confirms deletion with the user and deletes [post] in Supabase or dev mode.
/// Returns `true` if the post was deleted.
Future<bool> confirmAndDeleteGroupPost({
  required BuildContext context,
  required WidgetRef ref,
  required GroupPostModel post,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final brightness = Theme.of(ctx).brightness;
      return AlertDialog(
        title: Text(
          'Delete Announcement?',
          style: TextStyle(
            color: AppColors.adaptiveTextPrimary(brightness),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'This post will be permanently removed for everyone in the class.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.adaptiveTextSecondary(brightness),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !context.mounted) return false;

  try {
    final isDev = ref.read(devModeProvider);
    if (isDev) {
      final current = ref.read(devGroupPostsProvider);
      ref.read(devGroupPostsProvider.notifier).state =
          current.where((p) => p.id != post.id).toList();
    } else {
      await ref.read(communitiesRepositoryProvider).deletePost(post.id);
    }
    ref.invalidate(classPostsProvider(post.classId));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Announcement deleted.'),
          backgroundColor: AppColors.warning,
        ),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
    return false;
  }
}

class GroupPostCard extends ConsumerWidget {
  const GroupPostCard({
    super.key,
    required this.post,
    this.showAuthor = true,
    this.canDeleteAny = false,
  });

  final GroupPostModel post;
  final bool showAuthor;
  final bool canDeleteAny;

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  void _openFullScreen(BuildContext context, bool canDelete) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupPostDetailScreen(
          post: post,
          canDelete: canDelete,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDev = ref.read(devModeProvider);
    final currentUserId = isDev
        ? devUser.id // 'dev-user-001' — matches authorId on all dev posts
        : ref.read(supabaseClientProvider).auth.currentUser?.id;
    final isOwn = currentUserId != null && post.authorId == currentUserId;
    final canDelete = isOwn || canDeleteAny;
    final color = groupTypeColor(post.groupType);
    final brightness = Theme.of(context).brightness;
    final cardColor = AppColors.adaptiveCard(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final parsed = PostScheduleFormatter.parseBody(post.body);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openFullScreen(context, canDelete),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: color, width: 3)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          groupTypeLabel(post.groupType),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: color,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      if (parsed.category != null) ...[
                        AppSpacing.gapW8,
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: infoColor.withValues(alpha: 0.12),
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusXs),
                          ),
                          child: Text(
                            parsed.category!.toUpperCase(),
                            style: AppTextStyles.labelSmall.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: infoColor,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      if (showAuthor && post.authorName != null) ...[
                        Expanded(
                          child: Text(
                            post.authorName!,
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ] else
                        const Spacer(),
                      Text(
                        _relativeTime(post.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: textMuted,
                        ),
                      ),
                      // Delete option for authors or CR moderation
                      if (canDelete) ...[
                        const SizedBox(width: 4),
                        Tooltip(
                          message: 'Delete announcement',
                          child: GestureDetector(
                            onTap: () => confirmAndDeleteGroupPost(
                              context: context,
                              ref: ref,
                              post: post,
                            ),
                            child: Icon(
                              Icons.more_vert,
                              size: 16,
                              color: textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (post.title != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      post.title!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ],
                  if (parsed.hasScheduleMetadata) ...[
                    AppSpacing.gapH8,
                    ScheduleMetadataCard(parsed: parsed),
                  ],
                  if (parsed.bodyText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    LinkifiedText(
                      parsed.bodyText,
                      style: TextStyle(
                        fontSize: 14,
                        color: textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (post.imageUrls.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    PostMediaGallery(imageUrls: post.imageUrls),
                  ],
                  if (post.attachments.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    PostAttachmentsList(attachments: post.attachments),
                  ],
                  if (post.links.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    PostLinksList(links: post.links),
                  ],
                  AppSpacing.gapH8,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'View full announcement',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: infoColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      AppSpacing.gapW4,
                      Icon(
                        Icons.open_in_full_rounded,
                        size: 13,
                        color: infoColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
