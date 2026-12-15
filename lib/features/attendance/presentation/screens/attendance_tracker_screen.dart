import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/attendance_controller.dart';
import '../../domain/attendance_models.dart';
import '../widgets/attendance_month_calendar.dart';

class AttendanceTrackerScreen extends ConsumerStatefulWidget {
  const AttendanceTrackerScreen({super.key});

  @override
  ConsumerState<AttendanceTrackerScreen> createState() =>
      _AttendanceTrackerScreenState();
}

class _AttendanceTrackerScreenState
    extends ConsumerState<AttendanceTrackerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() {
      if (mounted) setState(() {});
    });

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _showAddSubjectDialog(List<AttendanceSubject> current) async {
    if (current.length >= maxAttendanceSubjects) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You can add at most $maxAttendanceSubjects subjects.',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final name = await showDialog<String>(
      context: context,
      builder: (_) => _AddSubjectDialog(existingSubjects: current),
    );
    if (name == null || !mounted) return;

    try {
      await ref.read(attendanceProvider.notifier).addSubject(name);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Future<void> _confirmRemoveSubject(AttendanceSubject subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Remove Subject?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'Delete "${subject.name}" and its local attendance history from this device?',
            style: TextStyle(
              color: AppColors.adaptiveTextSecondary(brightness),
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(attendanceProvider.notifier).removeSubject(subject.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(attendanceProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'Attendance Tracker',
          style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
        ),
        bottom: CampusTabs(
          controller: _tabs,
          tabs: const [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.home_outlined, size: 16),
                SizedBox(width: 6),
                Text('Home'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.fact_check_outlined, size: 16),
                SizedBox(width: 6),
                Text('Mark Attendance'),
              ],
            ),
          ],
        ),
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: () => _showAddSubjectDialog(subjects),
              shape: const StadiumBorder(),
              icon: const Icon(Icons.add),
              label: const Text('Add a subject'),
            )
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _AttendanceHomeTab(
            subjects: subjects,
            onOpenSubject: (subject) =>
                context.push(AppRoutes.attendanceSubject(subject.id)),
            onDeleteSubject: _confirmRemoveSubject,
          ),
          _MarkAttendanceTab(subjects: subjects),
        ],
      ),
    );
  }
}

class _AttendanceHomeTab extends StatelessWidget {
  const _AttendanceHomeTab({
    required this.subjects,
    required this.onOpenSubject,
    required this.onDeleteSubject,
  });

  final List<AttendanceSubject> subjects;
  final ValueChanged<AttendanceSubject> onOpenSubject;
  final ValueChanged<AttendanceSubject> onDeleteSubject;

