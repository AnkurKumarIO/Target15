import 'package:college_buddy/features/attendance/data/attendance_controller.dart';
import 'package:college_buddy/features/attendance/domain/attendance_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AttendanceNotifier & AttendanceSubject', () {
    test('calculates percentage and <75% low attendance accurately', () {
      const s0 = AttendanceSubject(id: '1', name: 'OS');
      expect(s0.percentage, 0.0);
      expect(s0.isLowAttendance, isFalse);

      const s75 = AttendanceSubject(
        id: '1',
        name: 'OS',
        marks: {
          '2026-12-01': AttendanceMark.present,
          '2026-12-02': AttendanceMark.present,
          '2026-12-03': AttendanceMark.present,
          '2026-12-04': AttendanceMark.absent,
        },
      );
      expect(s75.percentage, 75.0);
      expect(s75.isLowAttendance, isFalse);

      const sLow = AttendanceSubject(
        id: '1',
        name: 'OS',
        marks: {
          '2026-12-01': AttendanceMark.present,
          '2026-12-02': AttendanceMark.present,
          '2026-12-03': AttendanceMark.absent,
        },
      );
      expect(sLow.percentage, closeTo(66.67, 0.05));
      expect(sLow.isLowAttendance, isTrue);
    });

    test('persists locally, enforces max 10 subjects, and reverses marks',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final notifier = AttendanceNotifier(
        prefs: prefs,
        storageKey: 'attendance_test_user',
      );

      for (var i = 1; i <= maxAttendanceSubjects; i++) {
        await notifier.addSubject('Subject $i');
      }
      expect(notifier.state.length, maxAttendanceSubjects);

      await expectLater(
        notifier.addSubject('Subject 11'),
        throwsStateError,
      );
      await expectLater(
        notifier.addSubject('  subject 1 '),
        throwsStateError,
      );

      final target = notifier.state.first;
      final today = DateTime(2026, 12, 15);
      final yesterday = DateTime(2026, 12, 14);

      await notifier.toggleMark(
        subjectId: target.id,
        date: today,
        mark: AttendanceMark.present,
      );
      expect(notifier.state.first.markForDate(today), AttendanceMark.present);

      // Tapping same mark again reverses/unmarks it
      await notifier.toggleMark(
        subjectId: target.id,
        date: today,
        mark: AttendanceMark.present,
      );
      expect(notifier.state.first.markForDate(today), isNull);

      await notifier.toggleMark(
        subjectId: target.id,
        date: yesterday,
        mark: AttendanceMark.absent,
      );
      expect(notifier.state.first.markForDate(yesterday), AttendanceMark.absent);

      // Re-reading from SharedPreferences preserves everything
      final reloaded = AttendanceNotifier(
        prefs: prefs,
        storageKey: 'attendance_test_user',
      );
      expect(reloaded.state.length, maxAttendanceSubjects);
      expect(reloaded.state.first.markForDate(yesterday), AttendanceMark.absent);
    });
  });
}
