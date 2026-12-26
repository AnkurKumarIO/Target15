import 'package:college_buddy/features/saved/save_button.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/constants/campus_accent.dart';
import 'package:college_buddy/features/posts/post_author.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';

class CampusPostCard extends ConsumerStatefulWidget {
  const CampusPostCard({
    super.key,
    required this.post,
    this.showStatusBadge = false,
    this.highlightLabel,
    this.allowDelete = false,
    this.showMarkAsRead = true,
    this.showReadCount = false,
  });

  final CampusPostModel post;
  final bool showStatusBadge;
  final String? highlightLabel;
  final bool allowDelete;
  final bool showMarkAsRead;
  final bool showReadCount;

  @override
  ConsumerState<CampusPostCard> createState() => _CampusPostCardState();
}

class _CampusPostCardState extends ConsumerState<CampusPostCard> {
  late bool _isRsvped;
  late int _rsvpCount;
  bool _rsvpLoading = false;

  @override
  void initState() {
    super.initState();
    _isRsvped = widget.post.isRsvped;
    _rsvpCount = widget.post.rsvpCount;
  }

  @override
  void didUpdateWidget(covariant CampusPostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.isRsvped != widget.post.isRsvped ||
        oldWidget.post.rsvpCount != widget.post.rsvpCount) {
      _isRsvped = widget.post.isRsvped;
      _rsvpCount = widget.post.rsvpCount;
    }
  }

  Future<void> _toggleRsvp() async {
    setState(() => _rsvpLoading = true);
    try {
      final repo = ref.read(campusFeedRepositoryProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'dev-user-001';

      final newRsvp = await repo.toggleRsvp(widget.post.id, userId, _isRsvped);
      setState(() {
        _isRsvped = newRsvp;
        _rsvpCount =
            newRsvp ? _rsvpCount + 1 : (_rsvpCount > 0 ? _rsvpCount - 1 : 0);
      });
      // Invalidate to refresh details if open
      ref.invalidate(postDetailProvider(widget.post.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(e,
                  'We couldn’t update your RSVP. Refresh the event to check its status.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _rsvpLoading = false);
    }
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final period = local.hour >= 12 ? 'PM' : 'AM';
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]}, $hour:$minute $period';
  }

  Color _statusColor(PostStatus status, Brightness brightness) {
    switch (status) {
      case PostStatus.approved:
        return AppColors.adaptiveSuccess(brightness);
      case PostStatus.pending:
        return AppColors.adaptiveWarning(brightness);
      case PostStatus.rejected:
        return AppColors.adaptiveDanger(brightness);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final kindColor = switch (post.kind) {
      PostKind.event => CampusAccent.announcement,
      PostKind.recruitment => CampusAccent.placement,
      PostKind.notice => CampusAccent.gold,
    }
        .ink(brightness);
    final cardColor = AppColors.adaptiveCard(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final dangerColor = AppColors.adaptiveDanger(brightness);
    final statusColor = _statusColor(post.status, brightness);

    return GestureDetector(
      onTap: () => context.push('/post/${post.id}', extra: widget.allowDelete),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top banner/poster if present
            if (post.posterUrl != null)
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(15)),
                child: Stack(
                  children: [
                    SmartPostImage(
                      url: post.posterUrl!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorWidget: const SizedBox.shrink(),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: MediaDownloadButton.overlay(url: post.posterUrl!),
                    ),
                  ],
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.highlightLabel != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: CampusAccent.council
                            .ink(brightness)
                            .withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: CampusAccent.council
                              .ink(brightness)
                              .withValues(alpha: .3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.campaign_outlined,
                            size: 14,
                            color: CampusAccent.council.ink(brightness),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            widget.highlightLabel!,
                            style: TextStyle(
                              color: CampusAccent.council.ink(brightness),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  PostAuthor(
                      showAvatar: true,
                      name: post.authorName,
                      role: post.authorRole,
                      scope: post.authorContext ?? post.clubName,
                      createdAt: post.createdAt),
                  const SizedBox(height: 10),
                  // Tags row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: kindColor.withValues(
                              alpha: brightness == Brightness.dark ? .16 : .09),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          post.kind.displayName.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: kindColor,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (widget.showStatusBadge) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: statusColor.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            post.status.displayName,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ] else if (post.version > 1) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: infoColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit_outlined,
                                  size: 11, color: infoColor),
                              const SizedBox(width: 3),
                              Text(
                                'v${post.version}',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: infoColor,
                                    fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (post.status == PostStatus.approved) SaveButton(post),
                      if (widget.allowDelete &&
                          watchCanDelete(ref, PostSource.campus, post.authorId))
                        IconButton(
                          tooltip: 'Delete post',
                          icon: Icon(Icons.delete_outline, color: dangerColor),
                          onPressed: () => confirmPostDeletion(
                            context,
                            PostSource.campus,
                            post.id,
                            post.title,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Title
                  Text(
                    post.title,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Body snippet
                  Text(
                    post.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: textSecondary,
                      height: 1.45,
                    ),
                  ),

                  // Event Metadata (Time & Venue)
                  if (post.startsAt != null || post.venue != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: surfaceVariant,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          if (post.startsAt != null)
                            Row(
                              children: [
                                Icon(Icons.calendar_today_outlined,
                                    size: 14, color: textSecondary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _formatDate(post.startsAt!),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (post.startsAt != null && post.venue != null)
                            const SizedBox(height: 6),
                          if (post.venue != null)
                            Row(
                              children: [
                                Icon(Icons.location_on_outlined,
                                    size: 14, color: textSecondary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    post.venue!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],

                  // Attachments & links summary
                  if (post.attachments.isNotEmpty || post.links.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (post.attachments.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: surfaceVariant,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.attach_file,
                                    size: 13, color: infoColor),
                                const SizedBox(width: 4),
                                Text(
                                  '${post.attachments.length} attachment${post.attachments.length == 1 ? '' : 's'}',
                                  style: TextStyle(
                                      fontSize: 11, color: textSecondary),
                                ),
                              ],
                            ),
                          ),
                        if (post.links.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: infoColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                  color: infoColor.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.link, size: 13, color: infoColor),
                                const SizedBox(width: 4),
                                Text(
                                  '${post.links.length} link${post.links.length == 1 ? '' : 's'}',
                                  style:
                                      TextStyle(fontSize: 11, color: infoColor),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],

                  // Rejection reason if rejected
                  if (post.status == PostStatus.rejected &&
                      post.rejectionReason != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: dangerColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: dangerColor.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline,
                              size: 16, color: dangerColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Reason: ${post.rejectionReason}',
                              style:
                                  TextStyle(fontSize: 12, color: dangerColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Footer actions
                  if (post.status == PostStatus.approved &&
                      (widget.showMarkAsRead ||
                          widget.showReadCount ||
                          post.kind == PostKind.event))
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment:
                            (widget.showMarkAsRead || widget.showReadCount)
                                ? WrapAlignment.spaceBetween
                                : WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (widget.showMarkAsRead || widget.showReadCount)
                            PostReadReceiptControl(
                              target: ReadReceiptTarget.campusPost,
                              postId: post.id,
                              showMarkAsRead: widget.showMarkAsRead,
                              showReadCount: widget.showReadCount,
                            ),

                          // RSVP button for events
                          if (post.kind == PostKind.event &&
                              post.status == PostStatus.approved)
                            GestureDetector(
                              onTap: _rsvpLoading ? null : _toggleRsvp,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _isRsvped
                                      ? colorScheme.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _isRsvped
                                        ? colorScheme.primary
                                        : borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _isRsvped
                                          ? Icons.event_available
                                          : Icons.event_outlined,
                                      size: 14,
                                      color: _isRsvped
                                          ? colorScheme.onPrimary
                                          : textPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _isRsvped
                                          ? 'Going ($_rsvpCount)'
                                          : 'RSVP ($_rsvpCount)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _isRsvped
                                            ? colorScheme.onPrimary
                                            : textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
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
