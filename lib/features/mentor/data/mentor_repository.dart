import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../communities/domain/group_post_model.dart';
import '../domain/mentor_models.dart';

final mentorRepositoryProvider = Provider<MentorRepository>((ref) {
  return MentorRepository(ref.watch(supabaseClientProvider));
});

class MentorRepository {
  MentorRepository(this._supabase);
  final SupabaseClient _supabase;

  // ── Student Council: manage Student Mentors ───────────────────────────────

  Future<List<StudentMentorAssignment>> getStudentMentors() async {
    final res = await _supabase
        .from('user_roles')
        .select(
          'id, user_id, created_at, '
          'profiles!user_roles_user_id_fkey('
          'full_name, roll_no, email, year, departments(code)'
          ')',
        )
        .eq('role', 'student_mentor')
        .order('created_at', ascending: true) as List;

    return res.map((r) {
      final profile = r['profiles'] as Map<String, dynamic>? ?? const {};
      final dept = profile['departments'] as Map<String, dynamic>?;
      return StudentMentorAssignment(
        rowId: r['id'] as String,
        userId: r['user_id'] as String,
        fullName: (profile['full_name'] as String?) ?? 'Unknown',
        rollNo: (profile['roll_no'] as String?) ?? '—',
        email: (profile['email'] as String?) ?? '',
        year: profile['year'] as int?,
        departmentCode: dept?['code'] as String?,
      );
    }).toList();
  }

  Future<void> assignStudentMentor(String userId) async {
    final existing = await _supabase
        .from('user_roles')
        .select('id')
        .eq('user_id', userId)
        .eq('role', 'student_mentor')
        .maybeSingle();
    if (existing != null) return;

    await _supabase.from('user_roles').insert({
      'user_id': userId,
      'role': 'student_mentor',
    });
  }

  Future<void> removeStudentMentor(String rowId) async {
    await _supabase.from('user_roles').delete().eq('id', rowId);
  }

  // ── Mentor: manual mentee selection & roster ──────────────────────────────

  Future<List<MenteeAssignment>> getMyMentees(String mentorId) async {
    final res = await _supabase
        .from('mentor_mentees')
        .select(
          'id, mentor_id, mentee_id, created_at, '
          'profiles!mentor_mentees_mentee_id_fkey('
          'full_name, roll_no, email, year, departments(code), classes(year, section)'
          ')',
        )
        .eq('mentor_id', mentorId)
        .order('created_at', ascending: false) as List;

    return res
        .map((e) => MenteeAssignment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MenteeCandidate>> searchStudentsForMentee({
    String query = '',
    int limit = 30,
  }) async {
    final trimmed = query.trim();
    var req = _supabase
        .from('profiles')
        .select(
          'id, full_name, roll_no, email, year, departments(code), classes(year, section)',
        )
        .eq('is_onboarded', true);

    if (trimmed.isNotEmpty) {
      req = req.or(
        'full_name.ilike.%$trimmed%,roll_no.ilike.%$trimmed%,email.ilike.%$trimmed%',
      );
    }

    final res = await req.order('full_name', ascending: true).limit(limit) as List;
    return res
        .map((e) => MenteeCandidate.fromProfileJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MenteeAssignment> addMentee({
    required String mentorId,
    required String menteeId,
  }) async {
    final resp = await _supabase
        .from('mentor_mentees')
        .insert({
          'mentor_id': mentorId,
          'mentee_id': menteeId,
        })
        .select(
          'id, mentor_id, mentee_id, created_at, '
          'profiles!mentor_mentees_mentee_id_fkey('
          'full_name, roll_no, email, year, departments(code), classes(year, section)'
          ')',
        )
        .single();
    return MenteeAssignment.fromJson(resp);
  }

  Future<void> removeMentee(String rowId) async {
    await _supabase.from('mentor_mentees').delete().eq('id', rowId);
  }

  // ── Mentee (Normal student): assigned mentors & mentor posts ──────────────

  Future<List<AssignedMentorInfo>> getMyMentors(String studentId) async {
    final rows = await _supabase
        .from('mentor_mentees')
        .select(
          'mentor_id, created_at, '
          'profiles!mentor_mentees_mentor_id_fkey('
          'full_name, roll_no, email, year, departments(code)'
          ')',
        )
        .eq('mentee_id', studentId)
        .order('created_at', ascending: false) as List;

    if (rows.isEmpty) return const [];

    final mentorIds =
        rows.map((r) => r['mentor_id'] as String).toSet().toList();
    final activeRoles = await _supabase
        .from('user_roles')
        .select('user_id')
        .eq('role', 'student_mentor')
        .inFilter('user_id', mentorIds) as List;
    final activeMentorIds =
        activeRoles.map((r) => r['user_id'] as String).toSet();

    return rows
        .where((r) => activeMentorIds.contains(r['mentor_id'] as String))
        .map((r) => AssignedMentorInfo.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  List<GroupPostModel> _mapUniquePosts(List<Map<String, dynamic>> rows) {
    final seen = <String>{};
    final out = <GroupPostModel>[];
    for (final row in rows) {
      if (row['group_type'] != 'mentor') continue;
      final id = row['id'] as String?;
      if (id != null && !seen.add(id)) continue;
      out.add(GroupPostModel.fromJson(row));
    }
    return out;
  }

  Stream<List<GroupPostModel>> watchMentorPostsForAuthor(String mentorId) =>
      _supabase
          .from('group_posts')
          .stream(primaryKey: ['id'])
          .eq('author_id', mentorId)
          .order('created_at', ascending: false)
          .map(_mapUniquePosts);

  Stream<List<GroupPostModel>> watchMenteeMentorPosts() => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('group_type', 'mentor')
      .order('created_at', ascending: false)
      .map(_mapUniquePosts);
}
