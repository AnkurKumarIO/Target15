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
    this.canPostDeptNotices = false,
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
  final bool canPostDeptNotices;
  final bool canManageMembers;

  /// Prefers explicit class year, falling back to the student's profile year.
  int? get effectiveYear => classYear ?? profileYear;

  DrMemberAssignment copyWith({
    bool? canPost,
    bool? canPostDeptNotices,
    bool? canManageMembers,
  }) {
    return DrMemberAssignment(
      id: id,
      departmentId: departmentId,
      userId: userId,
      post: post,
      fullName: fullName,
      rollNo: rollNo,
      email: email,
      classId: classId,
      classYear: classYear,
      classSection: classSection,
      profileYear: profileYear,
      canPost: canPost ?? this.canPost,
      canPostDeptNotices: canPostDeptNotices ?? this.canPostDeptNotices,
      canManageMembers: canManageMembers ?? this.canManageMembers,
    );
  }

  factory DrMemberAssignment.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>? ?? {};
    final classMap = json['classes'] as Map<String, dynamic>?;
    final rawName = (profile['full_name'] as String?)?.trim();
    final email = (profile['email'] as String?)?.trim() ?? '';
    final postVal = json['post'] as String;
    final normalizedPost = postVal.trim().toLowerCase();
    return DrMemberAssignment(
      id: json['id'] as String,
      departmentId: json['department_id'] as String,
      userId: json['user_id'] as String,
      post: postVal,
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
      canPostDeptNotices: (json['can_post_dept_notices'] as bool?) ??
          (normalizedPost == 'dr' || normalizedPost == 'adr'),
      canManageMembers: (json['can_manage_members'] as bool?) ?? false,
    );
  }
}

/// Normalizes a department council post name into a canonical case-insensitive
/// key (e.g. `"Cultural Secretary"` and `"cultural secretary"` both become
/// `'cultural_secretary'`). Well-known posts map to their standard DB slugs.
String canonicalDeptPostKey(String rawPost) {
  final cleaned = rawPost
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_]+'), '_');
  if (cleaned.isEmpty) return '';

  switch (cleaned) {
    case 'dr':
    case 'department_representative':
    case 'dept_rep':
      return 'dr';
    case 'adr':
    case 'additional_department_representative':
    case 'additional_dept_rep':
      return 'adr';
    case 'cr':
    case 'class_rep':
    case 'class_representative':
      return 'cr';
    case 'acr':
    case 'assistant_class_rep':
    case 'assistant_class_representative':
      return 'acr';
    case 'tnp':
    case 'tnp_rep':
    case 'tnp_secretary':
    case 'tnp_secratary':
    case 'tnp_coordinator':
    case 'tnp_representative':
      return 'tnp_rep';
    case 'sports':
    case 'sports_sec':
    case 'sports_secretary':
      return 'sports_secretary';
    case 'tech_sec':
    case 'tech_secretary':
    case 'technical_sec':
    case 'technical_secretary':
    case 'technical_secratary':
      return 'technical_secretary';
    default:
      return cleaned;
  }
}

/// Resolves a custom post input to a canonical post key, reusing any existing
/// matching key in [existingPosts] case-insensitively.
String resolveCustomDeptPostKey(
  String rawPost, {
  Iterable<String> existingPosts = const [],
}) {
  final canonical = canonicalDeptPostKey(rawPost);
  if (canonical.isEmpty) return '';
  for (final existing in existingPosts) {
    if (canonicalDeptPostKey(existing) == canonical) {
      return existing;
    }
  }
  return canonical;
}

/// Formats any department council post slug or custom name for display.
String formatDeptPostLabel(String post) {
  switch (canonicalDeptPostKey(post)) {
    case 'dr':
      return 'DR';
    case 'adr':
      return 'ADR';
    case 'cr':
      return 'CR';
    case 'acr':
      return 'ACR';
    case 'tnp_rep':
      return 'TnP Secretary';
    case 'sports_secretary':
      return 'Sports Secretary';
    case 'technical_secretary':
      return 'Technical Secretary';
    default:
      return post
          .trim()
          .split(RegExp(r'[\s_]+'))
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
          .join(' ');
  }
}

