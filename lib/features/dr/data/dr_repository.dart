import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

class DrScopeInfo {
  const DrScopeInfo({
    required this.departmentId,
    required this.departmentCode,
    required this.departmentName,
    required this.post,
    this.canPost = true,
    this.canManageMembers = true,
  });

  final String departmentId;
  final String departmentCode;
  final String departmentName;
  final String post; // 'dr' or 'adr'
  final bool canPost;
  final bool canManageMembers;
}

class DrMemberAssignment {
  const DrMemberAssignment({
    required this.id,
    required this.departmentId,
    required this.userId,
    required this.post,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.classId,
    this.classYear,
    this.classSection,
    this.profileYear,
    this.canPost = true,
    this.canManageMembers = false,
  });

  final String id;
  final String departmentId;
  final String userId;
  final String post; // 'cr', 'acr', 'tnp_rep', 'sports_secretary', ...
  final String fullName;
  final String rollNo;
  final String email;
  final String? classId;
  final int? classYear;
  final String? classSection;
  final int? profileYear;
  final bool canPost;
  final bool canManageMembers;

  /// Prefers explicit class year, falling back to the student's profile year.
  int? get effectiveYear => classYear ?? profileYear;

  factory DrMemberAssignment.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>? ?? {};
    final classMap = json['classes'] as Map<String, dynamic>?;
    final rawName = (profile['full_name'] as String?)?.trim();
    final email = (profile['email'] as String?)?.trim() ?? '';
    return DrMemberAssignment(
      id: json['id'] as String,
      departmentId: json['department_id'] as String,
      userId: json['user_id'] as String,
      post: json['post'] as String,
      classId: json['class_id'] as String?,
      classYear: classMap?['year'] as int?,
      classSection: (classMap?['section'] as String?)?.trim(),
      profileYear: profile['year'] as int?,
      fullName: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (email.isNotEmpty ? email.split('@').first : 'Student'),
      rollNo: (profile['roll_no'] as String?)?.trim().isNotEmpty == true
          ? (profile['roll_no'] as String).trim()
          : '—',
      email: email,
      canPost: (json['can_post'] as bool?) ?? true,
      canManageMembers: (json['can_manage_members'] as bool?) ?? false,
    );
  }
}

class DrRosterData {
  const DrRosterData({
    required this.classes,
    required this.members,
  });

  final List<ClassModel> classes;
  final List<DrMemberAssignment> members;

  static const int maxCrPerYear = 2;
  static const int maxAcrPerYear = 2;
  static const int maxTnpCoordinators = 3;
  static const int maxSportsSecretaries = 2;
  static const List<int> years = [1, 2, 3, 4];

  List<ClassModel> classesForYear(int year) =>
      classes.where((c) => c.year == year).toList();

  List<DrMemberAssignment> crsForYear(int year) => members
      .where((m) => m.post == 'cr' && m.effectiveYear == year)
      .toList();

  List<DrMemberAssignment> acrsForYear(int year) => members
      .where((m) => m.post == 'acr' && m.effectiveYear == year)
      .toList();

  List<DrMemberAssignment> get tnpCoordinators =>
      members.where((m) => m.post == 'tnp_rep').toList();

  List<DrMemberAssignment> get sportsSecretaries =>
      members.where((m) => m.post == 'sports_secretary').toList();

  int get totalClassRepsAssigned =>
      years.fold<int>(0, (sum, y) => sum + crsForYear(y).length + acrsForYear(y).length);
}

