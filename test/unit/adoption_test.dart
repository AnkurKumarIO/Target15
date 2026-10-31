import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/adoption/domain/class_adoption_model.dart';

void main() {
  group('Class Adoption Domain Models', () {
    test('ClassAdoptionSummary calculates pending count and rate correctly', () {
      const summary = ClassAdoptionSummary(
        classId: 'cls-1',
        className: 'CSE 3-A',
        departmentCode: 'CSE',
        year: 3,
        section: 'A',
        onboardedCount: 50,
        totalEnrolled: 68,
        adoptionRate: 73.5,
      );

      expect(summary.pendingCount, 18);
      expect(summary.adoptionRate, 73.5);
      expect(summary.className, 'CSE 3-A');
    });

    test('ClassAdoptionSummary parses from JSON with null safety defaults', () {
      final json = {
        'class_id': 'cls-test',
        'class_name': 'ECE 2-B',
        'department_code': 'ECE',
        'year': 2,
        'section': 'B',
        'onboarded_count': 40,
        'total_enrolled': 60,
        'adoption_rate': 66.7,
      };

      final parsed = ClassAdoptionSummary.fromJson(json);
      expect(parsed.classId, 'cls-test');
      expect(parsed.className, 'ECE 2-B');
      expect(parsed.onboardedCount, 40);
      expect(parsed.totalEnrolled, 60);
      expect(parsed.pendingCount, 20);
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
