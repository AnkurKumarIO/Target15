import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../profile/domain/department_model.dart';
import '../../profile/domain/class_model.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.watch(supabaseClientProvider));
});

// ── Lightweight models ────────────────────────────────────────────────────────

class AdminUserRecord {
  const AdminUserRecord({
    required this.id,
    required this.email,
    this.fullName,
    this.rollNo,
    this.departmentCode,
    this.year,
    required this.isOnboarded,
    required this.roles,
    this.createdAt,
  });

  final String        id;
  final String        email;
  final String?       fullName;
  final String?       rollNo;
  final String?       departmentCode;
  final int?          year;
  final bool          isOnboarded;
  /// List of role strings from user_roles table, e.g. ['student', 'council_member']
  final List<String>  roles;
  final DateTime?     createdAt;

  bool get isAdmin          => roles.contains('admin');
  bool get isCouncilMember  => roles.contains('council_member');
  bool get hasElevatedRole  => roles.any((r) => r != 'student');
}

class AdminStats {
  const AdminStats({
    required this.totalStudents,
    required this.onboardedStudents,
    required this.totalDepartments,
    required this.totalClubs,
    required this.totalClasses,
    required this.pendingPosts,
    required this.totalPosts,
  });

  final int totalStudents;
  final int onboardedStudents;
  final int totalDepartments;
  final int totalClubs;
  final int totalClasses;
  final int pendingPosts;
  final int totalPosts;

  double get onboardingRate =>
      totalStudents == 0 ? 0 : (onboardedStudents / totalStudents) * 100;
}

class AppReleaseSummary {
  const AppReleaseSummary({
    required this.id,
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.releaseNotes,
    required this.createdAt,
  });

  final String   id;
  final String   versionName;
  final int      versionCode;
  final String   apkUrl;
  final String   releaseNotes;
  final DateTime createdAt;

  factory AppReleaseSummary.fromJson(Map<String, dynamic> j) {
    return AppReleaseSummary(
      id:           j['id'] as String,
      versionName:  j['version_name'] as String,
      versionCode:  j['version_code'] as int,
      apkUrl:       j['apk_url'] as String,
      releaseNotes: (j['release_notes'] as String?) ?? '',
      createdAt:    DateTime.parse(j['created_at'] as String),
    );
  }
}

// ── Repository ────────────────────────────────────────────────────────────────

class AdminRepository {
  AdminRepository(this._supabase);
  final SupabaseClient _supabase;

  Future<int> sendAnnouncement(String title, String body) async {
    return await _supabase.rpc<int>(
      'send_admin_announcement',
      params: {'p_title': title, 'p_body': body},
    );
  }

  // ─── Stats ────────────────────────────────────────────────────────────────

  Future<AdminStats> getStats() async {
    final results = await Future.wait([
      _supabase.from('profiles').select().count(CountOption.exact),
      _supabase.from('profiles').select().eq('is_onboarded', true).count(CountOption.exact),
      _supabase.from('departments').select().count(CountOption.exact),
      _supabase.from('clubs').select().eq('status', 'active').count(CountOption.exact),
      _supabase.from('classes').select().count(CountOption.exact),
      _supabase.from('posts').select().eq('status', 'pending').count(CountOption.exact),
      _supabase.from('posts').select().count(CountOption.exact),
    ]);

    return AdminStats(
      totalStudents:     (results[0] as PostgrestResponse).count,
      onboardedStudents: (results[1] as PostgrestResponse).count,
      totalDepartments:  (results[2] as PostgrestResponse).count,
      totalClubs:        (results[3] as PostgrestResponse).count,
      totalClasses:      (results[4] as PostgrestResponse).count,
      pendingPosts:      (results[5] as PostgrestResponse).count,
      totalPosts:        (results[6] as PostgrestResponse).count,
    );
  }

  // ─── Users ────────────────────────────────────────────────────────────────

