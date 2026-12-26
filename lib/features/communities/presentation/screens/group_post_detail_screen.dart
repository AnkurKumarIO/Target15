import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/features/saved/saved_items.dart';
import 'package:college_buddy/features/saved/save_button.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/post_author.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';
import '../widgets/schedule_metadata_card.dart';

/// Full-screen Google Classroom-style detail view for class, department, TNP,
/// sports, intramural, and club announcements.
class GroupPostDetailScreen extends ConsumerWidget {
  const GroupPostDetailScreen({
    super.key,
    required this.post,
    this.canDelete = false,
    this.showMarkAsRead = true,
    this.showReadCount = false,
  });

  final GroupPostModel post;
  final bool canDelete;
  final bool showMarkAsRead;
  final bool showReadCount;

  String _formatPostedTimestamp(BuildContext context, DateTime dt) {
    final local = dt.toLocal();
    final datePart = PostScheduleFormatter.formatDate(local);
    final timePart = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
    );
    return '$datePart • $timePart';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final accentColor = groupTypeColor(post.groupType, brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final parsed = PostScheduleFormatter.parseBody(post.body);

    final hasMedia = post.imageUrls.isNotEmpty ||
        post.attachments.isNotEmpty ||
        post.links.isNotEmpty;
    final displayTitle = (post.title != null && post.title!.trim().isNotEmpty)
        ? post.title!.trim()
        : groupTypeFullTitle(post.groupType);
    final author =
        (post.authorName != null && post.authorName!.trim().isNotEmpty)
            ? post.authorName!.trim()
            : 'Name unavailable';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          groupTypeFullTitle(post.groupType),
          style: AppTextStyles.titleMedium,
        ),
        actions: [
          if (post.isApproved) SaveButton(post),
          if (parsed.category != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: infoColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                  ),
                  child: Text(
                    parsed.category!.toUpperCase(),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: infoColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          if (canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              tooltip: 'Delete announcement',
              onPressed: () async {
                final deleted = await confirmPostDeletion(
                  context,
                  PostSource.group,
                  post.id,
                  post.title ?? post.body,
                );
                if (deleted && context.mounted) {
                  Navigator.of(context).pop();
                }
              },
            ),
        ],
      ),
      body: ContentWidth(
          child: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CampusBanner(
                    child: SizedBox(
                        width: double.infinity,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(groupTypeLabel(post.groupType),
                                  style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.bannerGold(
                                          Theme.of(context).brightness),
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1)),
                              AppSpacing.gapH8,
                              Text(displayTitle,
                                  style: AppTextStyles.titleLarge)
                            ]))),
                AppSpacing.gapH16,
                // Author + Posted Date/Time
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: accentColor.withValues(alpha: 0.15),
                      child: Text(
                        author[0].toUpperCase(),
                        style: AppTextStyles.titleSmall.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    AppSpacing.gapW12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PostAuthor(
                              name: author,
                              role: post.authorRole,
                              scope: post.authorContext),
                          Text(
                            'Posted ${_formatPostedTimestamp(context, post.createdAt)}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                AppSpacing.gapH16,
                Divider(color: borderColor, height: 1),
                AppSpacing.gapH16,

                // Schedule / Date / Time / Venue Card
                if (parsed.hasScheduleMetadata) ...[
                  ScheduleMetadataCard(parsed: parsed),
                  AppSpacing.gapH16,
                ],

                // Full Announcement Body
                if (parsed.bodyText.isNotEmpty) ...[
                  LinkifiedText(
                    parsed.bodyText,
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: textSecondary,
                      height: 1.6,
                    ),
                  ),
                  AppSpacing.gapH16,
                ],

                if (showMarkAsRead || showReadCount) ...[
                  PostReadReceiptControl(
                    target: ReadReceiptTarget.groupPost,
                    postId: post.id,
                    showMarkAsRead: showMarkAsRead,
                    showReadCount: showReadCount,
                  ),
                  AppSpacing.gapH24,
                ],

                // Attachments, Images & Links Section
                if (hasMedia) ...[
                  Divider(color: borderColor, height: 1),
                  AppSpacing.gapH16,
                  Row(
                    children: [
                      Icon(
                        Icons.attach_file_rounded,
                        size: 18,
                        color: textPrimary,
                      ),
                      AppSpacing.gapW8,
                      Text(
                        'Attachments & Links',
                        style: AppTextStyles.titleSmall.copyWith(
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.gapH12,
                  if (post.imageUrls.isNotEmpty) ...[
                    PostMediaGallery(imageUrls: post.imageUrls),
                    AppSpacing.gapH12,
                  ],
                  if (post.attachments.isNotEmpty) ...[
                    PostAttachmentsList(
                        attachments: post.attachments,
                        trailing: post.isApproved
                            ? (item) => SaveButton(post,
                                kind: SavedKind.document, url: item.url)
                            : null),
                    AppSpacing.gapH12,
                  ],
                  if (post.links.isNotEmpty)
                    PostLinksList(
                        links: post.links,
                        trailing: post.isApproved
                            ? (item) => SaveButton(post,
                                kind: SavedKind.link, url: item.url)
                            : null),
                ],
              ],
            ),
          ),
        ),
      )),
    );
  }
}
