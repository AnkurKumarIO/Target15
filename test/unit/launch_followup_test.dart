import 'dart:convert';
import 'package:college_buddy/features/communities/data/academic_cache.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 17);
  final snapshot = jsonEncode({
    'owner': 'a',
    'scope': 'cse',
    'saved': now.toIso8601String(),
    'items': [
      {'body': 'Lab at 9'}
    ]
  });
  test('Offline reading requires the same account and academic scope', () {
    expect(AcademicCache.decode(snapshot, 'a', 'cse', now), hasLength(1));
    expect(AcademicCache.decode(snapshot, 'b', 'cse', now), isEmpty);
    expect(AcademicCache.decode(snapshot, 'a', 'ece', now), isEmpty);
  });
  test('Offline reader rejects expired and future-dated snapshots', () {
    expect(
        AcademicCache.decode(
            snapshot, 'a', 'cse', now.add(const Duration(days: 1))),
        isEmpty);
    expect(
        AcademicCache.decode(
            snapshot, 'a', 'cse', now.subtract(const Duration(minutes: 1))),
        isEmpty);
  });
  test('Compact unread rows retain routing without rendering empty messages',
      () {
    for (final target in [
      '/mentor/dashboard',
      '/mentorship',
      '/mentorship/common',
      '/tnp',
      '/academics',
      '/clubs/abc'
    ]) {
      final row = {
        'id': 'one',
        'user_id': 'u',
        'target_route': target,
        'created_at': now.toIso8601String()
      };
      final n = NotificationModel.fromDatabaseJson(row);
      expect(n.badgeOnly, isTrue);
      expect(n.effectiveRoute, target);
      expect(n.copyWith(isRead: true).badgeOnly, isTrue);
      expect(
          NotificationModel.fromDatabaseJson(
              {...row, 'title': 'Test', 'body': 'Message'}).badgeOnly,
          isFalse);
    }
  });
}