  /// Shared helper to attach `user_roles` to raw `profiles` rows
  /// (including nested `departments(code)`). Batches `inFilter` calls to stay
  /// within PostgREST URL length limits.
  Future<List<AdminUserRecord>> _mapProfilesWithRoles(
    List<dynamic> profiles, {
    List<String> fallbackRoles = const ['student'],
  }) async {
    if (profiles.isEmpty) return [];

    final userIds = profiles.map((p) => p['id'] as String).toList();
    final rolesByUser = <String, List<String>>{};

    const batchSize = 200;
    for (var i = 0; i < userIds.length; i += batchSize) {
      final chunk = userIds.sublist(
        i,
        i + batchSize > userIds.length ? userIds.length : i + batchSize,
      );
      final roles = await _supabase
          .from('user_roles')
          .select('user_id, role')
          .inFilter('user_id', chunk) as List<dynamic>;

      for (final r in roles) {
        final row = r as Map<String, dynamic>;
        rolesByUser
            .putIfAbsent(row['user_id'] as String, () => [])
            .add(row['role'] as String);
      }
    }

    return profiles.map((raw) {
      final p = raw as Map<String, dynamic>;
      final dept = p['departments'] as Map<String, dynamic>?;
      final id = p['id'] as String;
      return AdminUserRecord(
        id:             id,
        email:          (p['email'] as String?) ?? '',
        fullName:       p['full_name'] as String?,
        rollNo:         p['roll_no'] as String?,
        departmentCode: dept?['code'] as String?,
        year:           p['year'] as int?,
        isOnboarded:    (p['is_onboarded'] as bool?) ?? false,
        roles:          rolesByUser[id] ?? fallbackRoles,
        createdAt:      p['created_at'] != null
            ? DateTime.tryParse(p['created_at'] as String)
            : null,
      );
    }).toList();
  }

