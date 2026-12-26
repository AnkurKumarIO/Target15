import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/comment_model.dart';
import '../models/notification_model.dart';
import '../models/post_model.dart';

class PostService {
  PostService({SupabaseClient? client, String? userId})
      : _client = client,
        _userId = userId,
        _posts = List.of(samplePosts),
        _notifications = List.of(sampleNotifications);

  final SupabaseClient? _client;
  final String? _userId;
  final List<PostModel> _posts;
  final List<NotificationModel> _notifications;

  bool get isBackendEnabled => _client != null && _userId != null;
  List<PostModel> get posts => List.unmodifiable(_posts);
  List<NotificationModel> get notifications =>
      List.unmodifiable(_notifications);

  Future<void> deletePost(String id) async {
    if (!isBackendEnabled) {
      _posts.removeWhere((post) => post.id == id);
      return;
    }
    await _client!.from('lost_found_posts').delete().eq('id', id).select('id').single();
  }

  // Matching runs locally and needs the full set. Each query must order by a
  // unique key (or a timestamp plus a unique tie-breaker) before paging.
  Future<List<Map<String, dynamic>>> _allRows(
    Future<List<Map<String, dynamic>>> Function(int start, int end) fetch,
  ) async {
    const size = 500;
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final page = await fetch(rows.length, rows.length + size - 1);
      rows.addAll(page);
      if (page.length < size) return rows;
    }
  }

  Future<List<PostModel>> loadPosts() async {
    if (!isBackendEnabled) return posts;
    final rows = await _allRows((start, end) => _client!
        .from('lost_found_posts')
        .select()
        .order('created_at', ascending: false)
        .order('id')
        .range(start, end));
    final commentRows = await _allRows((start, end) => _client!
        .from('lost_found_post_comments')
        .select()
        .order('created_at')
        .order('id')
        .range(start, end));
    final likeRows = await _allRows((start, end) => _client!
        .from('lost_found_post_likes')
        .select('post_id,user_id')
        .order('post_id')
        .order('user_id')
        .range(start, end));

    final commentsByPost = <String, List<CommentModel>>{};
    for (final row in commentRows) {
      final comment = CommentModel(
        id: row['id'] as String,
        postId: row['post_id'] as String,
        userId: row['user_id'] as String,
        userName: row['user_name'] as String,
        text: row['text'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
      commentsByPost.putIfAbsent(comment.postId, () => []).add(comment);
    }
    final likesByPost = <String, List<String>>{};
    for (final row in likeRows) {
      likesByPost
          .putIfAbsent(row['post_id'] as String, () => [])
          .add(row['user_id'] as String);
    }

    return rows.map((row) {
      final post = PostModel.fromDatabaseJson(Map<String, dynamic>.from(row));
      return post.copyWith(
        comments: commentsByPost[post.id] ?? const [],
        likedBy: likesByPost[post.id] ?? const [],
      );
    }).toList();
  }

  Future<List<NotificationModel>> loadNotifications() async {
    if (!isBackendEnabled) return notifications;
    final rows = await _client!
        .from('lost_found_notifications')
        .select()
        .eq('user_id', _userId!)
        .order('created_at', ascending: false);
    return rows
        .map((row) =>
            NotificationModel.fromDatabaseJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<PostModel> createPost(
    PostModel post, {
    List<XFile> images = const [],
  }) async {
    if (!isBackendEnabled) {
      final imageUrls = <String>[];
      for (final image in images) {
        final bytes = await image.readAsBytes();
        imageUrls.add(
          'data:${image.mimeType ?? 'image/jpeg'};base64,${base64Encode(bytes)}',
        );
      }
      final localPost = post.copyWith(imageUrls: imageUrls);
      _posts.insert(0, localPost);
      return localPost;
    }
    final imageUrls = <String>[];
    for (var index = 0; index < images.length; index++) {
      final image = images[index];
      final extension = image.name.contains('.')
          ? image.name.split('.').last.toLowerCase()
          : 'jpg';
      final path =
          '${_userId!}/${DateTime.now().microsecondsSinceEpoch}-$index.$extension';
      await _client!.storage.from('lost-found-images').uploadBinary(
            path,
            await image.readAsBytes(),
            fileOptions: FileOptions(
              contentType: image.mimeType ?? 'image/jpeg',
            ),
          );
      imageUrls
          .add(_client.storage.from('lost-found-images').getPublicUrl(path));
    }
    final row = await _client!
        .from('lost_found_posts')
        .insert(post.copyWith(imageUrls: imageUrls).toDatabaseJson())
        .select()
        .single();
    return PostModel.fromDatabaseJson(Map<String, dynamic>.from(row));
  }

  Future<void> updatePost(PostModel updatedPost) async {
    if (!isBackendEnabled) {
      final index = _posts.indexWhere((post) => post.id == updatedPost.id);
      if (index >= 0) _posts[index] = updatedPost;
      return;
    }
    await _client!.from('lost_found_posts').update({
      'status': updatedPost.status.name,
      'matched_post_id': updatedPost.matchedPostId,
    }).eq('id', updatedPost.id);
  }

  Future<void> createMatchNotifications(
      PostModel newPost, PostModel matchedPost) async {
    if (!isBackendEnabled) {
      await updatePost(matchedPost.copyWith(matchedPostId: newPost.id));
      final lostPost = newPost.type == PostType.lost ? newPost : matchedPost;
      _notifications.insert(
        0,
        NotificationModel(
          id: 'match-${newPost.id}-${matchedPost.id}',
          userId: lostPost.userId,
          title: 'Your item was found',
          body: 'Your item was found',
          type: LostFoundNotificationType.match,
          createdAt: DateTime.now(),
          postId: lostPost.id,
        ),
      );
      return;
    }
    await _client!.rpc<void>('notify_lost_found_match', params: {
      'p_new_post_id': newPost.id,
      'p_matched_post_id': matchedPost.id,
    });
  }

  Future<void> toggleLike(String postId, String userId) async {
    if (!isBackendEnabled) {
      final index = _posts.indexWhere((post) => post.id == postId);
      if (index < 0) return;
      final likes = [..._posts[index].likedBy];
      likes.contains(userId) ? likes.remove(userId) : likes.add(userId);
      _posts[index] = _posts[index].copyWith(likedBy: likes);
      return;
    }
    final existing = await _client!
        .from('lost_found_post_likes')
        .select('post_id')
        .eq('post_id', postId)
        .eq('user_id', userId)
        .maybeSingle();
    if (existing == null) {
      await _client.from('lost_found_post_likes').insert({
        'post_id': postId,
        'user_id': userId,
      });
    } else {
      await _client
          .from('lost_found_post_likes')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', userId);
    }
  }

  Future<void> addComment(String postId, CommentModel comment) async {
    if (!isBackendEnabled) {
      final index = _posts.indexWhere((post) => post.id == postId);
      if (index >= 0) {
        _posts[index] = _posts[index].copyWith(
          comments: [..._posts[index].comments, comment],
        );
      }
      return;
    }
    await _client!.from('lost_found_post_comments').insert({
      'post_id': postId,
      'user_id': comment.userId,
      'user_name': comment.userName,
      'text': comment.text,
    });
  }

  Future<void> markNotificationRead(String id) async {
    if (!isBackendEnabled) {
      final index = _notifications.indexWhere((item) => item.id == id);
      if (index >= 0) {
        _notifications[index] = _notifications[index].copyWith(isRead: true);
      }
      return;
    }
    await _client!
        .from('lost_found_notifications')
        .update({
          'read_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .eq('user_id', _userId!);
  }
}
