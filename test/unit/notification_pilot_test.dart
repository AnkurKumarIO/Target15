import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  NotificationModel decode(String type, [String? route]) =>
      NotificationModel.fromDatabaseJson({
        'id': 'one',
        'user_id': 'user',
        'type': type,
        'target_route': route,
        'title': 'Update',
        'body': 'Read more',
        'created_at': '2026-12-14T04:00:00Z',
      });

  test('resubmission clears the previous decision', () {
    final post = CampusPostModel.fromJson({
      'id': 'p',
      'author_id': 'a',
      'title': 'Event',
      'body': 'Details',
      'kind': 'event',
      'status': 'rejected',
      'rejection_reason': 'Edit this',
      'approved_by': 'reviewer',
    });
    final revised = post.copyWith(resubmit: true);
    expect(revised.status, PostStatus.pending);
    expect(revised.rejectionReason, isNull);
    expect(revised.approvedBy, isNull);
    expect(post.status, PostStatus.rejected);
  });

  test('both match types use the Lost & Found feed', () {
    for (final type in ['match', 'lost_found_match']) {
      expect(decode(type).effectiveRoute, '/lost-found');
    }
  });

  test('unknown types use neutral copy and a supported route', () {
    expect(decode('other').type, AppNotificationType.general);
    expect(decode('other', '/invalid').effectiveRoute, '/main-page');
    expect(decode('other', '/academics').effectiveRoute, '/academics');
  });

  test('review and group destinations survive decoding', () {
    expect(decode('post_approved', '/post/example').effectiveRoute,
        '/post/example');
    expect(decode('post_rejected').effectiveRoute, '/my-posts');
    for (final route in [
      '/clubs/test',
      '/dept-notices',
      '/tnp',
      '/sports',
      '/sports-feed'
    ]) {
      expect(decode('general', route).effectiveRoute, route);
    }
  });
}
