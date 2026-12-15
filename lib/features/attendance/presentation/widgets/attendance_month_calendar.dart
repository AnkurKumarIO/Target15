import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';
import '../../domain/attendance_models.dart';

/// Shared monthly calendar grid used in both the read-only Subject Detail view
/// (where [onDateSelected] is null and days show green/red [dayStatusResolver]
/// colors) and the interactive Mark Attendance tab (where tapping a date selects
/// it via [onDateSelected]).
class AttendanceMonthCalendar extends StatelessWidget {
  const AttendanceMonthCalendar({
    super.key,
    required this.focusedMonth,
    required this.onMonthChanged,
    this.selectedDate,
    this.onDateSelected,
    this.dayStatusResolver,
    this.maxSelectableDate,
  });

  final DateTime focusedMonth;
  final ValueChanged<DateTime> onMonthChanged;
  final DateTime? selectedDate;
  final ValueChanged<DateTime>? onDateSelected;
  final AttendanceMark? Function(DateTime day)? dayStatusResolver;
  final DateTime? maxSelectableDate;

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);
    final dangerColor = AppColors.adaptiveDanger(brightness);

    final firstOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth =
        DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - 1; // Mon = 0 .. Sun = 6
    final totalCells = leadingEmpty + daysInMonth;
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final normalizedMax = maxSelectableDate == null
        ? null
        : DateTime(
            maxSelectableDate!.year,
            maxSelectableDate!.month,
            maxSelectableDate!.day,
          );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.adaptiveCard(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          // Month navigation header
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonthChanged(
                  DateTime(focusedMonth.year, focusedMonth.month - 1, 1),
                ),
                icon: Icon(Icons.chevron_left, color: textPrimary),
              ),
              Expanded(
                child: Text(
                  '${_monthNames[focusedMonth.month - 1]} ${focusedMonth.year}',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonthChanged(
                  DateTime(focusedMonth.year, focusedMonth.month + 1, 1),
                ),
                icon: Icon(Icons.chevron_right, color: textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Weekday row
          Row(
            children: [
              for (final wd in _weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      wd,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),

          // Day grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              mainAxisExtent: 40,
            ),
            itemCount: totalCells,
            itemBuilder: (context, index) {
              if (index < leadingEmpty) {
                return const SizedBox.shrink();
              }
              final dayNum = index - leadingEmpty + 1;
              final day =
                  DateTime(focusedMonth.year, focusedMonth.month, dayNum);
              final mark = dayStatusResolver?.call(day);
              final isSelected =
                  selectedDate != null && _isSameDay(day, selectedDate!);
              final isToday = _isSameDay(day, normalizedToday);
              final isDisabled =
                  normalizedMax != null && day.isAfter(normalizedMax);

              Color? fillColor;
              Color fgColor =
                  isDisabled ? textMuted.withValues(alpha: 0.45) : textPrimary;
              Border? cellBorder;

              if (mark == AttendanceMark.present) {
                fillColor = successColor.withValues(alpha: 0.2);
                fgColor = successColor;
                cellBorder = Border.all(
                  color: successColor.withValues(alpha: 0.75),
                  width: 1.3,
                );
              } else if (mark == AttendanceMark.absent) {
                fillColor = dangerColor.withValues(alpha: 0.2);
                fgColor = dangerColor;
                cellBorder = Border.all(
                  color: dangerColor.withValues(alpha: 0.75),
                  width: 1.3,
                );
              } else if (isSelected) {
                fillColor = colorScheme.primary;
                fgColor = colorScheme.onPrimary;
              } else if (isToday) {
                cellBorder = Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.65),
                  width: 1.2,
                );
              }

              final child = Container(
                decoration: BoxDecoration(
                  color: fillColor,
                  shape: BoxShape.circle,
                  border: cellBorder,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$dayNum',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: (isSelected || isToday || mark != null)
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: fgColor,
                  ),
                ),
              );

              if (onDateSelected == null || isDisabled) {
                return Semantics(
                  label:
                      '${formatAttendanceDateKey(day)} ${mark?.name ?? 'unmarked'}',
                  child: child,
                );
              }

              return InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                onTap: () => onDateSelected!(day),
                child: child,
              );
            },
          ),
        ],
      ),
    );
  }
}
