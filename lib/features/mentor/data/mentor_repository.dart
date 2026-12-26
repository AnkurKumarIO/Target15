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

  Future<List<MentorName>> getStudentMentors() async {
    final rows = await _supabase.rpc<List<dynamic>>('mentor_directory');
    return [
      for (final row in rows)
        (
          department: row['department'] as String,
          name: row['name'] as String? ?? 'Unnamed mentor'
        )
    ];
  }

  Future<Map<String, dynamic>?> departmentMentorship(
    String department, {
    String action = 'view',
    int? year,
    String? target,
    String? student,
  }) async {
    return await _supabase.rpc('department_mentorship', params: {
      'p_department': department,
      'p_action': action,
      'p_year': year,
      'p_target': target,
      'p_student': student,
    });
  }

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

  Stream<List<GroupPostModel>> watchCommonPosts(int year) => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('mentor_year', year)
      .order('created_at', ascending: false)
      .map((rows) => rows
          .where((row) =>
              row['group_type'] == 'mentor_year' &&
              row['mentor_year'] == year &&
              row['is_approved'] == true)
          .map(GroupPostModel.fromJson)
          .toList());

  Stream<List<GroupPostModel>> watchMenteeMentorPosts() => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('group_type', 'mentor')
      .order('created_at', ascending: false)
      .map(_mapUniquePosts);
}
