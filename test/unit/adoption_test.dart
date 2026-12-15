import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/adoption/domain/class_adoption_model.dart';

void main() {
  group('Class Adoption Domain Models', () {
    test('ClassAdoptionSummary stores registration counts correctly', () {
      const summary = ClassAdoptionSummary(
        classId: 'cls-1',
        className: 'CSE 3-A',
        departmentCode: 'CSE',
        year: 3,
        section: 'A',
        totalRegistered: 50,
        joinedThisWeek: 4,
        joinedThisMonth: 18,
      );
      expect(summary.totalRegistered, 50);
      expect(summary.joinedThisWeek, 4);
      expect(summary.joinedThisMonth, 18);
      expect(summary.className, 'CSE 3-A');
    });

    test('ClassAdoptionSummary parses from JSON with null safety defaults', () {
      final json = {
        'class_id': 'cls-test',
        'class_name': 'ECE 2-B',
        'department_code': 'ECE',
        'year': 2,
        'section': 'B',
        'total_registered': 40,
        'joined_this_week': 3,
        'joined_this_month': 15,
        'latest_join': null,
      };
      final parsed = ClassAdoptionSummary.fromJson(json);
      expect(parsed.classId, 'cls-test');
      expect(parsed.className, 'ECE 2-B');
      expect(parsed.totalRegistered, 40);
      expect(parsed.joinedThisWeek, 3);
      expect(parsed.latestJoin, isNull);
    });

    test('StudentRosterItem parses from JSON properly', () {
      final json = {
        'id': 'st-10',
        'full_name': 'Test Student',
        'roll_no': 'BT22CSE099',
        'email': 'student@students.vnit.ac.in',
        'is_onboarded': true,
        'created_at': DateTime.now().toIso8601String(),
      };
      final student = StudentRosterItem.fromJson(json);
      expect(student.id, 'st-10');
      expect(student.fullName, 'Test Student');
      expect(student.rollNo, 'BT22CSE099');
      expect(student.isOnboarded, isTrue);
    });
  });
}
