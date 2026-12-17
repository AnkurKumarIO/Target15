import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/core/constants/app_colors.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import '../../data/study_reminder_controller.dart';
import '../../domain/study_reminder.dart';

class StudyRemindersSection extends ConsumerWidget {
  const StudyRemindersSection({super.key, this.showHeading = true});

  final bool showHeading;

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, [
    StudyReminder? reminder,
  ]) async {
    final notificationScheduled = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _StudyReminderForm(reminder: reminder),
    );
    if (!context.mounted || notificationScheduled == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          notificationScheduled
              ? reminder == null
                  ? 'Reminder saved.'
                  : 'Reminder updated.'
              : reminder == null
                  ? 'Reminder saved, but notifications are unavailable or disabled.'
                  : 'Reminder updated, but notifications are unavailable or disabled.',
        ),
      ),
    );
  }

  Future<void> _markDone(
    BuildContext context,
    WidgetRef ref,
    int reminderId,
  ) async {
    try {
      await ref.read(studyRemindersProvider.notifier).markDone(reminderId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reminder marked done.')),
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                  error, 'Could not complete the reminder.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _deleteReminder(
    BuildContext context,
    WidgetRef ref,
    StudyReminder reminder,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Reminder?'),
        content: Text(
          'Delete "${reminder.title}" and cancel its scheduled alerts?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(studyRemindersProvider.notifier)
          .deleteReminder(reminder.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reminder deleted.')),
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(error, 'Could not delete the reminder.'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(studyRemindersProvider);
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showHeading)
                Expanded(
                  child: Text(
                    'Set reminders',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                )
              else
                const Spacer(),
              TextButton.icon(
                onPressed: () => _openForm(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          Text(
            'Local alerts: 24h, 10h, 5h, and 1h before, plus at the reminder time.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (reminders.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.alarm_add_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Add a reminder',
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final reminder in reminders)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.1),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    reminder.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      if (reminder.subject.isNotEmpty) reminder.subject,
                      _formatReminderTime(
                        context,
                        reminder.remindAt,
                        now,
                        tomorrow,
                        localizations,
                      ),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _openForm(context, ref, reminder),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Mark done',
                        icon: Icon(
                          Icons.check_circle_outline,
                          color: AppColors.adaptiveSuccess(theme.brightness),
                        ),
                        onPressed: () => _markDone(context, ref, reminder.id),
                      ),
                      IconButton(
                        tooltip: 'Delete reminder',
                        icon: const Icon(Icons.delete_outline),
                        color: AppColors.danger,
                        onPressed: () =>
                            _deleteReminder(context, ref, reminder),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  String _formatReminderTime(
    BuildContext context,
    DateTime remindAt,
    DateTime now,
    DateTime tomorrow,
    MaterialLocalizations localizations,
  ) {
    final time = TimeOfDay.fromDateTime(remindAt).format(context);
    if (remindAt.isBefore(now)) return 'Overdue · $time';
    if (DateUtils.isSameDay(remindAt, now)) return 'Today · $time';
    if (DateUtils.isSameDay(remindAt, tomorrow)) return 'Tomorrow · $time';
    return '${localizations.formatMediumDate(remindAt)} · $time';
  }
}

class _StudyReminderForm extends ConsumerStatefulWidget {
  const _StudyReminderForm({this.reminder});

  final StudyReminder? reminder;

  @override
  ConsumerState<_StudyReminderForm> createState() => _StudyReminderFormState();
}

class _StudyReminderFormState extends ConsumerState<_StudyReminderForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _subjectController = TextEditingController();
  late DateTime _remindAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    if (reminder == null) {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      _remindAt = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);
    } else {
      _titleController.text = reminder.title;
      _subjectController.text = reminder.subject;
      _remindAt = reminder.remindAt;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _remindAt,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );
    if (date == null || !mounted) return;
    setState(() {
      _remindAt = DateTime(
        date.year,
        date.month,
        date.day,
        _remindAt.hour,
        _remindAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_remindAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _remindAt = DateTime(
        _remindAt.year,
        _remindAt.month,
        _remindAt.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final notifier = ref.read(studyRemindersProvider.notifier);
      final notificationScheduled = widget.reminder == null
          ? await notifier.addReminder(
              title: _titleController.text,
              subject: _subjectController.text,
              remindAt: _remindAt,
            )
          : await notifier.updateReminder(
              id: widget.reminder!.id,
              title: _titleController.text,
              subject: _subjectController.text,
              remindAt: _remindAt,
            );
      if (mounted) Navigator.of(context).pop(notificationScheduled);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(error, 'Could not save the reminder.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(_remindAt);
    final time = TimeOfDay.fromDateTime(_remindAt).format(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.reminder == null ? 'Add reminder' : 'Edit reminder',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Quiz, assignments, events, etc.',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a reminder name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _subjectController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Subject (optional)',
                ),
              ),
              const SizedBox(height: 12),
              Text('Remind me at',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(date),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickTime,
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                    label: Text(time),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(widget.reminder == null
                        ? 'Save reminder'
                        : 'Save changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
