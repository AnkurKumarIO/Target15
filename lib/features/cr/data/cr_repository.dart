import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

/// Compares VNIT roll numbers naturally so `BT25CSE001` < `BT25CSE002` < `BT25CSE010`.
/// Non-empty roll numbers always sort before null or empty roll numbers.
int compareRollNumbers(String? a, String? b) {
  final aClean = (a ?? '').trim().toUpperCase();
  final bClean = (b ?? '').trim().toUpperCase();

  if (aClean.isEmpty && bClean.isEmpty) return 0;
  if (aClean.isEmpty) return 1;
  if (bClean.isEmpty) return -1;

  final tokenPattern = RegExp(r'\d+|[^\d]+');
  final aTokens =
      tokenPattern.allMatches(aClean).map((m) => m.group(0)!).toList();
  final bTokens =
      tokenPattern.allMatches(bClean).map((m) => m.group(0)!).toList();

  final minLen =
      aTokens.length < bTokens.length ? aTokens.length : bTokens.length;
  for (var i = 0; i < minLen; i++) {
    final ta = aTokens[i];
    final tb = bTokens[i];

    final na = int.tryParse(ta);
    final nb = int.tryParse(tb);
    if (na != null && nb != null) {
      final numCmp = na.compareTo(nb);
      if (numCmp != 0) return numCmp;
      final strCmp = ta.compareTo(tb);
      if (strCmp != 0) return strCmp;
    } else {
      final strCmp = ta.compareTo(tb);
      if (strCmp != 0) return strCmp;
    }
  }
  return aTokens.length.compareTo(bTokens.length);
}

class CrStudentEntry {
  const CrStudentEntry({
    required this.id,
    required this.fullName,
    required this.email,
    this.rollNo,
    this.year,
    this.classId,
    this.section,
    this.isOnboarded = false,
  });

  final String id;
  final String fullName;
  final String email;
  final String? rollNo;
  final int? year;
  final String? classId;
  final String? section;
  final bool isOnboarded;

  factory CrStudentEntry.fromJson(Map<String, dynamic> json) {
    final classMap = json['classes'] as Map<String, dynamic>?;
    final rawName = (json['full_name'] as String?)?.trim();
    final email = (json['email'] as String?)?.trim() ?? '';
    return CrStudentEntry(
      id: json['id'] as String,
      fullName: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (email.isNotEmpty ? email.split('@').first : 'Student'),
      email: email,
      rollNo: (json['roll_no'] as String?)?.trim(),
      year: json['year'] as int?,
      classId: json['class_id'] as String?,
      section: (classMap?['section'] as String?)?.trim(),
      isOnboarded: (json['is_onboarded'] as bool?) ?? false,
    );
  }

  static int sortByRoll(CrStudentEntry a, CrStudentEntry b) {
    final rollCmp = compareRollNumbers(a.rollNo, b.rollNo);
    if (rollCmp != 0) return rollCmp;
    final nameCmp = a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    if (nameCmp != 0) return nameCmp;
    return a.email.toLowerCase().compareTo(b.email.toLowerCase());
  }
}

class CrCohortInfo {
  const CrCohortInfo({
    this.departmentId,
    this.departmentCode,
    this.departmentName,
    this.year,
    this.classId,
    this.section,
  });

  final String? departmentId;
  final String? departmentCode;
  final String? departmentName;
  final int? year;
  final String? classId;
  final String? section;

  bool get hasDeptAndYear =>
      departmentId != null && departmentId!.isNotEmpty && year != null;

  String get displayLabel {
    final dept = (departmentCode != null && departmentCode!.isNotEmpty)
        ? departmentCode!
        : (departmentName ?? 'Department');
    if (year == null) return dept;
    return '$dept • ${_ordinalYear(year!)}';
  }

  String get classDisplayLabel {
    final dept = (departmentCode != null && departmentCode!.isNotEmpty)
        ? departmentCode!
        : (departmentName ?? 'Class');
    if (year == null) return dept;
    if (section != null && section!.isNotEmpty) {
      return '$dept $year-$section';
    }
    return '$dept ${_ordinalYear(year!)}';
  }

  static String _ordinalYear(int y) {
    switch (y) {
      case 1:
        return '1st Year';
      case 2:
        return '2nd Year';
      case 3:
        return '3rd Year';
      case 4:
        return '4th Year';
      default:
        return 'Year $y';
    }
  }
}

class CrRepository {
  CrRepository(this._supabase);

  final SupabaseClient _supabase;

