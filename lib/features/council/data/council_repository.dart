import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../communities/domain/club_model.dart';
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

/// Preset Student Council post options in the "Add Member" flow.
enum ScPostOption {
  generalSecretaryMale('General Secretary (Male)'),
  generalSecretaryFemale('General Secretary (Female)'),
  academicAffairsSecretary('Academic Affairs Secretary'),
  culturalSecretary('Cultural Secretary'),
  sportsSecretary('Sports Secretary'),
  technicalSecretary('Technical Secretary'),
  treasurer('Treasurer'),
  jointSecretary('Joint Secretary'),
  others('Others');

  const ScPostOption(this.label);
  final String label;

  static ScPostOption? fromLabel(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    for (final opt in ScPostOption.values) {
      if (opt != ScPostOption.others &&
          opt.label.toLowerCase() == trimmed.toLowerCase()) {
        return opt;
      }
    }
    return ScPostOption.others;
  }
}

/// Resolves a custom or preset Student Council post label case-insensitively
/// against built-in options and [existingPosts] so spelling/casing variants map
/// to the same post name.
String resolveScPostLabel(
  String rawInput, {
  Iterable<String> existingPosts = const [],
}) {
  final collapsed = rawInput.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (collapsed.isEmpty) return '';
  final lower = collapsed.toLowerCase();

  for (final opt in ScPostOption.values) {
    if (opt != ScPostOption.others && opt.label.toLowerCase() == lower) {
      return opt.label;
    }
  }
  for (final existing in existingPosts) {
    final normalizedExisting =
        existing.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalizedExisting.isNotEmpty &&
        normalizedExisting.toLowerCase() == lower) {
      return normalizedExisting;
    }
  }
  return collapsed;
}

class ScMemberAssignment {
  const ScMemberAssignment({
    required this.rowId,
    required this.userId,
    required this.fullName,
    required this.rollNo,
    required this.email,
    this.year,
    this.departmentCode,
    this.portfolio,
    this.photoUrl,
  });

  final String rowId;
  final String userId;
  final String fullName;
  final String rollNo;
  final String email;
  final int? year;
  final String? departmentCode;
  /// Compulsory Student Council post — e.g. "General Secretary (Male)".
  final String? portfolio;
  /// Public URL (or dev data URI) of the SC member's profile picture.
  final String? photoUrl;

  bool get hasPhoto => photoUrl != null && photoUrl!.trim().isNotEmpty;
}

/// Canonical hierarchy rank for Student Council posts (lower = higher rank).
int scPostHierarchyRank(String? post) {
  final key = post?.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase() ?? '';
  if (key.isEmpty) return 100;
  if (key == 'general secretary (male)' || key == 'president') return 0;
  if (key == 'general secretary (female)') return 1;
  if (key.startsWith('general secretary')) return 2;
  if (key == 'joint secretary') return 3;
  if (key == 'treasurer') return 4;
  if (key == 'academic affairs secretary') return 5;
  if (key == 'cultural secretary') return 6;
  if (key == 'sports secretary') return 7;
  if (key == 'technical secretary') return 8;
  return 50; // Custom "Others" posts
}

/// True for top-level Student Council leadership posts (General Secretaries).
bool isHeadTierScPost(String? post) => scPostHierarchyRank(post) <= 2;

/// Orders Student Council members from top leadership down through executive
/// secretaries, custom posts (alphabetical), and unassigned fallback rows.
int compareScMembersByHierarchy(
  ScMemberAssignment a,
  ScMemberAssignment b,
) {
  final rankA = scPostHierarchyRank(a.portfolio);
  final rankB = scPostHierarchyRank(b.portfolio);
  if (rankA != rankB) return rankA.compareTo(rankB);

  final postA = (a.portfolio ?? '').trim().toLowerCase();
  final postB = (b.portfolio ?? '').trim().toLowerCase();
  final postCmp = postA.compareTo(postB);
  if (postCmp != 0) return postCmp;

  return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
}

class ClubHeadAssignment {
  const ClubHeadAssignment({
    required this.clubMemberId,
    required this.clubId,
    required this.clubName,
    this.category = 'Others',
    this.logoUrl,
    this.headUserId,
    this.headName,
    this.headRollNo,
  });

