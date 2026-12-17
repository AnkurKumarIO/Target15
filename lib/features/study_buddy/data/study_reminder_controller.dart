import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:college_buddy/core/storage/shared_preferences_provider.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';

import '../domain/study_reminder.dart';
import 'local_study_reminder_notifications.dart';

final studyReminderNotificationsProvider =
    Provider<StudyReminderNotificationScheduler>(
  (ref) => LocalStudyReminderNotifications(),
);

final studyRemindersProvider =
    StateNotifierProvider<StudyReminderNotifier, List<StudyReminder>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final userId = ref.watch(currentUserProvider)?.id;
  return StudyReminderNotifier(
    prefs: prefs,
    storageKey:
        'study_reminders_v1_${userId?.isNotEmpty == true ? userId : 'local'}',
    notifications: ref.watch(studyReminderNotificationsProvider),
  );
});

class StudyReminderNotifier extends StateNotifier<List<StudyReminder>> {
  static const _maxReminderId = 0x7fffffff ~/ 10;

  StudyReminderNotifier({
    required SharedPreferences? prefs,
    required String storageKey,
    required StudyReminderNotificationScheduler notifications,
  })  : _prefs = prefs,
        _storageKey = storageKey,
        _notifications = notifications,
        super(StudyReminder.decodeList(prefs?.getString(storageKey)));

  final SharedPreferences? _prefs;
  final String _storageKey;
  final StudyReminderNotificationScheduler _notifications;

  Future<bool> addReminder({
    required String title,
    required String subject,
    required DateTime remindAt,
  }) async {
    final cleanedTitle = title.trim();
    if (cleanedTitle.isEmpty) {
      throw ArgumentError('Enter a reminder name.');
    }
    if (!remindAt.isAfter(DateTime.now())) {
      throw ArgumentError('Choose a reminder time in the future.');
    }
    final prefs = _requirePreferences();
    final id = _nextNotificationId();
    final reminder = StudyReminder(
      id: id,
      title: cleanedTitle,
      subject: subject.trim(),
      remindAt: remindAt,
    );
    final next = [...state, reminder]
      ..sort((a, b) => a.remindAt.compareTo(b.remindAt));

    final notificationScheduled = await _notifications.schedule(reminder);
    try {
      await _save(prefs, next);
    } on Exception {
      if (notificationScheduled) await _notifications.cancel(id);
      rethrow;
    }
    state = next;
    return notificationScheduled;
  }

  Future<bool> updateReminder({
    required int id,
    required String title,
    required String subject,
    required DateTime remindAt,
  }) async {
    final cleanedTitle = title.trim();
    if (cleanedTitle.isEmpty) {
      throw ArgumentError('Enter a reminder name.');
    }
    if (!remindAt.isAfter(DateTime.now())) {
      throw ArgumentError('Choose a reminder time in the future.');
    }
    final prefs = _requirePreferences();
    final index = state.indexWhere((reminder) => reminder.id == id);
    if (index == -1) return false;

    final previous = state[index];
    final updated = StudyReminder(
      id: id,
      title: cleanedTitle,
      subject: subject.trim(),
      remindAt: remindAt,
    );
    final next = [...state]..[index] = updated;
    next.sort((a, b) => a.remindAt.compareTo(b.remindAt));

    final notificationScheduled = await _notifications.schedule(updated);
    try {
      await _save(prefs, next);
    } on Exception {
      await _notifications.cancel(id);
      if (previous.remindAt.isAfter(DateTime.now())) {
        await _notifications.schedule(previous);
      }
      rethrow;
    }
    state = next;
    return notificationScheduled;
  }

  Future<void> markDone(int id) async {
    await _remove(id);
  }

  Future<void> deleteReminder(int id) async {
    await _remove(id);
  }

  Future<void> _remove(int id) async {
    final prefs = _requirePreferences();
    StudyReminder? reminder;
    for (final item in state) {
      if (item.id == id) {
        reminder = item;
        break;
      }
    }
    if (reminder == null) return;
    final next = state.where((item) => item.id != id).toList();

    await _notifications.cancel(id);
    try {
      await _save(prefs, next);
    } on Exception {
      if (reminder.remindAt.isAfter(DateTime.now())) {
        await _notifications.schedule(reminder);
      }
      rethrow;
    }
    state = next;
  }

  SharedPreferences _requirePreferences() {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Local reminder storage is not initialized.');
    }
    return prefs;
  }

  int _nextNotificationId() {
    var candidate = DateTime.now().microsecondsSinceEpoch % _maxReminderId;
    while (
        candidate == 0 || state.any((reminder) => reminder.id == candidate)) {
      candidate = candidate == _maxReminderId ? 1 : candidate + 1;
    }
    return candidate;
  }

  Future<void> _save(
    SharedPreferences prefs,
    List<StudyReminder> reminders,
  ) async {
    final saved = await prefs.setString(
      _storageKey,
      StudyReminder.encodeList(reminders),
    );
    if (!saved) throw StateError('Could not save your reminder locally.');
  }
}
