class ClassAdoptionSummary {
  const ClassAdoptionSummary({
    required this.classId,
    required this.className,
    required this.departmentCode,
    required this.year,
    required this.section,
    required this.totalRegistered,
    required this.joinedThisWeek,
    required this.joinedThisMonth,
    this.latestJoin,
  });

  final String    classId;
  final String    className;
  final String    departmentCode;
  final int       year;
  final String    section;
  final int       totalRegistered;
  final int       joinedThisWeek;
  final int       joinedThisMonth;
  final DateTime? latestJoin;

  factory ClassAdoptionSummary.fromJson(Map<String, dynamic> json) {
    return ClassAdoptionSummary(
      classId:         json['class_id']          as String,
      className:       (json['class_name']        as String?) ?? 'Class Section',
      departmentCode:  (json['department_code']   as String?) ?? '',
      year:            (json['year']              as num?)?.toInt() ?? 1,
      section:         (json['section']           as String?) ?? 'A',
      totalRegistered: (json['total_registered']  as num?)?.toInt() ?? 0,
      joinedThisWeek:  (json['joined_this_week']  as num?)?.toInt() ?? 0,
      joinedThisMonth: (json['joined_this_month'] as num?)?.toInt() ?? 0,
      latestJoin:      json['latest_join'] != null
          ? DateTime.tryParse(json['latest_join'] as String)
          : null,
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

  final String    id;
  final String    fullName;
  final String    rollNo;
  final String    email;
  final bool      isOnboarded;
  final DateTime? createdAt;

  factory StudentRosterItem.fromJson(Map<String, dynamic> json) {
    return StudentRosterItem(
      id:          json['id']           as String,
      fullName:    (json['full_name']   as String?) ?? 'Student',
      rollNo:      (json['roll_no']     as String?) ?? '',
      email:       (json['email']       as String?) ?? '',
      isOnboarded: (json['is_onboarded'] as bool?)  ?? false,
      createdAt:   json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}
