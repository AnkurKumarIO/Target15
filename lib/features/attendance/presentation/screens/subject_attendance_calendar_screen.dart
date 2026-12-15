import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/attendance_controller.dart';
import '../../domain/attendance_models.dart';
import '../widgets/attendance_month_calendar.dart';

/// Read-only subject calendar opened when a student taps a subject card from
/// the Attendance Tracker Home tab. Shows green for attended, red for absent,
/// and leaves unmarked dates uncolored. Users cannot modify attendance here.
class SubjectAttendanceCalendarScreen extends ConsumerStatefulWidget {
  const SubjectAttendanceCalendarScreen({super.key, required this.subjectId});

  final String subjectId;

  @override
  ConsumerState<SubjectAttendanceCalendarScreen> createState() =>
      _SubjectAttendanceCalendarScreenState();
}

class _SubjectAttendanceCalendarScreenState
    extends ConsumerState<SubjectAttendanceCalendarScreen> {
  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  String _formatPercent(AttendanceSubject subject) {
    if (subject.totalMarked == 0) return '0%';
    final pct = subject.percentage;
    return pct % 1 == 0
        ? '${pct.toStringAsFixed(0)}%'
        : '${pct.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(attendanceProvider);
    final subject = subjects
        .where((s) => s.id == widget.subjectId)
        .firstOrNull;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);
    final dangerColor = AppColors.adaptiveDanger(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          subject?.name ?? 'Subject Attendance',
          style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
        ),
      ),
      body: subject == null
          ? const EmptyView(
              icon: Icons.event_busy_outlined,
              title: 'Subject Not Found',
              subtitle: 'This subject may have been removed.',
            )
          : ListView(
              padding: AppSpacing.screenPadding,
              children: [
                // Summary card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: subject.isLowAttendance
                        ? warningColor.withValues(alpha: 0.14)
                        : AppColors.adaptiveCard(brightness),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: Border.all(
                      color: subject.isLowAttendance
                          ? warningColor.withValues(alpha: 0.65)
                          : borderColor,
                      width: subject.isLowAttendance ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subject.name,
                              style: AppTextStyles.titleMedium.copyWith(
                                color: textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subject.totalMarked == 0
                                  ? 'No lectures marked yet'
                                  : '${subject.presentCount} / ${subject.totalMarked} lectures attended',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: textSecondary,
                              ),
                            ),
                            if (subject.isLowAttendance) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: warningColor.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Attendance is low',
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: warningColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _formatPercent(subject),
                        style: AppTextStyles.titleLarge.copyWith(
                          fontSize: 26,
                          color: subject.isLowAttendance
                              ? warningColor
                              : textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.gapH16,

                // Read-only monthly calendar (no onDateSelected callback)
                AttendanceMonthCalendar(
                  focusedMonth: _focusedMonth,
                  onMonthChanged: (nextMonth) {
                    setState(() => _focusedMonth = nextMonth);
                  },
                  dayStatusResolver: subject.markForDate,
                ),
                AppSpacing.gapH12,

                // Legend & read-only note
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.adaptiveCard(brightness),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: borderColor),
                  ),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _LegendItem(color: successColor, label: 'Present'),
                      _LegendItem(color: dangerColor, label: 'Absent'),
                      _LegendItem(
                        color: borderColor,
                        label: 'No class',
                        outlinedOnly: true,
                      ),
                      Text(
                        'View only — edit in Mark Attendance tab',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.outlinedOnly = false,
  });

  final Color color;
  final String label;
  final bool outlinedOnly;

  @override
  Widget build(BuildContext context) {
    final textSecondary =
        AppColors.adaptiveTextSecondary(Theme.of(context).brightness);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: outlinedOnly ? null : color.withValues(alpha: 0.25),
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.4),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(color: textSecondary),
        ),
      ],
    );
  }
}
