import 'class_model.dart';
import 'department_model.dart';

class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.email,
    this.fullName,
    this.rollNo,
    this.departmentId,
    this.year,
    this.classId,
    this.isOnboarded = false,
    this.department,
    this.classModel,
    this.createdAt,
  });

  final String id;
  final String email;
  final String? fullName;
  final String? rollNo;
  final String? departmentId;
  final int? year;
  final String? classId;
  final bool isOnboarded;
  final DepartmentModel? department;
  final ClassModel? classModel;
  final DateTime? createdAt;

  ProfileModel copyWith({
    String? fullName,
    String? rollNo,
    String? departmentId,
    int? year,
    String? classId,
    bool? isOnboarded,
    DepartmentModel? department,
    ClassModel? classModel,
  }) {
    return ProfileModel(
      id: id,
      email: email,
      fullName: fullName ?? this.fullName,
      rollNo: rollNo ?? this.rollNo,
      departmentId: departmentId ?? this.departmentId,
      year: year ?? this.year,
      classId: classId ?? this.classId,
      isOnboarded: isOnboarded ?? this.isOnboarded,
      department: department ?? this.department,
      classModel: classModel ?? this.classModel,
      createdAt: createdAt,
    );
  }

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      email: (json['email'] as String?) ?? '',
      fullName: json['full_name'] as String?,
      rollNo: json['roll_no'] as String?,
      departmentId: json['department_id'] as String?,
      year: json['year'] as int?,
      classId: json['class_id'] as String?,
      isOnboarded: (json['is_onboarded'] as bool?) ?? false,
      department: json['departments'] != null
          ? DepartmentModel.fromJson(
              json['departments'] as Map<String, dynamic>)
          : null,
      classModel: json['classes'] != null
          ? ClassModel.fromJson(json['classes'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'full_name': fullName,
      'roll_no': rollNo,
      'department_id': departmentId,
      'year': year,
      'class_id': classId,
      'is_onboarded': isOnboarded,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }
}