class DrCustomPostGroup {
  const DrCustomPostGroup({
    required this.postKey,
    required this.displayLabel,
    required this.members,
  });

  final String postKey;
  final String displayLabel;
  final List<DrMemberAssignment> members;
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

  static const Set<String> _builtInPostKeys = {
    'dr',
    'adr',
    'cr',
    'acr',
    'tnp_rep',
    'sports_secretary',
    'technical_secretary',
  };

  List<ClassModel> classesForYear(int year) =>
      classes.where((c) => c.year == year).toList();

  List<DrMemberAssignment> crsForYear(int year) => members
      .where(
        (m) => canonicalDeptPostKey(m.post) == 'cr' && m.effectiveYear == year,
      )
      .toList();

  List<DrMemberAssignment> acrsForYear(int year) => members
      .where(
        (m) => canonicalDeptPostKey(m.post) == 'acr' && m.effectiveYear == year,
      )
      .toList();

  List<DrMemberAssignment> membersForPost(String postKey) {
    final canonical = canonicalDeptPostKey(postKey);
    return members
        .where((m) => canonicalDeptPostKey(m.post) == canonical)
        .toList();
  }

  List<DrMemberAssignment> get adrs => membersForPost('adr');

  List<DrMemberAssignment> get tnpCoordinators => membersForPost('tnp_rep');

  List<DrMemberAssignment> get sportsSecretaries =>
      membersForPost('sports_secretary');

  List<DrMemberAssignment> get technicalSecretaries =>
      membersForPost('technical_secretary');

  List<DrCustomPostGroup> get customPostGroups {
    final grouped = <String, List<DrMemberAssignment>>{};
    for (final m in members) {
      final key = canonicalDeptPostKey(m.post);
      if (_builtInPostKeys.contains(key) || key.isEmpty) continue;
      grouped.putIfAbsent(key, () => <DrMemberAssignment>[]).add(m);
    }

    final result = grouped.entries.map((entry) {
      return DrCustomPostGroup(
        postKey: entry.key,
        displayLabel: formatDeptPostLabel(entry.value.first.post),
        members: entry.value,
      );
    }).toList();

    result.sort(
      (a, b) => a.displayLabel
          .toLowerCase()
          .compareTo(b.displayLabel.toLowerCase()),
    );
    return result;
  }

  int get totalClassRepsAssigned =>
      members.where((m) {
        final key = canonicalDeptPostKey(m.post);
        return key == 'cr' || key == 'acr';
      }).length;
}

class DrRepository {
  DrRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Resolves the DR/ADR's department scope from role rows and profile/DB.
  Future<List<DrScopeInfo>> resolveAllDrScopes({
    required ProfileModel? profile,
    required UserRolesState? rolesState,
    bool isDev = false,
  }) async {
    final leadRoles = <String, dynamic>{};
    if (rolesState != null) {
      for (final r in rolesState.deptCouncilRoles) {
        if (r.isLead && r.departmentId.isNotEmpty) {
          leadRoles.putIfAbsent(r.departmentId, () => r);
        }
      }
    }

    if (isDev && leadRoles.isEmpty) {
      final fallbackDeptId = profile?.departmentId ?? 'dept-cse';
      if (fallbackDeptId.isNotEmpty) {
        final matched =
            devDepartments.where((d) => d.id == fallbackDeptId).firstOrNull;
        return [
          DrScopeInfo(
            departmentId: fallbackDeptId,
            departmentCode: profile?.department?.id == fallbackDeptId
                ? profile!.department!.code
                : (matched?.code ?? 'DEPT'),
            departmentName: profile?.department?.id == fallbackDeptId
                ? profile!.department!.name
                : (matched?.name ?? 'Department Council'),
            post: 'dr',
            canPost: true,
            canManageMembers: true,
          ),
        ];
      }
      return const [];
    }

    if (leadRoles.isEmpty) return const [];

    final missingDeptIds = <String>[];
    final deptInfoById = <String, ({String code, String name})>{};

    if (profile?.department != null) {
      deptInfoById[profile!.department!.id] = (
        code: profile.department!.code,
        name: profile.department!.name,
      );
    }

    for (final deptId in leadRoles.keys) {
      if (deptInfoById.containsKey(deptId)) continue;
      if (isDev) {
        final matched = devDepartments.where((d) => d.id == deptId).firstOrNull;
        if (matched != null) {
          deptInfoById[deptId] = (code: matched.code, name: matched.name);
        }
      } else {
        missingDeptIds.add(deptId);
      }
    }

    if (missingDeptIds.isNotEmpty) {
      try {
        final rows = await _supabase
            .from('departments')
            .select('id, code, name')
            .inFilter('id', missingDeptIds);
        for (final row in (rows as List)) {
          final id = row['id'] as String?;
          if (id == null) continue;
          deptInfoById[id] = (
            code: (row['code'] as String?) ?? 'DEPT',
            name: (row['name'] as String?) ?? 'Department Council',
          );
        }
      } catch (_) {}
    }

    return [
      for (final entry in leadRoles.entries)
        DrScopeInfo(
          departmentId: entry.key,
          departmentCode: deptInfoById[entry.key]?.code ?? 'DEPT',
          departmentName:
              deptInfoById[entry.key]?.name ?? 'Department Council',
          post: entry.value.post as String,
          canPost: entry.value.canPost as bool,
          canManageMembers: entry.value.canManageMembers as bool,
        ),
    ];
  }

