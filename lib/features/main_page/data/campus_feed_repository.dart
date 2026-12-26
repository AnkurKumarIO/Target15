import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../domain/campus_post_model.dart';
import '../domain/post_change_model.dart';

final campusFeedRepositoryProvider = Provider<CampusFeedRepository>((ref) {
  return CampusFeedRepository(ref.watch(supabaseClientProvider));
});

class CampusFeedRepository {
  CampusFeedRepository(this._supabase);
  final SupabaseClient _supabase;

  Future<void> deletePost(String id) async {
    await _supabase.from('posts').delete().eq('id', id).select('id').single();
  }

  static const pageSize = 20;

  Stream<int> changes() {
    late final StreamController<int> stream;
    RealtimeChannel? channel;
    Timer? timer;
    var version = 0;
    stream = StreamController<int>(onListen: () {
      channel = _supabase
          .channel('feed-${DateTime.now().microsecondsSinceEpoch}')
          .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'posts',
              callback: (_) {
                timer ??= Timer(const Duration(milliseconds: 600), () {
                  timer = null;
                  if (stream.hasListener) stream.add(++version);
                });
              })
          .subscribe();
    }, onCancel: () async {
      timer?.cancel();
      if (channel != null) await _supabase.removeChannel(channel!);
    });
    return stream.stream;
  }

  /// Fetch approved posts with optional filtering by club, kind, and date.
  Future<List<CampusPostModel>> getApprovedPosts({
    String? clubId,
    PostKind? kind,
    DateTime? date,
    String? currentUserId,
    CampusPostModel? after,
    int? studentYear,
    bool dashboard = false,
    bool upcoming = false,
    String search = '',
  }) async {
    const columns =
        '*, clubs(name), profiles!posts_author_id_fkey(full_name), totals:rsvps(count), mine:rsvps(user_id)';
    final searching = search.trim().isNotEmpty;
    var query = (searching
            ? _supabase.rpc<PostgrestList>('search_campus_posts',
                params: {'p_query': search.trim()})
            : _supabase.from('posts').select(columns))
        .eq('status', 'approved');

    if (currentUserId != null) query = query.eq('mine.user_id', currentUserId);
    if (!dashboard) {
      query = query.inFilter('audience', [
        'everyone',
        if (studentYear != null && studentYear >= 1 && studentYear <= 3)
          'year_$studentYear'
      ]);
    }
    if (upcoming) {
      query = query.gt('starts_at', DateTime.now().toUtc().toIso8601String());
    }
    if (after != null) {
      final stamp = after.createdAt.toUtc().toIso8601String();
      query = query.or(
          'created_at.lt.$stamp,and(created_at.eq.$stamp,id.lt.${after.id})');
    }
    if (clubId != null && clubId.isNotEmpty) {
      query = query.eq('club_id', clubId);
    }

    if (kind != null) {
      query = query.eq('kind', kind.apiValue);
    }

    if (date != null) {
      final startOfDay =
          DateTime(date.year, date.month, date.day).toUtc().toIso8601String();
      final endOfDay = DateTime(date.year, date.month, date.day + 1)
          .toUtc()
          .toIso8601String();
      query = query.gte('starts_at', startOfDay).lt('starts_at', endOfDay);
    }

    final resp = await (searching ? query.select(columns) : query)
        .order(upcoming ? 'starts_at' : 'created_at', ascending: upcoming)
        .order('id', ascending: false)
        .limit(upcoming ? 100 : pageSize);

    return (resp as List<dynamic>).map((row) {
      final map = row as Map<String, dynamic>;
      map['rsvp_count'] = (map['totals'] as List?)?.firstOrNull?['count'] ?? 0;
      final rsvps = map['mine'] as List<dynamic>? ?? [];
      final isRsvped = currentUserId != null &&
          rsvps.any(
              (r) => (r as Map<String, dynamic>)['user_id'] == currentUserId);

      final post = CampusPostModel.fromJson(map);
      return post.copyWith(isRsvped: isRsvped);
    }).toList();
  }

  /// Fetch posts authored by the current user (any status: pending, approved, rejected).
  Future<List<CampusPostModel>> getMyPosts(String userId) async {
    final resp = await _supabase
        .from('posts')
        .select(
          '*, clubs(name), profiles!posts_author_id_fkey(full_name), rsvps(user_id)',
        )
        .eq('author_id', userId)
        .order('created_at', ascending: false);

    return (resp as List<dynamic>).map((row) {
      final map = row as Map<String, dynamic>;
      return CampusPostModel.fromJson(map);
    }).toList();
  }

  /// Council members: fetch pending posts awaiting approval.
  Future<List<CampusPostModel>> getPendingApprovals() async {
    final resp = await _supabase
        .from('posts')
        .select('*, clubs(name), profiles!posts_author_id_fkey(full_name)')
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    return (resp as List<dynamic>).map((row) {
      final map = row as Map<String, dynamic>;
      return CampusPostModel.fromJson(map);
    }).toList();
  }

  /// Returns current DR/ADR members that Student Council posts can target.
  Future<List<CampusPostAudienceTarget>> getDrAudienceTargets() async {
    final response = await _supabase
        .from('department_council_members')
        .select(
          'user_id, post, departments(code, name), '
          'profiles!department_council_members_user_id_fkey(full_name, roll_no)',
        )
        .inFilter('post', ['dr', 'adr']).order('post');

    final namesByUser = <String, String>{};
    final postsByUser = <String, Set<String>>{};
    for (final row in response as List<dynamic>) {
      final membership = row as Map<String, dynamic>;
      final userId = membership['user_id'] as String;
      final profile =
          membership['profiles'] as Map<String, dynamic>? ?? const {};
      final department =
          membership['departments'] as Map<String, dynamic>? ?? const {};
      final name = (profile['full_name'] as String?)?.trim();
      final rollNo = (profile['roll_no'] as String?)?.trim();
      final role = (membership['post'] as String).toUpperCase();
      final identityParts = [
        if (name != null && name.isNotEmpty) name,
        if (rollNo != null && rollNo.isNotEmpty) rollNo,
      ];
      namesByUser.putIfAbsent(
        userId,
        () => identityParts.isEmpty ? 'DR/ADR' : identityParts.join(' · '),
      );

      final departmentCode = (department['code'] as String?)?.trim();
      final departmentName = (department['name'] as String?)?.trim();
      final departmentLabel =
          departmentCode != null && departmentCode.isNotEmpty
              ? departmentCode
              : departmentName != null && departmentName.isNotEmpty
                  ? departmentName
                  : null;
      final affiliation =
          departmentLabel == null ? role : '$departmentLabel ($role)';
      postsByUser.putIfAbsent(userId, () => <String>{}).add(affiliation);
    }

    final targets = namesByUser.entries
        .map(
          (entry) => CampusPostAudienceTarget(
            userId: entry.key,
            displayName:
                '${entry.value} · ${postsByUser[entry.key]!.join(', ')}',
          ),
        )
        .toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    return targets;
  }

  /// Realtime stream of pending approvals — emits on every insert/update/delete.
  Stream<List<CampusPostModel>> watchPendingApprovals() => _supabase
      .from('posts')
      .stream(primaryKey: ['id'])
      .eq('status', 'pending')
      .order('created_at', ascending: false)
      .map((rows) => rows.map((r) => CampusPostModel.fromJson(r)).toList());

  /// Get details for a single post.
  Future<CampusPostModel> getPostDetails(String postId,
      {String? currentUserId}) async {
    final resp = await _supabase
        .from('posts')
        .select(
          '*, clubs(name), profiles!posts_author_id_fkey(full_name), rsvps(user_id)',
        )
        .eq('id', postId)
        .single();

    final rsvps = resp['rsvps'] as List<dynamic>? ?? [];
    final isRsvped = currentUserId != null &&
        rsvps.any(
            (r) => (r as Map<String, dynamic>)['user_id'] == currentUserId);

    return CampusPostModel.fromJson(resp).copyWith(isRsvped: isRsvped);
  }

  /// Get change audit log for a post.
  Future<List<PostChangeModel>> getPostChanges(String postId) async {
    final resp = await _supabase
        .from('post_changes')
        .select('*, profiles(full_name)')
        .eq('post_id', postId)
        .order('changed_at', ascending: false);

    return (resp as List<dynamic>).map((row) {
      final map = row as Map<String, dynamic>;
      return PostChangeModel.fromJson(map);
    }).toList();
  }

  /// Create a new post.
  Future<CampusPostModel> createPost(CampusPostModel post) async {
    final resp = await _supabase
        .from('posts')
        .insert(post.toInsertJson())
        .select('*, clubs(name), profiles!posts_author_id_fkey(full_name)')
        .single();

    return CampusPostModel.fromJson(resp);
  }

  /// Update an existing post (trigger will record venue/time changes in post_changes).
  Future<CampusPostModel> updatePost(CampusPostModel post) async {
    final resp = await _supabase
        .from('posts')
        .update(post.toUpdateJson())
        .eq('id', post.id)
        .select('*, clubs(name), profiles!posts_author_id_fkey(full_name)')
        .single();

    return CampusPostModel.fromJson(resp);
  }

  /// Council approves a pending post.
  Future<void> approvePost(String postId, String approverId) async {
    await _supabase
        .from('posts')
        .update({
          'status': 'approved',
          'approved_by': approverId,
          'rejection_reason': null,
        })
        .eq('id', postId)
        .eq('status', 'pending')
        .select('id')
        .single();
  }

  /// Council rejects a pending post with reason.
  Future<void> rejectPost(
      String postId, String reason, String approverId) async {
    await _supabase
        .from('posts')
        .update({
          'status': 'rejected',
          'rejection_reason': reason,
          'approved_by': approverId,
        })
        .eq('id', postId)
        .eq('status', 'pending')
        .select('id')
        .single();
  }

  /// Toggle RSVP on an event.
  Future<bool> toggleRsvp(
      String postId, String userId, bool currentlyRsvped) async {
    if (currentlyRsvped) {
      await _supabase
          .from('rsvps')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', userId);
      return false;
    } else {
      await _supabase.from('rsvps').insert({
        'post_id': postId,
        'user_id': userId,
      });
      return true;
    }
  }
}
