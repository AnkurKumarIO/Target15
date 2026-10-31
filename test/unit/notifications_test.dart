import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/models/notification_model.dart';

void main() {
  group('NotificationModel Tests', () {
    test('effectiveRoute maps correctly for all notification types', () {
      final approved = NotificationModel(
        id: '1',
        userId: 'u1',
        title: 'Approved',
        body: 'Post approved',
        type: AppNotificationType.postApproved,
        postId: 'post-100',
        createdAt: DateTime.now(),
      );
      expect(approved.effectiveRoute, '/post/post-100');

      final rejected = NotificationModel(
        id: '2',
        userId: 'u1',
        title: 'Rejected',
        body: 'Post rejected',
        type: AppNotificationType.postRejected,
        createdAt: DateTime.now(),
      );
      expect(rejected.effectiveRoute, '/my-posts');

      final match = NotificationModel(
        id: '3',
        userId: 'u1',
        title: 'Match',
        body: 'Item found',
        type: AppNotificationType.match,
        createdAt: DateTime.now(),
      );
      expect(match.effectiveRoute, '/lost-found');

      final customRoute = NotificationModel(
        id: '4',
        userId: 'u1',
        title: 'Custom',
        body: 'Custom',
        type: AppNotificationType.general,
        targetRoute: '/clubs',
        createdAt: DateTime.now(),
      );
      expect(customRoute.effectiveRoute, '/clubs');
    });

    test('copyWith updates isRead and preserves other attributes', () {
      final notif = NotificationModel(
        id: 'test-1',
        userId: 'u1',
        title: 'Notice',
        body: 'Body text',
        type: AppNotificationType.general,
        createdAt: DateTime.now(),
        isRead: false,
      );

      final updated = notif.copyWith(isRead: true);
      expect(updated.isRead, isTrue);
      expect(updated.id, notif.id);
      expect(updated.title, notif.title);
    });

    test('fromDatabaseJson parses correctly', () {
      final json = {
        'id': 'db-notif-1',
        'user_id': 'u1',
        'title': 'Council Notice',
        'body': 'Meeting scheduled',
        'type': 'post_approved',
        'post_id': 'post-456',
        'is_read': true,
        'created_at': DateTime.now().toIso8601String(),
      };

      final parsed = NotificationModel.fromDatabaseJson(json);
      expect(parsed.id, 'db-notif-1');
      expect(parsed.type, AppNotificationType.postApproved);
      expect(parsed.isRead, isTrue);
      expect(parsed.effectiveRoute, '/post/post-456');
    });
  });
}

