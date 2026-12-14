import 'dart:typed_data';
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

  /// Fetch approved posts with optional filtering by club, kind, and date.
  Future<List<CampusPostModel>> getApprovedPosts({
    String? clubId,
    PostKind? kind,
    DateTime? date,
    String? currentUserId,
  }) async {
    var query = _supabase
        .from('posts')
        .select(
          '*, clubs(name), profiles!posts_author_id_fkey(full_name), rsvps(user_id)',
        )
        .eq('status', 'approved');

    if (clubId != null && clubId.isNotEmpty) {
      query = query.eq('club_id', clubId);
    }

    if (kind != null) {
      query = query.eq('kind', kind.apiValue);
    }

    if (date != null) {
      final startOfDay = DateTime(date.year, date.month, date.day).toIso8601String();
      final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();
      query = query.gte('starts_at', startOfDay).lte('starts_at', endOfDay);
    }

    final resp = await query.order('created_at', ascending: false);

    return (resp as List<dynamic>).map((row) {
      final map = row as Map<String, dynamic>;
      final rsvps = map['rsvps'] as List<dynamic>? ?? [];
      final isRsvped = currentUserId != null &&
          rsvps.any((r) => (r as Map<String, dynamic>)['user_id'] == currentUserId);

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

  /// Realtime stream of pending approvals — emits on every insert/update/delete.
  Stream<List<CampusPostModel>> watchPendingApprovals() => _supabase
      .from('posts')
      .stream(primaryKey: ['id'])
      .eq('status', 'pending')
      .order('created_at', ascending: false)
      .map((rows) => rows.map((r) => CampusPostModel.fromJson(r)).toList());

  /// Realtime stream of approved campus posts.
  Stream<List<CampusPostModel>> watchApprovedPosts() => _supabase
      .from('posts')
      .stream(primaryKey: ['id'])
      .eq('status', 'approved')
      .order('created_at', ascending: false)
      .map((rows) => rows.map((r) => CampusPostModel.fromJson(r)).toList());

  /// Get details for a single post.
  Future<CampusPostModel> getPostDetails(String postId, {String? currentUserId}) async {
    final resp = await _supabase
        .from('posts')
        .select(
          '*, clubs(name), profiles!posts_author_id_fkey(full_name), rsvps(user_id)',
        )
        .eq('id', postId)
        .single();

    final rsvps = resp['rsvps'] as List<dynamic>? ?? [];
    final isRsvped = currentUserId != null &&
        rsvps.any((r) => (r as Map<String, dynamic>)['user_id'] == currentUserId);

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
    await _supabase.from('posts').update({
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
  Future<void> rejectPost(String postId, String reason, String approverId) async {
    await _supabase.from('posts').update({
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
  Future<bool> toggleRsvp(String postId, String userId, bool currentlyRsvped) async {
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

  /// Upload an event poster or flyer to Supabase storage.
  Future<String?> uploadPoster(Uint8List bytes, String filename) async {
    final path = 'campus_posters/${DateTime.now().millisecondsSinceEpoch}_$filename';
    await _supabase.storage.from('posters').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    return _supabase.storage.from('posters').getPublicUrl(path);
  }
}
