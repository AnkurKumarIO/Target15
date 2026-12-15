import 'package:college_buddy/models/post_model.dart';
import 'package:college_buddy/providers/feed_provider.dart';
import 'package:college_buddy/services/matching_service.dart';
import 'package:college_buddy/services/post_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnavailableAlerts extends PostService {
  @override
  Future<void> createMatchNotifications(
      PostModel newPost, PostModel matchedPost) async {
    throw Exception('private alert details');
  }
}

void main() {
  group('MatchingService', () {
    final service = MatchingService();

    test('ranks same-category, same-location opposite-type posts as a match',
        () {
      final lost =
          samplePosts.firstWhere((post) => post.id == 'sample-lost-airpods');
      final matches = service.findMatches(lost, samplePosts);

      expect(matches, isNotEmpty);
      expect(matches.first.post.id, 'sample-found-airpods');
      expect(
          matches.first.score, greaterThanOrEqualTo(MatchingService.threshold));
    });

    test('does not match posts with the same type', () {
      final lost =
          samplePosts.firstWhere((post) => post.id == 'sample-lost-airpods');
      final matches = service.findMatches(lost, [
        samplePosts.firstWhere((post) => post.id == 'sample-lost-notebook'),
      ]);

      expect(matches, isEmpty);
    });

    test('gives nearby locations a smaller score than an exact location', () {
      final lost =
          samplePosts.firstWhere((post) => post.id == 'sample-lost-airpods');
      final adjacentFound = lost.copyWith();
      final adjacent = PostModel(
        id: 'adjacent',
        userId: 'other',
        userName: 'Other',
        type: PostType.found,
        title: 'Black AirPods Pro',
        description: lost.description,
        category: lost.category,
        location: 'North Library',
        createdAt: DateTime.now(),
      );
      final exact = PostModel(
        id: 'exact',
        userId: 'other',
        userName: 'Other',
        type: PostType.found,
        title: 'Black AirPods Pro',
        description: lost.description,
        category: lost.category,
        location: 'Central Library',
        createdAt: DateTime.now(),
      );

      expect(service.scoreMatch(lost, adjacent),
          lessThan(service.scoreMatch(lost, exact)));
      expect(adjacentFound.id, lost.id);
    });
  });

  group('FeedController', () {
    test('a failed match alert keeps the saved post without a feed error',
        () async {
      final controller =
          FeedController(_UnavailableAlerts(), MatchingService());
      addTearDown(controller.dispose);
      final found = PostModel(
        id: 'alert-failure',
        userId: 'new-user',
        userName: 'New User',
        type: PostType.found,
        title: 'Black AirPods Pro',
        description: 'Black airpods found near the library reading room.',
        category: 'Electronics',
        location: 'Central Library',
        createdAt: DateTime.now(),
      );

      expect(await controller.createPost(found), isFalse);
      expect(
          controller.state.posts.where((p) => p.id == found.id), hasLength(1));
      expect(controller.state.error, isNull);
    });

    test('creating a likely matching post creates match notifications',
        () async {
      final postService = PostService();
      final controller = FeedController(postService, MatchingService());
      final found = PostModel(
        id: 'new-found-airpods',
        userId: 'new-user',
        userName: 'New User',
        type: PostType.found,
        title: 'Black AirPods Pro',
        description: 'Black airpods found near the library reading room.',
        category: 'Electronics',
        location: 'Central Library',
        createdAt: DateTime.now(),
      );

      await controller.createPost(found);

      expect(controller.state.posts.first.id, found.id);
      expect(
          controller.state.notifications
              .where((notification) => notification.type.name == 'match'),
          hasLength(3));
      expect(controller.state.posts.first.matchedPostId, isNotNull);
      expect(
        controller.state.posts.where((post) => post.matchedPostId == found.id),
        isNotEmpty,
      );
      controller.dispose();
    });
  });
}
