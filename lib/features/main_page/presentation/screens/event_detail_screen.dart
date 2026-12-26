import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/features/saved/saved_items.dart';
import 'package:college_buddy/features/saved/save_button.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/post_author.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/domain/post_change_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.postId,
    this.allowModeration = false,
  });
  final String postId;
  final bool allowModeration;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  bool _rsvpLoading = false;

  Future<void> _toggleRsvp(CampusPostModel post) async {
    setState(() => _rsvpLoading = true);
    try {
      final repo = ref.read(campusFeedRepositoryProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'dev-user-001';

      await repo.toggleRsvp(post.id, userId, post.isRsvped);
      ref.invalidate(postDetailProvider(post.id));
      ref.invalidate(campusFeedProvider);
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

  String _formatDateTime(DateTime dt) {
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
    return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final postAsync = ref.watch(postDetailProvider(widget.postId));
    ref.watch(unreadNotificationsProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postAsync.hasValue,
      routes: ['/post/${widget.postId}'],
    );
    final changesAsync = ref.watch(postChangesProvider(widget.postId));
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final isCouncil = ref.watch(isCouncilMemberProvider);
    final supabase = ref.watch(supabaseClientProvider);
    final currentUserId = supabase.auth.currentUser?.id ?? 'dev-user-001';
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final surfaceColor = AppColors.adaptiveSurface(brightness);
    final cardColor = AppColors.adaptiveCard(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: const Text('Post Details'),
        actions: [
          if (postAsync.valueOrNull case final p?)
            if (p.status == PostStatus.approved) SaveButton(p),
          if (postAsync.valueOrNull case final post?)
            if (widget.allowModeration &&
                !isStudentView &&
                watchCanDelete(ref, PostSource.campus, post.authorId))
              IconButton(
                tooltip: 'Delete post',
                icon: Icon(Icons.delete_outline, color: colorScheme.error),
                onPressed: () async {
                  final deleted = await confirmPostDeletion(
                    context,
                    PostSource.campus,
                    post.id,
                    post.title,
                  );
                  if (!deleted || !context.mounted) return;
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.mainPage);
                  }
                },
              ),
          postAsync.maybeWhen(
            data: (post) {
              final isAuthor = post.authorId == currentUserId;
              final canEdit = widget.allowModeration &&
                  !isStudentView &&
                  (isCouncil ||
                      (rolesState?.isAdmin ?? false) ||
                      (isAuthor && (rolesState?.hasAnyElevatedRole ?? false)));
              if (canEdit) {
                return IconButton(
                  icon: Icon(Icons.edit_outlined, color: textPrimary),
                  tooltip: 'Edit Post Details',
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => CreatePostSheet(existingPost: post),
                    );
                  },
                );
              }
              return const SizedBox.shrink();
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: ContentWidth(
          child: postAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            message: AppErrorHandler.message(
                e, 'This event is unavailable. Refresh the feed or try again.'),
            onRetry: () => ref.invalidate(postDetailProvider(widget.postId))),
        data: (post) {
          final isEvent = post.kind == PostKind.event;

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Poster image banner (tap to zoom)
                if (post.posterUrl != null)
                  GestureDetector(
                    onTap: () => showImageLightbox(context, [post.posterUrl!]),
                    child: Stack(
                      children: [
                        SmartPostImage(
                          url: post.posterUrl!,
                          width: double.infinity,
                          height: 240,
                          fit: BoxFit.cover,
                          errorWidget: const SizedBox.shrink(),
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              MediaDownloadButton.overlay(
                                url: post.posterUrl!,
                                iconSize: 16,
                                overlayPadding: 6,
                                borderRadius: 8,
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.zoom_out_map,
                                  size: 16,
                                  color: AppColors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Kind badge & Club
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color:
                                  colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              post.kind.displayName.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.primary,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (post.version > 1)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: infoColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Version ${post.version}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: infoColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      PostAuthor(
                          showAvatar: true,
                          name: post.authorName,
                          role: post.authorRole,
                          scope: post.authorContext ?? post.clubName,
                          createdAt: post.createdAt),
                      const SizedBox(height: 10),
                      SectionTitle(post.title),
                      const SizedBox(height: 12),
                      // Venue & Time box
                      if (post.startsAt != null || post.venue != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusLg),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (post.startsAt != null) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.event,
                                        size: 18, color: textSecondary),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Date & Time',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: textSecondary),
                                          ),
                                          Text(
                                            _formatDateTime(post.startsAt!),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: textPrimary,
                                            ),
                                          ),
                                          if (post.endsAt != null)
                                            Text(
                                              'Until: ${_formatDateTime(post.endsAt!)}',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: textSecondary),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (post.startsAt != null && post.venue != null)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Divider(color: borderColor, height: 1),
                                ),
                              if (post.venue != null) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.location_on,
                                        size: 18, color: textSecondary),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Venue',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: textSecondary),
                                          ),
                                          Text(
                                            post.venue!,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),

                      const SizedBox(height: 20),

                      // Description / Body
                      Text(
                        'About this announcement',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LinkifiedText(
                        post.body,
                        style: TextStyle(
                          fontSize: 14,
                          color: textSecondary,
                          height: 1.6,
                        ),
                      ),

                      if (post.attachments.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(
                          'Attachments',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        PostAttachmentsList(
                            attachments: post.attachments,
                            trailing: post.status == PostStatus.approved
                                ? (item) => SaveButton(post,
                                    kind: SavedKind.document, url: item.url)
                                : null),
                      ],

                      if (post.links.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(
                          'Links',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        PostLinksList(
                            links: post.links,
                            trailing: post.status == PostStatus.approved
                                ? (item) => SaveButton(post,
                                    kind: SavedKind.link, url: item.url)
                                : null),
                      ],

                      // RSVP action for events
                      if (isEvent && post.status == PostStatus.approved) ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusLg),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${post.rsvpCount} Attending',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    post.isRsvped
                                        ? 'You are marked as going'
                                        : 'Reserve your spot',
                                    style: TextStyle(
                                        fontSize: 12, color: textSecondary),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: post.isRsvped
                                      ? colorScheme.primary
                                      : cardColor,
                                  foregroundColor: post.isRsvped
                                      ? colorScheme.onPrimary
                                      : textPrimary,
                                  side: BorderSide(
                                    color: post.isRsvped
                                        ? colorScheme.primary
                                        : borderColor,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 10),
                                ),
                                onPressed: _rsvpLoading
                                    ? null
                                    : () => _toggleRsvp(post),
                                icon: Icon(
                                  post.isRsvped
                                      ? Icons.check
                                      : Icons.event_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  post.isRsvped ? 'Going' : 'RSVP',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (post.status == PostStatus.approved) ...[
                        const SizedBox(height: 16),
                        PostReadReceiptControl(
                          target: ReadReceiptTarget.campusPost,
                          postId: post.id,
                          showMarkAsRead: !widget.allowModeration,
                          showReadCount: widget.allowModeration,
                        ),
                      ],

                      // ─── Change History Section ───
                      const SizedBox(height: 32),
                      Row(
                        children: [
                          Icon(Icons.history, size: 18, color: textPrimary),
                          const SizedBox(width: 8),
                          Text(
                            'Audit & Change History',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      changesAsync.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: LoadingView(),
                          ),
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (changes) {
                          if (changes.isEmpty) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius:
                                    BorderRadius.circular(AppSpacing.radiusLg),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                'No edits to venue or timings have been made since creation.',
                                style:
                                    TextStyle(fontSize: 12, color: textMuted),
                              ),
                            );
                          }

                          return Column(
                            children: changes
                                .map((c) => _ChangeHistoryTile(change: c))
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      )),
    );
  }
}

class _ChangeHistoryTile extends StatelessWidget {
  const _ChangeHistoryTile({required this.change});
  final PostChangeModel change;

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} at ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final cardColor = AppColors.adaptiveCard(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final dangerColor = AppColors.adaptiveDanger(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: warningColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${change.fieldDisplayName} Updated',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: warningColor,
                ),
              ),
              const Spacer(),
              Text(
                _formatDate(change.changedAt),
                style: TextStyle(fontSize: 10, color: textMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('From: ',
                  style: TextStyle(fontSize: 11, color: textSecondary)),
              Expanded(
                child: Text(
                  change.oldValue ?? '(not set)',
                  style: TextStyle(
                    fontSize: 11,
                    color: dangerColor,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('To: ',
                  style: TextStyle(fontSize: 11, color: textSecondary)),
              Expanded(
                child: Text(
                  change.newValue ?? '(cleared)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: successColor,
                  ),
                ),
              ),
            ],
          ),
          if (change.changedByName != null) ...[
            const SizedBox(height: 4),
            Text(
              'By: ${change.changedByName}',
              style: TextStyle(fontSize: 10, color: textMuted),
            ),
          ],
        ],
      ),
    );
  }
}
