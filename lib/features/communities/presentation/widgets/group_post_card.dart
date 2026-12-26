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
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: AppColors.adaptiveBorder(brightness))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openFullScreen(context, canDelete),
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                // Header row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(
                            alpha: brightness == Brightness.dark ? .16 : .09),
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
                      Flexible(
                          child: Container(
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
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSmall.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: infoColor,
                          ),
                        ),
                      )),
                    ],
                    const SizedBox(width: 8),
                    const Spacer(),
                    Text(
                      _relativeTime(post.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        color: textMuted,
                      ),
                    ),
                    if (post.isApproved) SaveButton(post),
                    // Delete option for authors or CR moderation
                    if (canDelete) ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: 'Delete announcement',
                        child: GestureDetector(
                          onTap: () => confirmPostDeletion(
                            context,
                            PostSource.group,
                            post.id,
                            post.title ?? post.body,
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
                    style: AppTextStyles.titleMedium.copyWith(
                      fontSize: 17,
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
                          ? (item) => SaveButton(post,
                              kind: SavedKind.link, url: item.url)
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
