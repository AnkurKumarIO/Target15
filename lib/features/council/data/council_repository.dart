import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../profile/domain/profile_model.dart';
import '../../profile/domain/department_model.dart';

final councilRepositoryProvider = Provider<CouncilRepository>((ref) {
  return CouncilRepository(ref.watch(supabaseClientProvider));
});

// ── Lightweight models used only inside the council dashboard ─────────────────

class DeptCouncilAssignment {
  const DeptCouncilAssignment({
    required this.id,
    required this.departmentId,
    required this.userId,
    required this.post,
    required this.fullName,
    required this.rollNo,
    required this.email,
  });

  final String id;
  final String departmentId;
  final String userId;
  final String post; // 'dr' or 'adr'
  final String fullName;
  final String rollNo;
  final String email;
}

class ScMemberAssignment {
  const ScMemberAssignment({
    required this.rowId,
    required this.userId,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.year,
  });

  final String rowId;
  final String userId;
  final String fullName;
  final String rollNo;
  final String email;
  final int? year;
}

class ClubHeadAssignment {
  const ClubHeadAssignment({
    required this.clubMemberId,
    required this.clubId,
    required this.clubName,
    this.logoUrl,
    this.headUserId,
    this.headName,
    this.headRollNo,
  });

  final String clubMemberId;
  final String clubId;
  final String clubName;
  final String? logoUrl;
  final String? headUserId;
  final String? headName;
  final String? headRollNo;

  bool get hasHead => headUserId != null;
}

// ── Repository ────────────────────────────────────────────────────────────────

class CouncilRepository {
  CouncilRepository(this._supabase);
  final SupabaseClient _supabase;

  // ─── Stats ──────────────────────────────────────────────────────────────────

  /// Returns [totalStudents, pendingApprovals, deptsMissingLeads, clubsMissingHead].
  Future<Map<String, int>> getOverviewStats() async {
    final results = await Future.wait([
      _supabase.from('profiles').select().count(CountOption.exact),
      _supabase.from('posts').select().eq('status', 'pending').count(CountOption.exact),
      _supabase.from('departments').select().count(CountOption.exact),
      _supabase.from('clubs').select().eq('status', 'active').count(CountOption.exact),
    ]);

    final totalStudents = (results[0] as PostgrestResponse).count;
    final pendingPosts   = (results[1] as PostgrestResponse).count;
    final totalDepts     = (results[2] as PostgrestResponse).count;
    final totalClubs     = (results[3] as PostgrestResponse).count;

    // Departments that have at least one DR
    final deptsWithDr = await _supabase
        .from('department_council_members')
        .select('department_id')
        .eq('post', 'dr');
    final coveredDepts = (deptsWithDr as List).map((r) => r['department_id']).toSet().length;

    // Clubs that have at least one head
    final clubsWithHead = await _supabase
        .from('club_members')
        .select('club_id')
        .eq('role', 'head');
    final coveredClubs = (clubsWithHead as List).map((r) => r['club_id']).toSet().length;

    return {
      'totalStudents':    totalStudents,
      'pendingApprovals': pendingPosts,
      'deptsMissingDr':   (totalDepts - coveredDepts).clamp(0, totalDepts),
      'clubsMissingHead': (totalClubs - coveredClubs).clamp(0, totalClubs),
    };
  }

  // ─── Departments ─────────────────────────────────────────────────────────────