  Future<DrScopeInfo?> resolveDrScope({
    required ProfileModel? profile,
    required UserRolesState? rolesState,
    bool isDev = false,
    String? selectedDepartmentId,
  }) async {
    final scopes = await resolveAllDrScopes(
      profile: profile,
      rolesState: rolesState,
      isDev: isDev,
    );
    if (scopes.isEmpty) return null;
    if (selectedDepartmentId != null) {
      final selected =
          scopes.where((s) => s.departmentId == selectedDepartmentId).firstOrNull;
      if (selected != null) return selected;
    }
    return scopes.first;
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
          'id, department_id, user_id, post, class_id, can_post, can_post_dept_notices, can_manage_members, '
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
    bool canPostDeptNotices = false,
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
      'can_post_dept_notices': canPostDeptNotices,
      'can_manage_members': canManageMembers,
      'granted_by': _supabase.auth.currentUser?.id,
    }, onConflict: 'department_id,user_id,post');
  }

  Future<void> updateMembersDeptNoticePermission({
    required List<String> memberIds,
    required bool canPostDeptNotices,
  }) async {
    if (memberIds.isEmpty) return;
    await _supabase
        .from('department_council_members')
        .update({'can_post_dept_notices': canPostDeptNotices})
        .inFilter('id', memberIds);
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
      'full_name': 'Student 10',
      'email': 'bt26cse010@students.vnit.ac.in',
      'roll_no': 'BT26CSE010',
      'year': 1,
      'class_id': 'cls-cse-1a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y1-1',
      'full_name': 'Student 11',
      'email': 'bt26cse001@students.vnit.ac.in',
      'roll_no': 'BT26CSE001',
      'year': 1,
      'class_id': 'cls-cse-1a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y1-2',
      'full_name': 'Student 12',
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
      'full_name': 'Student 13',
      'email': 'bt25cse001@students.vnit.ac.in',
      'roll_no': 'BT25CSE001',
      'year': 2,
      'class_id': 'cls-cse-2a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y2-2',
      'full_name': 'Student 14',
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
      'full_name': 'Student 05',
      'email': 'bt24cse001@students.vnit.ac.in',
      'roll_no': 'BT24CSE001',
      'year': 3,
      'class_id': 'cls-cse-3a',
      'is_onboarded': true,
      'classes': {'section': 'A'},
    },
    {
      'id': 'dev-y3-2',
      'full_name': 'Student 06',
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
      'full_name': 'Student 15',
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

  List<CrStudentEntry> get allStudents => [
        for (final y in DrRosterData.years) ...studentsForYear(y),
        ...otherYearStudents,
      ];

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
