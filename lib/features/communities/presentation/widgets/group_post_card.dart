import 'package:flutter/material.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../../domain/group_post_model.dart';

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
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.card,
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
                const SizedBox(width: 8),
                if (showAuthor && post.authorName != null) ...[
                  Expanded(
                    child: Text(
                      post.authorName!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ] else
                  const Spacer(),
                Text(
                  _relativeTime(post.createdAt),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
            if (post.title != null) ...[
              const SizedBox(height: 10),
              Text(
                post.title!,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              post.body,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            if (post.imageUrls.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 160,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: post.imageUrls.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      post.imageUrls[i],
                      width: 220,
                      height: 160,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 220,
                        color: AppColors.border,
                        child: const Icon(Icons.broken_image_outlined,
                            color: AppColors.textTertiary),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