  /// Search users by name, roll number, or email. Returns up to 30.
  Future<List<AdminUserRecord>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];
    final q = query.trim();

    final profiles = await _supabase
        .from('profiles')
        .select('id, email, full_name, roll_no, year, is_onboarded, created_at, departments(code)')
        .or('full_name.ilike.%$q%,roll_no.ilike.%$q%,email.ilike.%$q%')
        .limit(30) as List<dynamic>;

    return _mapProfilesWithRoles(profiles);
  }

  /// Load all users who currently hold the 'admin' role, including any other
  /// roles they also hold.
  Future<List<AdminUserRecord>> getAdminUsers() async {
    final adminRoles = await _supabase
        .from('user_roles')
        .select('user_id')
        .eq('role', 'admin') as List<dynamic>;

    if (adminRoles.isEmpty) return [];
    final userIds =
        adminRoles.map((r) => r['user_id'] as String).toSet().toList();

    final profiles = await _supabase
        .from('profiles')
        .select(
            'id, email, full_name, roll_no, year, is_onboarded, created_at, departments(code)')
        .inFilter('id', userIds) as List<dynamic>;

    final admins = await _mapProfilesWithRoles(
      profiles,
      fallbackRoles: const ['admin'],
    );
    admins.sort((a, b) => (a.rollNo ?? a.fullName ?? a.email)
        .compareTo(b.rollNo ?? b.fullName ?? b.email));
    return admins;
  }

  /// Load all elevated users (non-student roles).
  Future<List<AdminUserRecord>> getElevatedUsers() async {
    final roles = await _supabase
        .from('user_roles')
        .select('user_id, role')
        .neq('role', 'student') as List<dynamic>;

    if (roles.isEmpty) return [];
    final userIds = roles.map((r) => r['user_id'] as String).toSet().toList();

    final profiles = <dynamic>[];
    const batchSize = 200;
    for (var i = 0; i < userIds.length; i += batchSize) {
      final chunk = userIds.sublist(
        i,
        i + batchSize > userIds.length ? userIds.length : i + batchSize,
      );
      final batch = await _supabase
          .from('profiles')
          .select('id, email, full_name, roll_no, year, is_onboarded, created_at, departments(code)')
          .inFilter('id', chunk) as List<dynamic>;
      profiles.addAll(batch);
    }

    final users = await _mapProfilesWithRoles(profiles);
    users.sort((a, b) => (a.fullName ?? a.rollNo ?? a.email)
        .toLowerCase()
        .compareTo((b.fullName ?? b.rollNo ?? b.email).toLowerCase()));
    return users;
  }

  /// Load all users belonging to [departmentId] and optionally filtered by [year].
  Future<List<AdminUserRecord>> getUsersByBranchAndYear({
    required String departmentId,
    int? year,
  }) async {
    final profiles = <dynamic>[];
    const pageSize = 1000;
    var offset = 0;

    while (true) {
      var query = _supabase
          .from('profiles')
          .select('id, email, full_name, roll_no, year, is_onboarded, created_at, departments(code)')
          .eq('department_id', departmentId);
      if (year != null) {
        query = query.eq('year', year);
      }
      final page = await query
          .order('roll_no', ascending: true)
          .order('full_name', ascending: true)
          .range(offset, offset + pageSize - 1) as List<dynamic>;

      profiles.addAll(page);
      if (page.length < pageSize) break;
      offset += pageSize;
    }

    final users = await _mapProfilesWithRoles(profiles);
    users.sort((a, b) => (a.rollNo ?? a.fullName ?? a.email)
        .toLowerCase()
        .compareTo((b.rollNo ?? b.fullName ?? b.email).toLowerCase()));
    return users;
  }

  /// Remove a specific role from a user (by user_id + role string).
  Future<void> removeUserRole(String userId, String role) async {
    await _supabase
        .from('user_roles')
        .delete()
        .eq('user_id', userId)
        .eq('role', role);
  }

  /// Grant a role to a user (no-op if already assigned, or updates portfolio
  /// if provided for `council_member`).
  Future<void> grantUserRole(
    String userId,
    String role, {
    String? portfolio,
  }) async {
    // Check first to avoid a constraint error — user_roles has no unique
    // constraint on (user_id, role), so upsert onConflict won't work.
    final existing = await _supabase
        .from('user_roles')
        .select('id')
        .eq('user_id', userId)
        .eq('role', role)
        .maybeSingle();
    final trimmedPost = portfolio?.trim();
    if (existing != null) {
      if (role == 'council_member' &&
          trimmedPost != null &&
          trimmedPost.isNotEmpty) {
        await _supabase
            .from('user_roles')
            .update({'portfolio': trimmedPost})
            .eq('id', existing['id'] as String);
      }
      return; // already has this role
    }
    await _supabase.from('user_roles').insert({
      'user_id': userId,
      'role': role,
      if (trimmedPost != null && trimmedPost.isNotEmpty)
        'portfolio': trimmedPost,
    });
  }

  // ─── Structure: Departments ───────────────────────────────────────────────

  Future<List<DepartmentModel>> getDepartments() async {
    final res = await _supabase
        .from('departments')
        .select('id, name, code')
        .order('name') as List;
    return res.map((e) => DepartmentModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createDepartment({
    required String name,
    required String code,
  }) async {
    await _supabase.from('departments').insert({
      'name': name.trim(),
      'code': code.trim().toUpperCase(),
    });
  }

  Future<void> updateDepartment({
    required String id,
    required String name,
    required String code,
  }) async {
    await _supabase.from('departments').update({
      'name': name.trim(),
      'code': code.trim().toUpperCase(),
    }).eq('id', id);
  }

  // ─── Structure: Classes ───────────────────────────────────────────────────

  Future<List<ClassModel>> getClassesForDept(String departmentId) async {
    final res = await _supabase
        .from('classes')
        .select('id, department_id, year, section')
        .eq('department_id', departmentId)
        .order('year')
        .order('section') as List;
    return res.map((e) => ClassModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createClass({
    required String departmentId,
    required int year,
    required String section,
  }) async {
    await _supabase.from('classes').insert({
      'department_id': departmentId,
      'year':          year,
      'section':       section.trim().toUpperCase(),
    });
  }

  Future<void> deleteClass(String classId) async {
    await _supabase.from('classes').delete().eq('id', classId);
  }

  // ─── Settings: App releases ───────────────────────────────────────────────

  Future<List<AppReleaseSummary>> getReleases() async {
    final res = await _supabase
        .from('app_releases')
        .select('id, version_name, version_code, apk_url, release_notes, created_at')
        .order('version_code', ascending: false)
        .limit(10) as List;
    return res.map((e) => AppReleaseSummary.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> publishRelease({
    required String versionName,
    required int    versionCode,
    required String apkUrl,
    required String releaseNotes,
  }) async {
    await _supabase.from('app_releases').insert({
      'version_name':  versionName,
      'version_code':  versionCode,
      'apk_url':       apkUrl,
      'release_notes': releaseNotes,
    });
  }

  Future<void> deleteRelease(String id) async {
    await _supabase.from('app_releases').delete().eq('id', id);
  }
}