  String _formatPercent(AttendanceSubject subject) {
    if (subject.totalMarked == 0) return '0%';
    final pct = subject.percentage;
    return pct % 1 == 0
        ? '${pct.toStringAsFixed(0)}%'
        : '${pct.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);

    if (subjects.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: const [
          _LocalAttendanceDisclaimer(),
          SizedBox(height: 24),
          EmptyView(
            icon: Icons.event_available_outlined,
            title: 'No Subjects Added Yet',
            subtitle:
                'Tap "Add a subject" at the bottom right to start tracking your 75% attendance.',
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            '${subjects.length} / $maxAttendanceSubjects subjects · Target 75%',
            style: AppTextStyles.labelMedium.copyWith(color: textSecondary),
          ),
        ),
        for (final subject in subjects) ...[
          InkWell(
            onTap: () => onOpenSubject(subject),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: subject.isLowAttendance
                    ? warningColor.withValues(alpha: 0.14)
                    : AppColors.adaptiveCard(brightness),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: subject.isLowAttendance
                      ? warningColor.withValues(alpha: 0.7)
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
                          style: AppTextStyles.titleSmall.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subject.totalMarked == 0
                              ? 'No lectures marked yet'
                              : '${subject.presentCount} / ${subject.totalMarked} lectures attended',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (subject.isLowAttendance) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: warningColor.withValues(alpha: 0.2),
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
                          const SizedBox(height: 4),
                        ],
                        Text(
                          'Click to view details',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatPercent(subject),
                        style: AppTextStyles.titleLarge.copyWith(
                          color: subject.isLowAttendance
                              ? warningColor
                              : textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete subject',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: textSecondary,
                        ),
                        onPressed: () => onDeleteSubject(subject),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        const _LocalAttendanceDisclaimer(),
      ],
    );
  }
}

class _LocalAttendanceDisclaimer extends StatelessWidget {
  const _LocalAttendanceDisclaimer();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: infoColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: infoColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: infoColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Personal reference only: this feature does not represent official college attendance. '
              'All records are stored locally on this device—uninstalling the app will erase saved attendance.',
              style: AppTextStyles.bodySmall.copyWith(
                color: textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkAttendanceTab extends ConsumerStatefulWidget {
  const _MarkAttendanceTab({required this.subjects});

  final List<AttendanceSubject> subjects;

  @override
  ConsumerState<_MarkAttendanceTab> createState() => _MarkAttendanceTabState();
}

class _MarkAttendanceTabState extends ConsumerState<_MarkAttendanceTab> {
  late DateTime _selectedDate;
  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    const months = [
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
      'Dec',
    ];
    final formatted = '${date.day} ${months[date.month - 1]} ${date.year}';
    if (date == today) return 'Today · $formatted';
    if (date == yesterday) return 'Yesterday · $formatted';
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final brightness = Theme.of(context).brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);
    final dangerColor = AppColors.adaptiveDanger(brightness);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        AttendanceMonthCalendar(
          focusedMonth: _focusedMonth,
          selectedDate: _selectedDate,
          maxSelectableDate: today,
          onMonthChanged: (next) => setState(() => _focusedMonth = next),
          onDateSelected: (day) => setState(() => _selectedDate = day),
        ),
        const SizedBox(height: 12),

        // Selected date heading
        Text(
          'Selected: ${_formatDateLabel(_selectedDate)}',
          style: AppTextStyles.titleSmall.copyWith(
            color: textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),

        // Required reminder below the calendar and above the subjects
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: warningColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: warningColor.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(Icons.schedule_outlined, size: 17, color: warningColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Don't mark Present or Absent if no lecture is scheduled.",
                  style: AppTextStyles.bodySmall.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (widget.subjects.isEmpty)
          const EmptyView(
            icon: Icons.book_outlined,
            title: 'No Subjects Yet',
            subtitle:
                'Switch to the Home tab and tap "Add a subject" first.',
          )
        else
          for (final subject in widget.subjects) ...[
            Builder(
              builder: (context) {
                final mark = subject.markForDate(_selectedDate);
                final isPresent = mark == AttendanceMark.present;
                final isAbsent = mark == AttendanceMark.absent;
                final pctLabel = subject.totalMarked == 0
                    ? '0%'
                    : '${subject.percentage.toStringAsFixed(subject.percentage % 1 == 0 ? 0 : 1)}%';

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.adaptiveCard(brightness),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              subject.name,
                              style: AppTextStyles.titleSmall.copyWith(
                                color: textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            pctLabel,
                            style: AppTextStyles.labelMedium.copyWith(
                              color: subject.isLowAttendance
                                  ? warningColor
                                  : textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _AttendanceToggleButton(
                              label: 'Present',
                              icon: Icons.check_circle_outline,
                              selectedIcon: Icons.check_circle,
                              selected: isPresent,
                              accentColor: successColor,
                              onTap: () => ref
                                  .read(attendanceProvider.notifier)
                                  .toggleMark(
                                    subjectId: subject.id,
                                    date: _selectedDate,
                                    mark: AttendanceMark.present,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _AttendanceToggleButton(
                              label: 'Absent',
                              icon: Icons.cancel_outlined,
                              selectedIcon: Icons.cancel,
                              selected: isAbsent,
                              accentColor: dangerColor,
                              onTap: () => ref
                                  .read(attendanceProvider.notifier)
                                  .toggleMark(
                                    subjectId: subject.id,
                                    date: _selectedDate,
                                    mark: AttendanceMark.absent,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _AddSubjectDialog extends StatefulWidget {
  const _AddSubjectDialog({required this.existingSubjects});

  final List<AttendanceSubject> existingSubjects;

  @override
  State<_AddSubjectDialog> createState() => _AddSubjectDialogState();
}

class _AddSubjectDialogState extends State<_AddSubjectDialog> {
  final _ctrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      title: Text(
        'Add a Subject',
        style: TextStyle(
          color: AppColors.adaptiveTextPrimary(brightness),
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Subject Name',
            hintText: 'e.g. Data Structures',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          validator: (val) {
            final trimmed = val?.trim() ?? '';
            if (trimmed.isEmpty) {
              return 'Please enter a subject name';
            }
            final duplicate = widget.existingSubjects.any(
              (s) => s.name.toLowerCase() == trimmed.toLowerCase(),
            );
            if (duplicate) {
              return 'This subject is already added';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
          ),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.pop(context, _ctrl.text.trim());
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _AttendanceToggleButton extends StatelessWidget {
  const _AttendanceToggleButton({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? accentColor : Colors.transparent,
        foregroundColor: selected ? Colors.white : accentColor,
        side: BorderSide(
          color: accentColor.withValues(alpha: selected ? 1.0 : 0.6),
          width: selected ? 1.5 : 1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
      ),
      icon: Icon(selected ? selectedIcon : icon, size: 18),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}
