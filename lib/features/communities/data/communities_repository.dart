import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/roles/domain/club_member_model.dart';
import '../domain/club_model.dart';
import '../domain/group_post_model.dart';

final communitiesRepositoryProvider = Provider<CommunitiesRepository>((ref) {
  return CommunitiesRepository(ref.watch(supabaseClientProvider));
});

class CommunitiesRepository {
  CommunitiesRepository(this._supabase);
  final SupabaseClient _supabase;

  // --- Clubs ----------------------------------------------------------------

  // Shared select fragment that includes the head's name (via club_members join)
  // and the total member count.  The head_member sub-select returns at most one
  // row (role = 'head') so the joined data is a List with 0–1 entries.
  static const _clubSelect =
      'id, name, category, description, logo_url, cover_url, instagram_url, status, created_at, '
      'club_members!club_members_club_id_fkey(role, '
      'profiles!club_members_user_id_fkey(full_name))';

  Future<List<ClubModel>> getClubs() async {
    final resp = await _supabase
        .from('clubs')
        .select(_clubSelect)
        .eq('status', 'active')
        .order('name');
    // Fetch member counts in one round-trip alongside the main query.
    final rows = resp as List<dynamic>;
    final clubs = rows
        .map((e) => ClubModel.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => ClubModel.compareNames(a.name, b.name));
    return clubs;
  }

  Future<ClubModel> getClub(String clubId) async {
    final resp = await _supabase
        .from('clubs')
        .select(_clubSelect)
        .eq('id', clubId)
        .single();
    return ClubModel.fromJson(resp);
  }

