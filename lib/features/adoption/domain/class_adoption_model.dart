class ClassAdoptionSummary {
  const ClassAdoptionSummary({
    required this.classId,
    required this.className,
    required this.departmentCode,
    required this.year,
    required this.section,
    required this.onboardedCount,
    required this.totalEnrolled,
    required this.adoptionRate,
  });

  final String classId;
  final String className;
  final String departmentCode;
  final int year;
  final String section;
  final int onboardedCount;
  final int totalEnrolled;
  final double adoptionRate;

  int get pendingCount => totalEnrolled > onboardedCount ? totalEnrolled - onboardedCount : 0;

  factory ClassAdoptionSummary.fromJson(Map<String, dynamic> json) {
    return ClassAdoptionSummary(
      classId: json['class_id'] as String,
      className: json['class_name'] as String? ?? 'Class Section',
      departmentCode: json['department_code'] as String? ?? '',
      year: (json['year'] as num?)?.toInt() ?? 1,
      section: json['section'] as String? ?? 'A',
      onboardedCount: (json['onboarded_count'] as num?)?.toInt() ?? 0,
      totalEnrolled: (json['total_enrolled'] as num?)?.toInt() ?? 68,
      adoptionRate: (json['adoption_rate'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class StudentRosterItem {
  const StudentRosterItem({
    required this.id,
    required this.fullName,
    required this.rollNo,
    required this.email,
    required this.isOnboarded,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String rollNo;
  final String email;
  final bool isOnboarded;
  final DateTime? createdAt;

  factory StudentRosterItem.fromJson(Map<String, dynamic> json) {
    return StudentRosterItem(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? 'Student',
      rollNo: json['roll_no'] as String? ?? 'Pending Roll No',
      email: json['email'] as String? ?? '',
      isOnboarded: json['is_onboarded'] as bool? ?? false,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : null,
    );
  }
}

