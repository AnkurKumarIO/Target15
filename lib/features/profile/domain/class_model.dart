class ClassModel {
  const ClassModel({
    required this.id,
    required this.departmentId,
    required this.year,
    required this.section,
  });

  final String id;
  final String departmentId;
  final int year;
  final String section;

  String get displayName => 'Year $year - Sec $section';

  factory ClassModel.fromJson(Map<String, dynamic> json) {
    return ClassModel(
      id: json['id'] as String,
      departmentId: json['department_id'] as String,
      year: json['year'] as int,
      section: json['section'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'department_id': departmentId,
      'year': year,
      'section': section,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClassModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