  static const List<CrStudentEntry> devSampleStudents = [
    CrStudentEntry(
      id: 'dev-stu-1',
      fullName: 'Aarav Sharma',
      email: 'bt25cse001@students.vnit.ac.in',
      rollNo: 'BT25CSE001',
      classId: 'cls-cse-3a',
      section: 'A',
      isOnboarded: true,
    ),
    CrStudentEntry(
      id: 'dev-stu-2',
      fullName: 'Bhavna Deshmukh',
      email: 'bt25cse002@students.vnit.ac.in',
      rollNo: 'BT25CSE002',
      classId: 'cls-cse-3a',
      section: 'A',
      isOnboarded: true,
    ),
    CrStudentEntry(
      id: 'dev-stu-3',
      fullName: 'Chetan Kulkarni',
      email: 'bt25cse003@students.vnit.ac.in',
      rollNo: 'BT25CSE003',
      classId: 'cls-cse-3b',
      section: 'B',
      isOnboarded: true,
    ),
    CrStudentEntry(
      id: 'dev-stu-4',
      fullName: 'Devika Nair',
      email: 'bt25cse010@students.vnit.ac.in',
      rollNo: 'BT25CSE010',
      classId: 'cls-cse-3a',
      section: 'A',
      isOnboarded: false,
    ),
    CrStudentEntry(
      id: 'dev-stu-5',
      fullName: 'Eshan Verma',
      email: 'bt25cse012@students.vnit.ac.in',
      rollNo: 'BT25CSE012',
      classId: 'cls-cse-3b',
      section: 'B',
      isOnboarded: true,
    ),
  ];

  /// Resolves the CR's department, year, and class context from profile and role records.
  Future<CrCohortInfo> resolveCrCohort({
    required ProfileModel? profile,
    required UserRolesState? rolesState,
    bool isDev = false,
  }) async {
    String? deptId = profile?.departmentId ?? profile?.classModel?.departmentId;
    String? deptCode = profile?.department?.code;
    String? deptName = profile?.department?.name;
    int? year = profile?.year ?? profile?.classModel?.year;
    String? classId = profile?.classId;
    String? section = profile?.classModel?.section;

    // Prefer an explicit CR role assignment if present so assigned CR scope wins.
    if (rolesState != null) {
      for (final r in rolesState.deptCouncilRoles) {
        if (!r.isCr) continue;
        if (r.classId != null && r.classId!.isNotEmpty) {
          classId = r.classId;
        }
        if ((deptId == null || deptId.isEmpty) && r.departmentId.isNotEmpty) {
          deptId = r.departmentId;
        }
        break;
      }
    }

    if ((classId == null || classId.isEmpty) && rolesState != null) {
      for (final r in rolesState.roles) {
        if (r.role == AppRole.classRep &&
            r.scopeId != null &&
            r.scopeId!.isNotEmpty) {
          classId = r.scopeId;
          break;
        }
      }
    }

    if (isDev) {
      return CrCohortInfo(
        departmentId: deptId ?? 'dept-cse',
        departmentCode: deptCode ?? 'CSE',
        departmentName: deptName ?? 'Computer Science & Engineering',
        year: year ?? 3,
        classId: classId ?? 'cls-cse-3a',
        section: section ?? 'A',
      );
    }

    // Fill missing dept/year from the assigned class row in Supabase.
    if (classId != null &&
        classId.isNotEmpty &&
        (deptId == null || year == null || deptCode == null || section == null)) {
      try {
        final classRow = await _supabase
            .from('classes')
            .select('id, department_id, year, section, departments(id, code, name)')
            .eq('id', classId)
            .maybeSingle();

        if (classRow != null) {
          deptId ??= classRow['department_id'] as String?;
          year ??= classRow['year'] as int?;
          section ??= classRow['section'] as String?;
          final deptMap = classRow['departments'] as Map<String, dynamic>?;
          deptCode ??= deptMap?['code'] as String?;
          deptName ??= deptMap?['name'] as String?;
        }
      } catch (_) {}
    }

    // Fill missing department label if we have departmentId but not code/name.
    if (deptId != null &&
        deptId.isNotEmpty &&
        (deptCode == null || deptName == null)) {
      try {
        final deptRow = await _supabase
            .from('departments')
            .select('id, code, name')
            .eq('id', deptId)
            .maybeSingle();
        if (deptRow != null) {
          deptCode ??= deptRow['code'] as String?;
          deptName ??= deptRow['name'] as String?;
        }
      } catch (_) {}
    }

    return CrCohortInfo(
      departmentId: deptId,
      departmentCode: deptCode,
      departmentName: deptName,
      year: year,
      classId: classId,
      section: section,
    );
  }

  /// Fetches all students matching [departmentId] and [year], sorted naturally
  /// by [CrStudentEntry.rollNo] (`BT25CSE001` before `BT25CSE002`, etc.).
  Future<List<CrStudentEntry>> getDepartmentYearStudents({
    required String departmentId,
    required int year,
    bool isDev = false,
  }) async {
    if (isDev) {
      final list = List<CrStudentEntry>.from(devSampleStudents)
        ..sort(CrStudentEntry.sortByRoll);
      return list;
    }

    final rows = await _supabase
        .from('profiles')
        .select('id, full_name, email, roll_no, class_id, is_onboarded, classes(section)')
        .eq('department_id', departmentId)
        .eq('year', year);

    final students = (rows as List<dynamic>)
        .map((r) => CrStudentEntry.fromJson(r as Map<String, dynamic>))
        .toList()
      ..sort(CrStudentEntry.sortByRoll);

    return students;
  }
}
