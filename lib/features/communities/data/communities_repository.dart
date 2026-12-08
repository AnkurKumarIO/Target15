import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../domain/club_model.dart';
import '../domain/group_post_model.dart';

final communitiesRepositoryProvider = Provider<CommunitiesRepository>((ref) {
  return CommunitiesRepository(ref.watch(supabaseClientProvider));
});

class CommunitiesRepository {
  CommunitiesRepository(this._supabase);
  final SupabaseClient _supabase;

  // --- Clubs ----------------------------------------------------------------

  Future<List<ClubModel>> getClubs() async {
    final resp = await _supabase
        .from('clubs')
        .select('id, name, description, logo_url, cover_url, status, created_at')
        .eq('status', 'active')
        .order('name');
    return (resp as List<dynamic>)
        .map((e) => ClubModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ClubModel> getClub(String clubId) async {
    final resp = await _supabase
        .from('clubs')
        .select('id, name, description, logo_url, cover_url, status, created_at')
        .eq('id', clubId)
        .single();
    return ClubModel.fromJson(resp);
  }

  /// Updates a club's visual branding (logo, cover banner, or description).
  Future<void> updateClubBranding({
    required String clubId,
    String? logoUrl,
    String? coverUrl,
    String? description,
  }) async {
    final updates = <String, dynamic>{
      if (logoUrl != null) 'logo_url': logoUrl,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (description != null) 'description': description,
    };
    if (updates.isEmpty) return;
    await _supabase.from('clubs').update(updates).eq('id', clubId);
  }

  /// Returns the IDs of clubs followed by the current user.
  Future<Set<String>> getFollowedClubIds() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return {};
    final resp = await _supabase
        .from('club_follows')
        .select('club_id')
        .eq('user_id', userId);
    return (resp as List<dynamic>)
        .map((e) => (e as Map<String, dynamic>)['club_id'] as String)
        .toSet();
  }

  Future<void> followClub(String clubId) async {
    final userId = _supabase.auth.currentUser!.id;
    await _supabase.from('club_follows').insert({
      'club_id': clubId,
      'user_id': userId,
    });
  }

  Future<void> unfollowClub(String clubId) async {
    final userId = _supabase.auth.currentUser!.id;
    await _supabase
        .from('club_follows')
        .delete()
        .eq('club_id', clubId)
        .eq('user_id', userId);
  }

  /// Returns count of members in a club (from club_members table).
  Future<int> getClubMemberCount(String clubId) async {
    final resp = await _supabase
        .from('club_members')
        .select()
        .eq('club_id', clubId)
        .count(CountOption.exact);
    return resp.count;
  }

  /// Returns the head's full name for a club.
  Future<String?> getClubHeadName(String clubId) async {
    final resp = await _supabase
        .from('club_members')
        .select('profiles!club_members_user_id_fkey!inner(full_name)')
        .eq('club_id', clubId)
        .eq('role', 'head')
        .maybeSingle();
    if (resp == null) return null;
    final profiles = resp['profiles'];
    if (profiles == null) return null;
    return (profiles as Map<String, dynamic>)['full_name'] as String?;
  }

  // --- Group Posts ----------------------------------------------------------

  Future<List<GroupPostModel>> getClubPosts(String clubId) async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles(full_name)')
        .eq('group_type', 'club')
        .eq('club_id', clubId)
        .eq('is_approved', true)
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getClassPosts(String classId) async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles(full_name)')
        .eq('group_type', 'class')
        .eq('class_id', classId)
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getDepartmentPosts(String departmentId) async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles(full_name)')
        .eq('group_type', 'department')
        .eq('department_id', departmentId)
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getTnpPosts() async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles(full_name)')
        .eq('group_type', 'tnp')
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getSportsPosts() async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles(full_name)')
        .eq('group_type', 'sports')
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getIntramuralPosts() async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles(full_name)')
        .eq('group_type', 'intramural')
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<GroupPostModel> createPost(GroupPostModel post) async {
    final resp = await _supabase
        .from('group_posts')
        .insert(post.toInsertJson())
        .select('*, profiles(full_name)')
        .single();
    return GroupPostModel.fromJson(resp);
  }

  Future<void> deletePost(String postId) async {
    await _supabase.from('group_posts').delete().eq('id', postId);
  }

  /// Calls the DB function to approve a club post (only head / admin).
  Future<void> approveClubPost(String postId) async {
    await _supabase.rpc<void>('approve_club_post', params: {'p_post_id': postId});
  }

  /// Checks whether the current user can post to a group type / scope.
  Future<bool> canPostToGroup(GroupType groupType, {String? scopeId}) async {
    final resp = await _supabase.rpc<bool>('can_post_to_group', params: {
      'p_group_type': groupType.apiValue,
      if (scopeId != null) 'p_scope_id': scopeId,
    });
    return resp;
  }
}
