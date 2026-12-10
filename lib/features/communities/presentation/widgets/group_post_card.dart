import 'package:flutter/material.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';

class GroupPostCard extends StatelessWidget {
  const GroupPostCard({
    super.key,
    required this.post,
    this.showAuthor = true,
  });

  final GroupPostModel post;
  final bool showAuthor;

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Color _typeColor(GroupType t) {
    switch (t) {
      case GroupType.club: return const Color(0xFF6C5CE7);
      case GroupType.classGroup: return const Color(0xFF0984E3);
      case GroupType.department: return const Color(0xFF00B894);
      case GroupType.tnp: return const Color(0xFFE17055);
      case GroupType.sports: return const Color(0xFFF39C12);
      case GroupType.intramural: return const Color(0xFFE84393);
    }
  }

  String _typeLabel(GroupType t) {
    switch (t) {
      case GroupType.club: return 'CLUB';
      case GroupType.classGroup: return 'CLASS';
      case GroupType.department: return 'DEPT';
      case GroupType.tnp: return 'TNP';
      case GroupType.sports: return 'SPORTS';
      case GroupType.intramural: return 'INTRAMURAL';
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _typeColor(post.groupType);
    final brightness = Theme.of(context).brightness;
    final cardColor = AppColors.adaptiveCard(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final parsed = PostScheduleFormatter.parseBody(post.body);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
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
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _typeLabel(post.groupType),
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
              _ScheduleMetadataCard(parsed: parsed),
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
          ],
        ),
      ),
    );
  }
}

class _ScheduleMetadataCard extends StatelessWidget {
  const _ScheduleMetadataCard({required this.parsed});

  final ParsedPostBody parsed;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      width: double.infinity,
      padding: AppSpacing.paddingSm,
      decoration: BoxDecoration(
        color: infoColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: infoColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (parsed.dateLabel != null)
            _metaRow(
              Icons.calendar_today_rounded,
              parsed.dateLabel!,
              infoColor,
              textPrimary,
            ),
          if (parsed.timeLabel != null) ...[
            if (parsed.dateLabel != null) AppSpacing.gapH4,
            _metaRow(
              Icons.access_time_rounded,
              parsed.timeLabel!,
              infoColor,
              textPrimary,
            ),
          ],
          if (parsed.venueLabel != null) ...[
            if (parsed.dateLabel != null || parsed.timeLabel != null)
              AppSpacing.gapH4,
            _metaRow(
              Icons.location_on_outlined,
              parsed.venueLabel!,
              infoColor,
              textPrimary,
            ),
          ],
          if (parsed.slots.isNotEmpty) ...[
            if (parsed.dateLabel != null ||
                parsed.timeLabel != null ||
                parsed.venueLabel != null) ...[
              AppSpacing.gapH8,
              const Divider(height: 1),
              AppSpacing.gapH8,
            ],
            Text(
              'Schedule',
              style: AppTextStyles.labelSmall.copyWith(
                color: infoColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            AppSpacing.gapH4,
            ...parsed.slots.map(
              (slot) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (slot.time.isNotEmpty) ...[
                      Text(
                        slot.time,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppSpacing.gapW8,
                    ],
                    Expanded(
                      child: Text(
                        slot.activity,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaRow(
    IconData icon,
    String text,
    Color iconColor,
    Color textColor,
  ) {
    return Row(
      children: [
        Icon(icon, size: 15, color: iconColor),
        AppSpacing.gapW8,
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
