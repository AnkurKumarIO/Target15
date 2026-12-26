import 'package:college_buddy/core/constants/campus_accent.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';

Color groupTypeColor(GroupType type, Brightness brightness) => switch (type) {
      GroupType.classGroup ||
      GroupType.mentor ||
      GroupType.mentorYear =>
        CampusAccent.academic,
      GroupType.department => CampusAccent.announcement,
      GroupType.club || GroupType.tnp => CampusAccent.placement,
      GroupType.sports || GroupType.intramural => CampusAccent.gold,
    }
        .ink(brightness);

String groupTypeLabel(GroupType t) {
  switch (t) {
    case GroupType.club:
      return 'CLUB';
    case GroupType.classGroup:
      return 'CLASS';
    case GroupType.department:
      return 'DEPT';
    case GroupType.tnp:
      return 'TNP';
    case GroupType.sports:
      return 'SPORTS';
    case GroupType.intramural:
      return 'INTRAMURAL';
    case GroupType.mentor:
      return 'MENTOR';
    case GroupType.mentorYear:
      return 'COMMON FEED';
  }
}

String groupTypeFullTitle(GroupType t) {
  switch (t) {
    case GroupType.club:
      return 'Club Announcement';
    case GroupType.classGroup:
      return 'Class Announcement';
    case GroupType.department:
      return 'Department Notice';
    case GroupType.tnp:
      return 'TNP Notice';
    case GroupType.sports:
      return 'Sports Notice';
    case GroupType.intramural:
      return 'Intramural Notice';
    case GroupType.mentor:
      return 'Mentor Update';
    case GroupType.mentorYear:
      return 'Common Mentor Update';
  }
}

/// Shared card rendering structured date, time, venue, and schedule slots.
class ScheduleMetadataCard extends StatelessWidget {
  const ScheduleMetadataCard({
    super.key,
    required this.parsed,
  });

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
        color: AppColors.adaptiveSurfaceVariant(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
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
                      Flexible(
                          child: Text(
                        slot.time,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      )),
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