class DrRepository {
  DrRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Resolves the DR/ADR's department scope from role rows and profile/DB.
  Future<DrScopeInfo?> resolveDrScope({
    required ProfileModel? profile,
    required UserRolesState? rolesState,
    bool isDev = false,
  }) async {
    String? deptId;
    String post = 'dr';
    bool canPost = true;
    bool canManage = true;

    if (rolesState != null) {
      for (final r in rolesState.deptCouncilRoles) {
        if (r.isLead) {
          deptId = r.departmentId;
          post = r.post;
          canPost = r.canPost;
          canManage = r.canManageMembers;
          break;
        }
      }
    }

    if (isDev && deptId == null) {
      deptId = profile?.departmentId ?? 'dept-cse';
    }
    if (deptId == null || deptId.isEmpty) {
      return null;
    }

    String? deptCode;
    String? deptName;
    if (profile?.department != null && profile!.department!.id == deptId) {
      deptCode = profile.department!.code;
      deptName = profile.department!.name;
    }

    if (isDev) {
      final matched = devDepartments.where((d) => d.id == deptId).firstOrNull;
      return DrScopeInfo(
        departmentId: deptId,
        departmentCode: deptCode ?? matched?.code ?? 'DEPT',
        departmentName:
            deptName ?? matched?.name ?? 'Department Council',
        post: post,
        canPost: canPost,
        canManageMembers: canManage,
      );
    }

    if (deptCode == null || deptName == null) {
      try {
        final row = await _supabase
            .from('departments')
            .select('id, code, name')
            .eq('id', deptId)
            .maybeSingle();
        if (row != null) {
          deptCode ??= row['code'] as String?;
          deptName ??= row['name'] as String?;
        }
      } catch (_) {}
    }

    return DrScopeInfo(
      departmentId: deptId,
      departmentCode: deptCode ?? 'DEPT',
      departmentName: deptName ?? 'Department Council',
      post: post,
      canPost: canPost,
      canManageMembers: canManage,
    );
  }

