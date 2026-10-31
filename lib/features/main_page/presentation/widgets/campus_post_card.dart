import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';

class CampusPostCard extends ConsumerStatefulWidget {
  const CampusPostCard({
    super.key,
    required this.post,
    this.showStatusBadge = false,
  });

  final CampusPostModel post;
  final bool showStatusBadge;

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
        _rsvpCount = newRsvp ? _rsvpCount + 1 : (_rsvpCount > 0 ? _rsvpCount - 1 : 0);
      });
      // Invalidate to refresh details if open
      ref.invalidate(postDetailProvider(widget.post.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update RSVP: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _rsvpLoading = false);
    }
  }

  String _formatDate(DateTime dt) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]}, $hour:$minute $period';
  }

  Color _kindColor(PostKind kind) {
    switch (kind) {
      case PostKind.event:
        return const Color(0xFF6C5CE7);
      case PostKind.recruitment:
        return const Color(0xFF00B894);
      case PostKind.notice:
        return const Color(0xFFF39C12);
    }
  }

  Color _statusColor(PostStatus status) {
    switch (status) {
      case PostStatus.approved:
        return AppColors.success;
      case PostStatus.pending:
        return AppColors.warning;
      case PostStatus.rejected:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final kindColor = _kindColor(post.kind);

    return GestureDetector(
      onTap: () => context.push('/post/${post.id}'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top banner/poster if present
            if (post.posterUrl != null)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusMd)),
                child: Image.network(
                  post.posterUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tags row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: kindColor.withValues(alpha: 0.16),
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
                      if (post.clubName != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            post.clubName!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      const Spacer(),
                      if (widget.showStatusBadge) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _statusColor(post.status).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _statusColor(post.status).withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            post.status.displayName,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _statusColor(post.status),
                            ),
                          ),
                        ),
                      ] else if (post.version > 1) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.info.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.edit_outlined, size: 11, color: AppColors.info),
                              const SizedBox(width: 3),
                              Text(
                                'v${post.version}',
                                style: const TextStyle(fontSize: 10, color: AppColors.info, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Title
                  Text(
                    post.title,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Body snippet
                  Text(
                    post.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),

                  // Event Metadata (Time & Venue)
                  if (post.startsAt != null || post.venue != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          if (post.startsAt != null)
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.textSecondary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _formatDate(post.startsAt!),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (post.startsAt != null && post.venue != null) const SizedBox(height: 6),
                          if (post.venue != null)
                            Row(
                              children: [
                                const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textSecondary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    post.venue!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textPrimary,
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

                  // Rejection reason if rejected
                  if (post.status == PostStatus.rejected && post.rejectionReason != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, size: 16, color: AppColors.danger),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Reason: ${post.rejectionReason}',
                              style: const TextStyle(fontSize: 12, color: AppColors.danger),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Footer: Author & RSVP button
                  Row(
                    children: [
                      if (post.authorName != null) ...[
                        const Icon(Icons.person_outline, size: 14, color: AppColors.textTertiary),
                        const SizedBox(width: 4),
                        Text(
                          post.authorName!,
                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                        ),
                      ],
                      const Spacer(),

                      // RSVP button for events
                      if (post.kind == PostKind.event && post.status == PostStatus.approved)
                        GestureDetector(
                          onTap: _rsvpLoading ? null : _toggleRsvp,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: _isRsvped ? AppColors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _isRsvped ? AppColors.white : AppColors.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isRsvped ? Icons.bookmark : Icons.bookmark_border,
                                  size: 14,
                                  color: _isRsvped ? AppColors.background : AppColors.textPrimary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isRsvped ? 'Going ($_rsvpCount)' : 'RSVP ($_rsvpCount)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _isRsvped ? AppColors.background : AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