  Future<List<DepartmentModel>> getDepartments() async {
    final res = await _supabase
        .from('departments')
        .select('id, name, code')
        .order('name');
    return (res as List).map((e) => DepartmentModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Returns all DR/ADR assignments for a given department.
  Future<List<DeptCouncilAssignment>> getDeptLeads(String departmentId) async {
    final res = await _supabase
        .from('department_council_members')
        .select('id, department_id, user_id, post, profiles(full_name, roll_no, email)')
        .eq('department_id', departmentId)
        .inFilter('post', ['dr', 'adr']);

    return (res as List).map((r) {
      final profile = r['profiles'] as Map<String, dynamic>? ?? {};
      return DeptCouncilAssignment(
        id:           r['id'] as String,
        departmentId: r['department_id'] as String,
        userId:       r['user_id'] as String,
        post:         r['post'] as String,
        fullName:     (profile['full_name'] as String?) ?? 'Unknown',
        rollNo:       (profile['roll_no']   as String?) ?? '—',
        email:        (profile['email']     as String?) ?? '',
      );
    }).toList();
  }

  Future<void> assignDeptLead({
    required String departmentId,
    required String userId,
    required String post, // 'dr' or 'adr'
  }) async {
    await _supabase.from('department_council_members').upsert({
      'department_id':    departmentId,
      'user_id':          userId,
      'post':             post,
      'can_post':         true,
      'can_manage_members': true,
      'granted_by':       _supabase.auth.currentUser?.id,
    }, onConflict: 'department_id,user_id,post');
  }

  Future<void> removeDeptLead(String assignmentId) async {
    await _supabase
        .from('department_council_members')
        .delete()
        .eq('id', assignmentId);
  }

  // ─── Clubs ────────────────────────────────────────────────────────────────────

  Future<List<ClubHeadAssignment>> getClubsWithHeads() async {
    // Get all active clubs
    final clubs = await _supabase
        .from('clubs')
        .select('id, name, logo_url')
        .eq('status', 'active')
        .order('name') as List;

    // Get all club heads
    final heads = await _supabase
        .from('club_members')
        .select('id, club_id, user_id, profiles(full_name, roll_no)')
        .eq('role', 'head') as List;

    final headsByClub = <String, dynamic>{};
    for (final h in heads) {
      headsByClub[h['club_id'] as String] = h;
    }

    return clubs.map((c) {
      final clubId = c['id'] as String;
      final head = headsByClub[clubId];
      final profile = head?['profiles'] as Map<String, dynamic>?;
      return ClubHeadAssignment(
        clubMemberId: head?['id'] as String? ?? '',
        clubId:       clubId,
        clubName:     c['name'] as String,
        logoUrl:      c['logo_url'] as String?,
        headUserId:   head?['user_id'] as String?,
        headName:     profile?['full_name'] as String?,
        headRollNo:   profile?['roll_no'] as String?,
      );
    }).toList();
  }

  Future<void> assignClubHead({
    required String clubId,
    required String userId,
  }) async {
    // Remove any existing head first
    await _supabase
        .from('club_members')
        .delete()
        .eq('club_id', clubId)
        .eq('role', 'head');

    // Insert the new head
    await _supabase.from('club_members').upsert({
      'club_id':            clubId,
      'user_id':            userId,
      'role':               'head',
      'can_post':           true,
      'can_manage_members': true,
      'granted_by':         _supabase.auth.currentUser?.id,
    }, onConflict: 'club_id,user_id');
  }

  Future<void> removeClubHead(String clubMemberId) async {
    await _supabase.from('club_members').delete().eq('id', clubMemberId);
  }

  // ─── SC Member management ─────────────────────────────────────────────────

  /// Returns all current Student Council members with their profile info.
  Future<List<ScMemberAssignment>> getScMembers() async {
    final res = await _supabase
        .from('user_roles')
        .select('id, user_id, profiles(full_name, roll_no, email, department_id, year)')
        .eq('role', 'council_member') as List;

    return res.map((r) {
      final profile = r['profiles'] as Map<String, dynamic>? ?? {};
      return ScMemberAssignment(
        rowId:    r['id'] as String,
        userId:   r['user_id'] as String,
        fullName: (profile['full_name'] as String?) ?? 'Unknown',
        rollNo:   (profile['roll_no']   as String?) ?? '—',
        email:    (profile['email']     as String?) ?? '',
        year:     profile['year'] as int?,
      );
    }).toList();
  }

  /// Assigns a student as a Student Council member.
  Future<void> assignScMember(String userId) async {
    await _supabase.from('user_roles').upsert(
      {
        'user_id': userId,
        'role':    'council_member',
      },
      onConflict: 'user_id,role',
    );
  }

  /// Removes a Student Council member by their user_roles row id.
  Future<void> removeScMember(String rowId) async {
    await _supabase.from('user_roles').delete().eq('id', rowId);
  }

  // ─── User search ──────────────────────────────────────────────────────────────

  /// Search profiles by full_name or roll_no. Returns up to 20 results.
  Future<List<ProfileModel>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];
    final q = query.trim();
    final res = await _supabase
        .from('profiles')
        .select('id, email, full_name, roll_no, department_id, year, class_id, is_onboarded')
        .or('full_name.ilike.%$q%,roll_no.ilike.%$q%')
        .limit(20);
    return (res as List)
        .map((e) => ProfileModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
