import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../domain/study_reminder.dart';

abstract interface class StudyReminderNotificationScheduler {
  Future<bool> schedule(StudyReminder reminder);
  Future<void> cancel(int id);
}

class LocalStudyReminderNotifications
    implements StudyReminderNotificationScheduler {
  static const _leadTimes = [
    Duration(hours: 24),
    Duration(hours: 10),
    Duration(hours: 5),
    Duration(hours: 1),
    Duration.zero,
  ];
  static const _maxNotificationId = 0x7fffffff;
  static const _notificationCount = 5;
  static const _maxReminderId = _maxNotificationId ~/ 10;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  Future<void> _ensureInitialized() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone));
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_campus_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  @override
  Future<bool> schedule(StudyReminder reminder) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return false;
    }
    await cancel(reminder.id);
    await _ensureInitialized();
    final hasPermission = await _requestPermission();
    if (!hasPermission) return false;

    try {
      for (var index = 0; index < _leadTimes.length; index++) {
        final leadTime = _leadTimes[index];
        final scheduledAt = reminder.remindAt.subtract(leadTime);
        if (!scheduledAt.isAfter(DateTime.now())) continue;

        final isDue = leadTime == Duration.zero;
        final leadLabel = switch (leadTime.inHours) {
          24 => 'in 24 hours',
          10 => 'in 10 hours',
          5 => 'in 5 hours',
          1 => 'in 1 hour',
          _ => 'now',
        };
        final details = [
          if (reminder.subject.isNotEmpty) reminder.subject,
          if (!isDue) leadLabel,
        ].join(' · ');

        await _plugin.zonedSchedule(
          _notificationId(reminder.id, index),
          isDue ? reminder.title : '${reminder.title} — $leadLabel',
          details,
          timezone.TZDateTime.from(scheduledAt, timezone.local),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'study_reminders',
              'Study reminders',
              channelDescription: 'Quiz and assignment reminders',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: 'study_reminder:${reminder.id}',
        );
      }
    } on Exception {
      await cancel(reminder.id);
      rethrow;
    }
    return true;
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notificationsAllowed =
          await android?.requestNotificationsPermission() ?? true;
      if (!notificationsAllowed) return false;
      final canScheduleExactly =
          await android?.canScheduleExactNotifications() ?? true;
      if (canScheduleExactly) return true;
      return await android?.requestExactAlarmsPermission() ?? false;
    }

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        true;
  }

  @override
  Future<void> cancel(int id) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    await _ensureInitialized();
    for (var index = 0; index < _leadTimes.length; index++) {
      await _plugin.cancel(_notificationId(id, index));
    }
    final legacyAlert = (await _plugin.pendingNotificationRequests()).any(
      (request) => request.id == id && request.payload == 'study_reminder:$id',
    );
    if (legacyAlert) await _plugin.cancel(id);
  }

  static int _notificationId(int reminderId, int index) {
    final base =
        reminderId <= _maxReminderId ? reminderId : reminderId % _maxReminderId;
    return _maxReminderId + base * _notificationCount + index;
  }
}