  /// Updates a club's visual branding (logo, cover banner, description, or
  /// Instagram link — clearing it when [updateInstagram] is true and
  /// [instagramUrl] is null).
  Future<void> updateClubBranding({
    required String clubId,
    String? logoUrl,
    String? coverUrl,
    String? description,
    String? instagramUrl,
    bool updateInstagram = false,
  }) async {
    final updates = <String, dynamic>{
      if (logoUrl != null) 'logo_url': logoUrl,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (description != null) 'description': description,
      if (updateInstagram) 'instagram_url': instagramUrl,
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

  /// Returns count of followers of a club (from club_follows table).
  Future<int> getClubFollowerCount(String clubId) async {
    final resp = await _supabase
        .from('club_follows')
        .select()
        .eq('club_id', clubId)
        .count(CountOption.exact);
    return resp.count;
  }

  /// Returns both counts in one round trip.
  Future<({int members, int followers})> getClubStats(String clubId) async {
    final results = await Future.wait([
      getClubMemberCount(clubId),
      getClubFollowerCount(clubId),
    ]);
    return (members: results[0], followers: results[1]);
  }

  // --- Club member management (Club Head) ------------------------------------

  /// All members of a club with their profile info, heads first.
  Future<List<ClubMemberModel>> getClubMembers(String clubId) async {
    final resp = await _supabase
        .from('club_members')
        .select(
          'id, club_id, user_id, role, can_post, can_manage_members, '
          'granted_by, created_at, '
          'profiles!club_members_user_id_fkey(full_name, roll_no, email)',
        )
        .eq('club_id', clubId);
    final members = (resp as List<dynamic>)
        .map((e) => ClubMemberModel.fromJson(e as Map<String, dynamic>))
        .toList();
    // Heads first, then core, then members; newest additions on top.
    int rank(String role) =>
        role == 'head' ? 0 : role == 'core_member' ? 1 : 2;
    members.sort((a, b) {
      final r = rank(a.role).compareTo(rank(b.role));
      if (r != 0) return r;
      return (b.createdAt ?? DateTime(2000))
          .compareTo(a.createdAt ?? DateTime(2000));
    });
    return members;
  }

  /// Searches students who follow [clubId] but are not yet members.
  /// The club head can only add members from the club's followers.
  Future<List<Map<String, dynamic>>> searchClubFollowers(
    String clubId, {
    String query = '',
    int limit = 30,
    Set<String> existingMemberIds = const {},
  }) async {
    if (limit <= 0) return [];
    const pageSize = 100;
    final q = query.trim().toLowerCase();
    var request = _supabase
        .from('club_follows')
        .select(
          'user_id, profiles!club_follows_user_id_fkey!inner('
          'id, full_name, roll_no, email, department_id, year, class_id, is_onboarded)',
        )
        .eq('club_id', clubId);
    // Only interpolate plain text into PostgREST's filter syntax. For names
    // with special characters, page through followers and match literally.
    if (RegExp(r'^[a-z0-9 -]{1,100}$').hasMatch(q)) {
      request = request.or(
        'full_name.ilike.*$q*,roll_no.ilike.*$q*',
        referencedTable: 'profiles',
      );
    }
    final out = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += pageSize) {
      final rows = await request
          .order('user_id', ascending: true)
          .range(offset, offset + pageSize - 1);
      for (final row in rows) {
        if (existingMemberIds.contains(row['user_id'])) continue;
        final profile = row['profiles'] as Map<String, dynamic>?;
        if (profile == null) continue;
        final name = (profile['full_name'] as String?) ?? '';
        final roll = (profile['roll_no'] as String?) ?? '';
        if (q.isNotEmpty &&
            !name.toLowerCase().contains(q) &&
            !roll.toLowerCase().contains(q)) {
          continue;
        }
        out.add({'user_id': row['user_id'], 'profile': profile});
        if (out.length >= limit) return out;
      }
      if (rows.length < pageSize) break;
    }
    return out;
  }

  /// Adds a follower of the club as a member. Role defaults to 'member'
  /// with no posting rights — the head can promote afterwards.
  Future<ClubMemberModel> addClubMember({
    required String clubId,
    required String userId,
    String role = 'member',
  }) async {
    final resp = await _supabase
        .from('club_members')
        .insert({
          'club_id': clubId,
          'user_id': userId,
          'role': role,
          'can_post': role == 'core_member',
          'can_manage_members': false,
          'granted_by': _supabase.auth.currentUser?.id,
        })
        .select(
          'id, club_id, user_id, role, can_post, can_manage_members, '
          'granted_by, created_at, '
          'profiles!club_members_user_id_fkey(full_name, roll_no, email)',
        )
        .single();
    return ClubMemberModel.fromJson(resp);
  }

  /// Updates a member's role label and / or delegated flags.
  Future<void> updateClubMember({
    required String memberRowId,
    String? role,
    bool? canPost,
    bool? canManageMembers,
  }) async {
    await _supabase.from('club_members').update({
      if (role != null)
        'role': role,
      // Promoting to core implicitly grants posting; demoting revokes it
      // unless explicitly overridden.
      if (role == 'core_member' && canPost == null) 'can_post': true,
      if (role == 'member' && canPost == null) 'can_post': false,
      if (role != null && role != 'core_member') 'can_manage_members': false,
      if (canPost != null) 'can_post': canPost,
      if (canManageMembers != null) 'can_manage_members': canManageMembers,
    }).eq('id', memberRowId);
  }

  /// Removes a member from the club.
  Future<void> removeClubMember(String memberRowId) async {
    await _supabase.from('club_members').delete().eq('id', memberRowId);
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
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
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
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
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
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
        .eq('group_type', 'department')
        .eq('department_id', departmentId)
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getTnpPosts(String departmentId) async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
        .eq('group_type', 'tnp')
        .eq('department_id', departmentId)
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getSportsPosts(String departmentId) async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
        .eq('group_type', 'sports')
        .eq('department_id', departmentId)
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<GroupPostModel>> getIntramuralPosts() async {
    final resp = await _supabase
        .from('group_posts')
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
        .eq('group_type', 'intramural')
        .order('created_at', ascending: false);
    return (resp as List<dynamic>)
        .map((e) => GroupPostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── Realtime stream methods ──────────────────────────────────────────────────
  // Each uses .stream(primaryKey: ['id']) which opens a Supabase Realtime
  // subscription and emits a new list whenever any row is inserted, updated
  // or deleted — no manual invalidate needed.
  //
  // Note: .stream() does not support joined columns (no profiles embed).
  // Each post carries its own author_name and author_role snapshot.

  List<GroupPostModel> _mapUniquePosts(
    List<Map<String, dynamic>> rows, [
    bool Function(Map<String, dynamic>)? filter,
  ]) {
    final seenIds = <String>{};
    final result = <GroupPostModel>[];
    for (final row in rows) {
      if (filter != null && !filter(row)) continue;
      final id = row['id'] as String?;
      if (id != null && !seenIds.add(id)) continue;
      result.add(GroupPostModel.fromJson(row));
    }
    return result;
  }

  Future<List<GroupPostModel>> searchPosts({
    required String query,
    required GroupType type,
    String? scope,
    int? year,
    required bool Function() cancelled,
  }) async {
    const size = 100;
    final result = <GroupPostModel>[];
    GroupPostModel? after;
    while (!cancelled()) {
      var request = _supabase.rpc<PostgrestList>('search_group_posts', params: {
        'p_query': query,
        'p_channel': type.apiValue,
        'p_scope': scope,
        'p_year': year,
      });
      if (after != null) {
        final stamp = after.createdAt.toUtc().toIso8601String();
        request = request.or(
            'created_at.lt.$stamp,and(created_at.eq.$stamp,id.lt.${after.id})');
      }
      final rows = await request
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(size)
          .timeout(const Duration(seconds: 12));
      result.addAll(rows.map(GroupPostModel.fromJson));
      if (rows.length < size) break;
      after = result.last;
    }
    return result;
  }

  Stream<List<GroupPostModel>> watchClubPosts(String clubId) => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('club_id', clubId)
      .order('created_at', ascending: false)
      .map((rows) => _mapUniquePosts(
            rows,
            (r) =>
                r['group_type'] == 'club' && (r['is_approved'] as bool? ?? false),
          ));

  Stream<List<GroupPostModel>> watchClassPosts(String classId) => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('class_id', classId)
      .order('created_at', ascending: false)
      .map((rows) => _mapUniquePosts(rows, (r) => r['group_type'] == 'class'));

  Stream<List<GroupPostModel>> watchDepartmentPosts(String departmentId) =>
      _supabase
          .from('group_posts')
          .stream(primaryKey: ['id'])
          .eq('department_id', departmentId)
          .order('created_at', ascending: false)
          .map((rows) =>
              _mapUniquePosts(rows, (r) => r['group_type'] == 'department'));

  // Note: Supabase Realtime stream() supports only ONE filter column.
  // A second .eq() would override the first. We use a single .eq() on the
  // indexed scope column (department_id) and apply group_type filtering
  // client-side via _mapUniquePosts — matching the pattern used by
  // watchDepartmentPosts and watchClassPosts.
  Stream<List<GroupPostModel>> watchTnpPosts(String departmentId) => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('department_id', departmentId)
      .order('created_at', ascending: false)
      .map((rows) => _mapUniquePosts(rows, (r) => r['group_type'] == 'tnp'));

  Stream<List<GroupPostModel>> watchSportsPosts(String departmentId) => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('department_id', departmentId)
      .order('created_at', ascending: false)
      .map((rows) => _mapUniquePosts(rows, (r) => r['group_type'] == 'sports'));

  Stream<List<GroupPostModel>> watchIntramuralPosts() => _supabase
      .from('group_posts')
      .stream(primaryKey: ['id'])
      .eq('group_type', 'intramural')
      .order('created_at', ascending: false)
      .map(_mapUniquePosts);

  Future<GroupPostModel> createPost(GroupPostModel post) async {
    final resp = await _supabase
        .from('group_posts')
        .insert(post.toInsertJson())
        .select('*, profiles!group_posts_author_id_fkey(full_name)')
        .single();
    return GroupPostModel.fromJson(resp);
  }

  Future<void> deletePost(String postId) async {
    await _supabase.from('group_posts').delete().eq('id', postId).select('id').single();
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
