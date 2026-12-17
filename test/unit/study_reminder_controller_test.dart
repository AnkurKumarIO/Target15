import 'package:college_buddy/features/study_buddy/data/local_study_reminder_notifications.dart';
import 'package:college_buddy/features/study_buddy/data/study_reminder_controller.dart';
import 'package:college_buddy/features/study_buddy/domain/study_reminder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeReminderNotifications implements StudyReminderNotificationScheduler {
  final scheduled = <StudyReminder>[];
  final cancelled = <int>[];
  bool permissionGranted = true;

  @override
  Future<bool> schedule(StudyReminder reminder) async {
    scheduled.add(reminder);
    return permissionGranted;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
  }
}

void main() {
  late SharedPreferences preferences;
  late _FakeReminderNotifications notifications;
  late StudyReminderNotifier notifier;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    notifications = _FakeReminderNotifications();
    notifier = StudyReminderNotifier(
      prefs: preferences,
      storageKey: 'study_reminders_test',
      notifications: notifications,
    );
  });

  test('saves a reminder locally and marking it done cancels its alert',
      () async {
    final remindAt = DateTime.now().add(const Duration(days: 1));
    final notificationScheduled = await notifier.addReminder(
      title: 'Algorithms quiz',
      subject: 'Algorithms',
      remindAt: remindAt,
    );

    expect(notificationScheduled, isTrue);
    expect(notifier.state, hasLength(1));
    final reminder = notifier.state.single;
    expect(reminder.title, 'Algorithms quiz');
    final savedReminder = StudyReminder.decodeList(
      preferences.getString('study_reminders_test'),
    ).single;
    expect(savedReminder.id, reminder.id);
    expect(savedReminder.title, reminder.title);
    expect(savedReminder.subject, reminder.subject);
    expect(savedReminder.remindAt, reminder.remindAt);
    expect(notifications.scheduled.single.id, reminder.id);

    await notifier.markDone(reminder.id);

    expect(notifier.state, isEmpty);
    expect(
      StudyReminder.decodeList(
        preferences.getString('study_reminders_test'),
      ),
      isEmpty,
    );
    expect(notifications.cancelled, [reminder.id]);
  });

  test('keeps reminder in list when notification permission is denied',
      () async {
    notifications.permissionGranted = false;

    final scheduled = await notifier.addReminder(
      title: 'Submit assignment',
      subject: '',
      remindAt: DateTime.now().add(const Duration(hours: 2)),
    );

    expect(scheduled, isFalse);
    expect(notifier.state, hasLength(1));
    expect(preferences.getString('study_reminders_test'), isNotNull);
  });

  test('deleting a reminder cancels its alert and removes it locally',
      () async {
    await notifier.addReminder(
      title: 'Delete this reminder',
      subject: '',
      remindAt: DateTime.now().add(const Duration(hours: 2)),
    );
    final reminder = notifier.state.single;

    await notifier.deleteReminder(reminder.id);

    expect(notifier.state, isEmpty);
    expect(
      StudyReminder.decodeList(
        preferences.getString('study_reminders_test'),
      ),
      isEmpty,
    );
    expect(notifications.cancelled, [reminder.id]);
  });

  test('updates an existing reminder locally without changing its id',
      () async {
    final originalTime = DateTime.now().add(const Duration(days: 1));
    await notifier.addReminder(
      title: 'Algorithms quiz',
      subject: 'Algorithms',
      remindAt: originalTime,
    );
    final originalId = notifier.state.single.id;
    final updatedTime = DateTime.now().add(const Duration(days: 2));

    final scheduled = await notifier.updateReminder(
      id: originalId,
      title: 'Operating systems exam',
      subject: 'OS',
      remindAt: updatedTime,
    );

    expect(scheduled, isTrue);
    expect(notifier.state, hasLength(1));
    final updated = notifier.state.single;
    expect(updated.id, originalId);
    expect(updated.title, 'Operating systems exam');
    expect(updated.subject, 'OS');
    expect(updated.remindAt, updatedTime);
    final saved = StudyReminder.decodeList(
      preferences.getString('study_reminders_test'),
    ).single;
    expect(saved.id, updated.id);
    expect(saved.title, updated.title);
    expect(saved.subject, updated.subject);
    expect(saved.remindAt, updated.remindAt);
    expect(notifications.scheduled.last, updated);
  });

  test('rejects empty titles and reminder times in the past', () async {
    final future = DateTime.now().add(const Duration(hours: 1));

    await expectLater(
      notifier.addReminder(
        title: '  ',
        subject: '',
        remindAt: future,
      ),
      throwsArgumentError,
    );
    await expectLater(
      notifier.addReminder(
        title: 'Late reminder',
        subject: '',
        remindAt: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
      throwsArgumentError,
    );
  });

  test('loads reminders saved with a legacy category field', () {
    final reminders = StudyReminder.decodeList(
      '[{"id":1,"title":"Old quiz","subject":"","kind":"quiz",'
      '"remindAt":"2026-12-17T09:00:00.000"}]',
    );

    expect(reminders.single.title, 'Old quiz');
  });
}
