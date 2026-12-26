import 'package:college_buddy/features/posts/post_layout.dart';
import 'package:college_buddy/features/saved/saved_items.dart';
import 'package:college_buddy/features/saved/save_button.dart';
import 'package:college_buddy/features/posts/post_author.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';
import '../screens/group_post_detail_screen.dart';
import 'schedule_metadata_card.dart';

class GroupPostCard extends ConsumerWidget {
  const GroupPostCard({
    super.key,
    required this.post,
    this.showAuthor = true,
    this.canDeleteAny = false,
    this.allowDelete = true,
    this.showMarkAsRead = true,
    this.showReadCount = false,
  });

  final GroupPostModel post;
  final bool showAuthor;
  final bool canDeleteAny;
  final bool allowDelete;
  final bool showMarkAsRead;
  final bool showReadCount;

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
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
          showMarkAsRead: showMarkAsRead,
          showReadCount: showReadCount,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final canDelete = allowDelete &&
        !isStudentView &&
        watchCanDelete(
          ref,
          PostSource.group,
          post.authorId,
          authorOnly: post.groupType == GroupType.mentorYear,
          classId: canDeleteAny && post.groupType == GroupType.classGroup
              ? post.classId
              : null,
        );
    final brightness = Theme.of(context).brightness;
    final color = groupTypeColor(post.groupType, brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final parsed = PostScheduleFormatter.parseBody(post.body);

    return PostSurface(
      onTap: () => _openFullScreen(context, canDelete),
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showAuthor) ...[
              PostAuthor(
                  showAvatar: true,
                  name: post.authorName,
                  role: post.authorRole,
                  scope: post.authorContext),
              const SizedBox(height: 10),
            ],
            PostMetadata(labels: [
              PostBadge(groupTypeLabel(post.groupType), color),
              if (parsed.category != null)
                PostBadge(parsed.category!.toUpperCase(), infoColor),
              Text(_relativeTime(post.createdAt),
                  style: AppTextStyles.bodySmall.copyWith(color: textMuted)),
            ], actions: [
              if (post.isApproved) SaveButton(post),
              if (canDelete)
                IconButton(
                    tooltip: 'Delete announcement',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.more_vert, size: 20, color: textMuted),
                    onPressed: () => confirmPostDeletion(context,
                        PostSource.group, post.id, post.title ?? post.body)),
            ]),
            if (post.title != null) ...[
              const SizedBox(height: 10),
              Text(
                post.title!,
                style: AppTextStyles.titleMedium.copyWith(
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
              PostAttachmentsList(
                  attachments: post.attachments,
                  trailing: post.isApproved
                      ? (item) => SaveButton(post,
                          kind: SavedKind.document, url: item.url)
                      : null),
            ],
            if (post.links.isNotEmpty) ...[
              const SizedBox(height: 10),
              PostLinksList(
                  links: post.links,
                  trailing: post.isApproved
                      ? (item) =>
                          SaveButton(post, kind: SavedKind.link, url: item.url)
                      : null),
            ],
            AppSpacing.gapH8,
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: (showMarkAsRead || showReadCount)
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (showMarkAsRead || showReadCount)
                    PostReadReceiptControl(
                      target: ReadReceiptTarget.groupPost,
                      postId: post.id,
                      showMarkAsRead: showMarkAsRead,
                      showReadCount: showReadCount,
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                          child: Text(
                        'View full announcement',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: infoColor,
                          fontWeight: FontWeight.w600,
                        ),
                      )),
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
          ],
        ),
      ),
    );
  }
}
