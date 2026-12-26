import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../domain/class_model.dart';
import '../domain/department_model.dart';
import '../domain/profile_model.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return ProfileRepository(supabase);
});

class ProfileRepository {
  ProfileRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Fetch user profile by ID with related department and class details
  Future<ProfileModel?> getProfile(String userId) async {
    final response = await _supabase
        .from('profiles')
        .select('*, departments(*), classes(*)')
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    return ProfileModel.fromJson(response);
  }

  /// Ensures a profile row exists for [userId], creating it if missing.
  Future<ProfileModel?> ensureProfile({
    required String userId,
    required String email,
  }) async {
    final existing = await getProfile(userId);
    if (existing != null) return existing;

    await _supabase.from('profiles').upsert(
      {
        'id': userId,
        'email': email,
        'is_onboarded': false,
      },
      onConflict: 'id',
      ignoreDuplicates: true,
    );
    return getProfile(userId);
  }

  /// Update current user profile (upserts so accounts without a prior row still save).
  Future<ProfileModel> updateProfile(ProfileModel profile) async {
    final payload = {
      ...profile.toUpdateJson(),
      'id': profile.id,
      'email': profile.email,
    };
    final response = await _supabase
        .from('profiles')
        .upsert(payload, onConflict: 'id')
        .select('*, departments(*), classes(*)')
        .single();

    return ProfileModel.fromJson(response);
  }

  Future<String> chooseSection(String classId, {required bool initial}) async {
    return await _supabase.rpc<String>('choose_student_section',
        params: {'p_class': classId, 'p_initial': initial});
  }

  Future<Map<String, dynamic>?> latestSectionRequest(String userId) async {
    return await _supabase
        .from('section_requests')
        .select(
            'id,status,requested_class,classes!section_requests_requested_class_fkey(section)')
        .eq('student_id', userId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  Future<void> decideSection(String id, String decision) async {
    await _supabase.rpc<void>('decide_section_request',
        params: {'p_request': id, 'p_decision': decision});
  }

  /// List all college departments
  Future<List<DepartmentModel>> getDepartments() async {
    final response = await _supabase
        .from('departments')
        .select()
        .order('name', ascending: true);

    return (response as List<dynamic>)
        .map((item) => DepartmentModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// List classes by department and year
  Future<List<ClassModel>> getClassesByDepartmentAndYear({
    required String departmentId,
    required int year,
  }) async {
    final response = await _supabase
        .from('classes')
        .select()
        .eq('department_id', departmentId)
        .eq('year', year)
        .order('section', ascending: true);

    return (response as List<dynamic>)
        .map((item) => ClassModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