  final String clubMemberId;
  final String clubId;
  final String clubName;
  final String category;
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
        .select('id, department_id, user_id, post, profiles!department_council_members_user_id_fkey(full_name, roll_no, email)')
        .eq('department_id', departmentId)
        .inFilter('post', ['dr', 'adr'])
        .order('created_at', ascending: true);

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
    String? replacingAssignmentId,
  }) async {
    final inserted = await _supabase
        .from('department_council_members')
        .upsert({
          'department_id':      departmentId,
          'user_id':            userId,
          'post':               post,
          'can_post':           true,
          'can_manage_members': true,
          'granted_by':         _supabase.auth.currentUser?.id,
        }, onConflict: 'department_id,user_id,post')
        .select('id')
        .maybeSingle();

    final newId = inserted?['id'] as String?;
    if (replacingAssignmentId != null &&
        replacingAssignmentId.isNotEmpty &&
        replacingAssignmentId != newId) {
      await removeDeptLead(replacingAssignmentId);
    }
  }

  Future<void> removeDeptLead(String assignmentId) async {
    await _supabase
        .from('department_council_members')
        .delete()
        .eq('id', assignmentId);
  }

  /// Returns every council member for a department — all posts, not just DR/ADR.
  Future<List<DeptCouncilAssignment>> getAllDeptMembers(String departmentId) async {
    final res = await _supabase
        .from('department_council_members')
        .select('id, department_id, user_id, post, profiles!department_council_members_user_id_fkey(full_name, roll_no, email)')
        .eq('department_id', departmentId)
        .order('post');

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

  // ─── Clubs ────────────────────────────────────────────────────────────────────

  Future<List<ClubHeadAssignment>> getClubsWithHeads() async {
    // Get all active clubs
    final clubs = await _supabase
        .from('clubs')
        .select('id, name, logo_url, category')
        .eq('status', 'active')
        .order('name') as List;

    // Get all club heads
    final heads = await _supabase
        .from('club_members')
        .select('id, club_id, user_id, profiles!club_members_user_id_fkey(full_name, roll_no)')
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
        category: c['category'] as String? ?? 'Others',
        logoUrl:      c['logo_url'] as String?,
        headUserId:   head?['user_id'] as String?,
        headName:     profile?['full_name'] as String?,
        headRollNo:   profile?['roll_no'] as String?,
      );
    }).toList()
      ..sort((a, b) => ClubModel.compareNames(a.clubName, b.clubName));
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
        .select(
          'id, user_id, portfolio, photo_url, created_at, '
          'profiles!user_roles_user_id_fkey('
          'full_name, roll_no, email, department_id, year, departments(code)'
          ')',
        )
        .eq('role', 'council_member')
        .order('created_at', ascending: true) as List;

    return res.map((r) {
      final profile = r['profiles'] as Map<String, dynamic>? ?? {};
      final dept = profile['departments'] as Map<String, dynamic>?;
      return ScMemberAssignment(
        rowId:          r['id'] as String,
        userId:         r['user_id'] as String,
        fullName:       (profile['full_name'] as String?) ?? 'Unknown',
        rollNo:         (profile['roll_no']   as String?) ?? '—',
        email:          (profile['email']     as String?) ?? '',
        year:           profile['year'] as int?,
        departmentCode: dept?['code'] as String?,
        portfolio:      r['portfolio'] as String?,
        photoUrl:       r['photo_url'] as String?,
      );
    }).toList();
  }

  /// Assigns a student as a Student Council member with a compulsory [post].
  Future<void> assignScMember({
    required String userId,
    required String post,
  }) async {
    final resolvedPost = post.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (resolvedPost.isEmpty) {
      throw ArgumentError('Post is required when appointing a Council member.');
    }

    final existing = await _supabase
        .from('user_roles')
        .select('id')
        .eq('user_id', userId)
        .eq('role', 'council_member')
        .maybeSingle();
    if (existing != null) {
      await _supabase
          .from('user_roles')
          .update({'portfolio': resolvedPost})
          .eq('id', existing['id'] as String);
      return;
    }

    await _supabase.from('user_roles').insert({
      'user_id':   userId,
      'role':      'council_member',
      'portfolio': resolvedPost,
    });
  }

  /// Removes a Student Council member by their user_roles row id.
  Future<void> removeScMember(String rowId) async {
    await _supabase.from('user_roles').delete().eq('id', rowId);
  }

  /// Updates the compulsory Post label for a Student Council member.
  Future<void> updateScMemberPortfolio(String rowId, String portfolio) async {
    final trimmed = portfolio.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) {
      throw ArgumentError('Post cannot be empty.');
    }
    await _supabase
        .from('user_roles')
        .update({'portfolio': trimmed})
        .eq('id', rowId);
  }

  /// Saves the Student Council profile picture URL for [userId].
  Future<void> updateScMemberPhoto({
    required String userId,
    required String photoUrl,
  }) async {
    final trimmed = photoUrl.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Photo URL cannot be empty.');
    }
    await _supabase
        .from('user_roles')
        .update({'photo_url': trimmed})
        .eq('user_id', userId)
        .eq('role', 'council_member');
  }

  // ─── Club management ──────────────────────────────────────────────────────

  Future<void> setClubCategory(String id, String category) async {
    await _supabase
        .from('clubs')
        .update({'category': category})
        .eq('id', id)
        .select('id')
        .single();
  }

  Future<void> createClub(
      {required String name, String? description, String category = 'Others'}) async {
    await _supabase.from('clubs').insert({
      'category': category,
      'name':        name,
      'description': description,
      'status':      'active',
    });
  }

  /// Deactivates a club (sets status = 'inactive').
  Future<void> deactivateClub(String clubId) async {
    await _supabase
        .from('clubs')
        .update({'status': 'inactive'})
        .eq('id', clubId);
  }

  // ─── User search ──────────────────────────────────────────────────────────────

  /// Search profiles by name or roll number.
  /// Returns up to 20 results, each enriched with their current dept council
  /// posts and club roles so the search UI can show existing assignments.
  Future<List<ProfileModel>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];
    final q = query.trim();
    final res = await _supabase
        .from('profiles')
        .select('id, email, full_name, roll_no, department_id, year, class_id, is_onboarded')
        .or('full_name.ilike.%$q%,roll_no.ilike.%$q%')
        .limit(20) as List;

    if (res.isEmpty) return [];
    return res
        .map((e) => ProfileModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Returns a human-readable list of existing posts for a user,
  /// e.g. ['DR – CSE', 'Head – Club A'].
  /// Used by the search delegate to warn before double-assigning.
  Future<List<String>> getUserExistingPosts(String userId) async {
    final posts = <String>[];

    // Dept council posts
    final deptRows = await _supabase
        .from('department_council_members')
        .select('post, departments(code)')
        .eq('user_id', userId) as List;

    for (final r in deptRows) {
      final post    = r['post'] as String? ?? '';
      final dept    = (r['departments'] as Map<String, dynamic>?)?['code'] ?? '';
      final label   = _postDisplayLabel(post);
      posts.add('$label – $dept');
    }

    // Institute roles (SC, admin — not plain student)
    final roleRows = await _supabase
        .from('user_roles')
        .select('role')
        .eq('user_id', userId)
        .neq('role', 'student') as List;

    for (final r in roleRows) {
      final role = r['role'] as String? ?? '';
      if (role == 'council_member') posts.add('Student Council');
      if (role == 'student_mentor') posts.add('Student Mentor');
      if (role == 'admin')          posts.add('Admin');
    }

    // Club roles
    final clubRows = await _supabase
        .from('club_members')
        .select('role, clubs(name)')
        .eq('user_id', userId) as List;

    for (final r in clubRows) {
      final role      = r['role'] as String? ?? '';
      final clubName  = (r['clubs'] as Map<String, dynamic>?)?['name'] ?? 'Club';
      if (role == 'head')        posts.add('Head – $clubName');
      if (role == 'core_member') posts.add('Core – $clubName');
    }

    return posts;
  }

  String _postDisplayLabel(String post) {
    switch (post) {
      case 'dr':               return 'DR';
      case 'adr':              return 'ADR';
      case 'cr':               return 'CR';
      case 'acr':              return 'ACR';
      case 'tnp_rep':          return 'TNP Rep';
      case 'sports_secretary': return 'Sports Sec';
      default:
        return post
            .split('_')
            .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
    }
  }

  /// Returns clubs where this user is already the head.
  Future<List<String>> getUserClubHeadships(String userId) async {
    final rows = await _supabase
        .from('club_members')
        .select('clubs(name)')
        .eq('user_id', userId)
        .eq('role', 'head') as List;
    return rows
        .map((r) =>
            (r['clubs'] as Map<String, dynamic>?)?['name'] as String? ?? 'Club')
        .toList();
  }
}
