import 'package:college_buddy/features/posts/feed_terms.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../models/comment_model.dart';
import '../models/notification_model.dart';
import '../models/post_model.dart';
import '../services/matching_service.dart';
import '../services/post_service.dart';
import '../core/supabase/supabase_client.dart';
import '../features/auth/data/dev_auth_provider.dart';

final postServiceProvider = Provider<PostService>((ref) {
  final user = ref.watch(currentUserProvider);
  if (ref.watch(devModeProvider) || user == null) return PostService();
  return PostService(
    client: ref.watch(supabaseClientProvider),
    userId: user.id,
  );
});
final matchingServiceProvider =
    Provider<MatchingService>((ref) => MatchingService());

class FeedState {
  const FeedState({
    required this.posts,
    required this.notifications,
    this.isLoading = false,
    this.error,
  });

  final List<PostModel> posts;
  final List<NotificationModel> notifications;
  final bool isLoading;
  final String? error;
}

class FeedController extends StateNotifier<FeedState> {
  FeedController(this._service, this._matchingService)
      : super(FeedState(
          posts: _service.isBackendEnabled ? const [] : _service.posts,
          notifications:
              _service.isBackendEnabled ? const [] : _service.notifications,
          isLoading: _service.isBackendEnabled,
        )) {
    refresh();
  }

  final PostService _service;
  final MatchingService _matchingService;
  final Set<String> _commentingPostIds = <String>{};

  Future<void> refresh({bool showLoading = false}) async {
    if (showLoading) {
      state = FeedState(
        posts: state.posts,
        notifications: state.notifications,
        isLoading: true,
      );
    }
    try {
      final posts = await _service.loadPosts();
      final notifications = _service.isBackendEnabled
          ? const <NotificationModel>[]
          : _service.notifications;
      state = FeedState(
        posts: posts,
        notifications: notifications,
      );
    } catch (error) {
      state = FeedState(
        posts: state.posts,
        notifications: state.notifications,
        error:
            AppErrorHandler.message(error, 'We couldn’t refresh Lost & Found.'),
      );
    }
  }

  // The composer owns write errors. A failed match alert must never prompt
  // someone to publish a second copy of an already saved post.
  Future<bool> createPost(PostModel post,
      {List<XFile> images = const []}) async {
    final matches = _matchingService.findMatches(
        post, state.posts.where((p) => p.userId != post.userId));
    final created = await _service.createPost(
        post.copyWith(
            matchedPostId: matches.isEmpty ? null : matches.first.post.id),
        images: images);
    var notified = true;
    if (matches.isNotEmpty) {
      try {
        await _service.createMatchNotifications(created, matches.first.post);
      } catch (_) {
        notified = false;
      }
    }
    await refresh();
    return notified;
  }

  Future<void> toggleLike(String postId, String userId) async {
    final post = _findPost(postId);
    if (post == null) return;
    try {
      await _service.toggleLike(postId, userId);
      await refresh();
    } catch (error) {
      _setError(error, 'We couldn’t update your reaction.');
    }
  }

  Future<void> addComment(
      String postId, String userId, String userName, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (_commentingPostIds.contains(postId)) return;
    final post = _findPost(postId);
    if (post == null) return;
    _commentingPostIds.add(postId);
    try {
      await _service.addComment(
          postId,
          CommentModel(
            id: 'comment-${DateTime.now().microsecondsSinceEpoch}',
            postId: postId,
            userId: userId,
            userName: userName,
            text: trimmed,
            createdAt: DateTime.now(),
          ));
      // Comment is already saved; never treat a post-write refresh error as a
      // failed comment submission (which would encourage duplicate retries).
      try {
        await refresh();
      } catch (_) {}
    } finally {
      _commentingPostIds.remove(postId);
    }
  }

  Future<void> deletePost(String postId) async {
    await _service.deletePost(postId);
    if (!mounted) return;
    state = FeedState(
      posts: state.posts.where((post) => post.id != postId).toList(),
      notifications: state.notifications,
    );
  }

  Future<void> markResolved(String postId) async {
    final post = _findPost(postId);
    if (post == null) return;
    try {
      await _service.updatePost(post.copyWith(status: PostStatus.resolved));
      await refresh();
    } catch (error) {
      _setError(error, 'We couldn’t mark this item as resolved.');
    }
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await _service.markNotificationRead(id);
      await refresh();
    } catch (error) {
      _setError(error, 'We couldn’t update the notification.');
    }
  }

  PostModel? _findPost(String id) {
    for (final post in state.posts) {
      if (post.id == id) return post;
    }
    return null;
  }

  void _setError(Object error, String fallback) => state = FeedState(
        posts: state.posts,
        notifications: state.notifications,
        error: AppErrorHandler.message(error, fallback),
      );
}

final feedProvider = StateNotifierProvider<FeedController, FeedState>((ref) {
  return FeedController(
    ref.watch(postServiceProvider),
    ref.watch(matchingServiceProvider),
  );
});

final selectedPostTypeProvider = StateProvider<PostType?>((ref) => null);
final feedSearchProvider = StateProvider.autoDispose<String>((ref) => '');

final filteredPostsProvider = Provider.autoDispose<List<PostModel>>((ref) {
  final feed = ref.watch(feedProvider).posts;
  final type = ref.watch(selectedPostTypeProvider);
  final query = ref.watch(feedSearchProvider);
  final terms = FeedTerms(query);
  return feed.where((post) {
    if (post.status != PostStatus.open) return false;
    if (type != null && post.type != type) return false;
    return query.isEmpty ||
        terms.matches(
            [post.title, post.description, post.category, post.location]);
  }).toList();
});
