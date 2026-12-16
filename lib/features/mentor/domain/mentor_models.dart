/// A student appointed as a Student Mentor by the Student Council.
class StudentMentorAssignment {
  const StudentMentorAssignment({
    required this.rowId,
    required this.userId,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.year,
    this.departmentCode,
  });

  final String rowId;
  final String userId;
  final String fullName;
  final String rollNo;
  final String email;
  final int? year;
  final String? departmentCode;
}

/// A student manually selected as a mentee by a Student Mentor.
class MenteeAssignment {
  const MenteeAssignment({
    required this.rowId,
    required this.mentorId,
    required this.menteeId,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.year,
    this.departmentCode,
    this.classLabel,
    this.createdAt,
  });

  final String rowId;
  final String mentorId;
  final String menteeId;
  final String fullName;
  final String rollNo;
  final String email;
  final int? year;
  final String? departmentCode;
  final String? classLabel;
  final DateTime? createdAt;

  factory MenteeAssignment.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>? ?? const {};
    final dept = profile['departments'] as Map<String, dynamic>?;
    final cls = profile['classes'] as Map<String, dynamic>?;
    final section = (cls?['section'] as String?)?.trim();
    final year = (profile['year'] as int?) ?? (cls?['year'] as int?);
    final classParts = [
      if (dept?['code'] != null) dept!['code'] as String,
      if (year != null) 'Year $year',
      if (section != null && section.isNotEmpty) 'Sec $section',
    ];
    return MenteeAssignment(
      rowId: json['id'] as String,
      mentorId: json['mentor_id'] as String,
      menteeId: json['mentee_id'] as String,
      fullName: (profile['full_name'] as String?)?.trim().isNotEmpty == true
          ? (profile['full_name'] as String).trim()
          : 'Unnamed Student',
      rollNo: (profile['roll_no'] as String?)?.trim().isNotEmpty == true
          ? (profile['roll_no'] as String).trim()
          : '—',
      email: (profile['email'] as String?) ?? '',
      year: year,
      departmentCode: dept?['code'] as String?,
      classLabel: classParts.isEmpty ? null : classParts.join(' · '),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

/// Mentor profile summary shown to a mentee on the My Mentor screen.
class AssignedMentorInfo {
  const AssignedMentorInfo({
    required this.mentorId,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.year,
    this.departmentCode,
    this.assignedAt,
  });

  final String mentorId;
  final String fullName;
  final String rollNo;
  final String email;
  final int? year;
  final String? departmentCode;
  final DateTime? assignedAt;

  factory AssignedMentorInfo.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>? ?? const {};
    final dept = profile['departments'] as Map<String, dynamic>?;
    return AssignedMentorInfo(
      mentorId: json['mentor_id'] as String,
      fullName: (profile['full_name'] as String?)?.trim().isNotEmpty == true
          ? (profile['full_name'] as String).trim()
          : 'Student Mentor',
      rollNo: (profile['roll_no'] as String?)?.trim().isNotEmpty == true
          ? (profile['roll_no'] as String).trim()
          : '—',
      email: (profile['email'] as String?) ?? '',
      year: profile['year'] as int?,
      departmentCode: dept?['code'] as String?,
      assignedAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

/// Search candidate displayed when a mentor manually picks mentees.
class MenteeCandidate {
  const MenteeCandidate({
    required this.userId,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.year,
    this.departmentCode,
    this.classLabel,
  });

  final String userId;
  final String fullName;
  final String rollNo;
  final String email;
  final int? year;
  final String? departmentCode;
  final String? classLabel;

  factory MenteeCandidate.fromProfileJson(Map<String, dynamic> json) {
    final dept = json['departments'] as Map<String, dynamic>?;
    final cls = json['classes'] as Map<String, dynamic>?;
    final section = (cls?['section'] as String?)?.trim();
    final year = (json['year'] as int?) ?? (cls?['year'] as int?);
    final classParts = [
      if (dept?['code'] != null) dept!['code'] as String,
      if (year != null) 'Year $year',
      if (section != null && section.isNotEmpty) 'Sec $section',
    ];
    return MenteeCandidate(
      userId: json['id'] as String,
      fullName: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? (json['full_name'] as String).trim()
          : 'Unnamed Student',
      rollNo: (json['roll_no'] as String?)?.trim().isNotEmpty == true
          ? (json['roll_no'] as String).trim()
          : '—',
      email: (json['email'] as String?) ?? '',
      year: year,
      departmentCode: dept?['code'] as String?,
      classLabel: classParts.isEmpty ? null : classParts.join(' · '),
    );
  }
}