  Future<List<ClassModel>> getDepartmentClasses(
    String departmentId, {
    bool isDev = false,
  }) async {
    if (isDev) {
      return devClasses
          .where((c) => c.departmentId == departmentId && c.year <= 4)
          .toList()
        ..sort((a, b) {
          final yrCmp = a.year.compareTo(b.year);
          return yrCmp != 0 ? yrCmp : a.section.compareTo(b.section);
        });
    }

    final res = await _supabase
        .from('classes')
        .select('id, department_id, year, section')
        .eq('department_id', departmentId)
        .order('year')
        .order('section');

    return (res as List<dynamic>)
        .map((e) => ClassModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DrMemberAssignment>> getDeptRosterMembers(
    String departmentId,
  ) async {
    final res = await _supabase
        .from('department_council_members')
        .select(
          'id, department_id, user_id, post, class_id, can_post, can_manage_members, '
          'profiles!department_council_members_user_id_fkey(full_name, roll_no, email, year), '
          'classes(year, section)',
        )
        .eq('department_id', departmentId)
        .order('created_at');

    return (res as List<dynamic>)
        .map((e) => DrMemberAssignment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> assignMember({
    required String departmentId,
    required String userId,
    required String post,
    String? classId,
    bool canPost = true,
    bool canManageMembers = false,
    String? replaceAssignmentId,
  }) async {
    if (replaceAssignmentId != null && replaceAssignmentId.isNotEmpty) {
      await _supabase
          .from('department_council_members')
          .delete()
          .eq('id', replaceAssignmentId);
    }

    await _supabase.from('department_council_members').upsert({
      'department_id': departmentId,
      'user_id': userId,
      'post': post,
      'class_id': classId,
      'can_post': canPost,
      'can_manage_members': canManageMembers,
      'granted_by': _supabase.auth.currentUser?.id,
    }, onConflict: 'department_id,user_id,post');
  }

  Future<void> removeMember(String assignmentId) async {
    await _supabase
        .from('department_council_members')
        .delete()
        .eq('id', assignmentId);
  }

  static const List<Map<String, dynamic>> devSampleDeptRows = [
    // Year 1 (intentionally out of order to prove natural roll sort)
    {
      'id': 'dev-y1-10',
      'full_name': 'Karan Joshi',
      'email': 'bt26cse010@students.vnit.ac.in',
      'roll_no': 'BT26CSE010',
      'year': 1,
      'class_id': 'cls-cse-1a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y1-1',
      'full_name': 'Ananya Patil',
      'email': 'bt26cse001@students.vnit.ac.in',
      'roll_no': 'BT26CSE001',
      'year': 1,
      'class_id': 'cls-cse-1a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y1-2',
      'full_name': 'Rohan Iyer',
      'email': 'bt26cse002@students.vnit.ac.in',
      'roll_no': 'BT26CSE002',
      'year': 1,
      'class_id': 'cls-cse-1b',
      'is_onboarded': false,
      'classes': {'section': 'B'},
    },
    // Year 2
    {
      'id': 'dev-y2-1',
      'full_name': 'Meera Nair',
      'email': 'bt25cse001@students.vnit.ac.in',
      'roll_no': 'BT25CSE001',
      'year': 2,
      'class_id': 'cls-cse-2a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y2-2',
      'full_name': 'Siddharth Rao',
      'email': 'bt25cse004@students.vnit.ac.in',
      'roll_no': 'BT25CSE004',
      'year': 2,
      'class_id': 'cls-cse-2a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    // Year 3
    {
      'id': 'dev-y3-1',
      'full_name': 'Aarav Sharma',
      'email': 'bt24cse001@students.vnit.ac.in',
      'roll_no': 'BT24CSE001',
      'year': 3,
      'class_id': 'cls-cse-3a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y3-2',
      'full_name': 'Bhavna Deshmukh',
      'email': 'bt24cse002@students.vnit.ac.in',
      'roll_no': 'BT24CSE002',
      'year': 3,
      'class_id': 'cls-cse-3b',
      'is_onboarded': true,
      'classes': {'section': 'B'},
    },
    // Year 4
    {
      'id': 'dev-y4-1',
      'full_name': 'Vikram Malhotra',
      'email': 'bt23cse001@students.vnit.ac.in',
      'roll_no': 'BT23CSE001',
      'year': 4,
      'class_id': 'cls-cse-4a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
  ];

  /// Loads every student in [departmentId], grouped by year (1–4) and sorted
  /// naturally by roll number within each year.
  Future<DrDeptStudentsStats> getDepartmentStudentStatistics(
    String departmentId, {
    bool isDev = false,
  }) async {
    if (isDev) {
      return DrDeptStudentsStats.fromRows(devSampleDeptRows);
    }

    final rows = await _supabase
        .from('profiles')
        .select(
          'id, full_name, email, roll_no, year, class_id, is_onboarded, classes(section)',
        )
        .eq('department_id', departmentId);

    return DrDeptStudentsStats.fromRows(
      (rows as List<dynamic>).cast<Map<String, dynamic>>(),
    );
  }
}

class DrDeptStudentsStats {
  const DrDeptStudentsStats({
    required this.totalCount,
    required this.byYear,
    this.otherYearStudents = const [],
  });

  final int totalCount;
  final Map<int, List<CrStudentEntry>> byYear;
  final List<CrStudentEntry> otherYearStudents;

  List<CrStudentEntry> studentsForYear(int year) =>
      byYear[year] ?? const <CrStudentEntry>[];

  factory DrDeptStudentsStats.fromRows(List<Map<String, dynamic>> rows) {
    final grouped = <int, List<CrStudentEntry>>{
      for (final y in DrRosterData.years) y: <CrStudentEntry>[],
    };
    final other = <CrStudentEntry>[];

    for (final row in rows) {
      final entry = CrStudentEntry.fromJson(row);
      final yr = row['year'] as int?;
      if (yr != null && grouped.containsKey(yr)) {
        grouped[yr]!.add(entry);
      } else {
        other.add(entry);
      }
    }

    for (final list in grouped.values) {
      list.sort(CrStudentEntry.sortByRoll);
    }
    other.sort(CrStudentEntry.sortByRoll);

    return DrDeptStudentsStats(
      totalCount: rows.length,
      byYear: grouped,
      otherYearStudents: other,
    );
  }
}
