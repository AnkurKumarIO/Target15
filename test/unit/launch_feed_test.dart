import 'dart:convert';
import 'dart:async';
import 'package:college_buddy/core/services/retry_read.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Feed cursor handles timestamp ties and preserves student audience',
      () async {
    late Uri sent;
    final db = SupabaseClient('https://test.invalid', 'demo',
        httpClient: MockClient((req) async {
      sent = req.url;
      return http.Response(
          jsonEncode([
            {
              'id': 'last',
              'author_id': 'user',
              'totals': [
                {'count': 42}
              ],
              'mine': [
                {'user_id': 'me'}
              ]
            }
          ]),
          200,
          request: req,
          headers: {'content-type': 'application/json'});
    }));
    addTearDown(db.dispose);
    final repo = CampusFeedRepository(db);
    final first = await repo.getApprovedPosts(
        studentYear: 2, currentUserId: 'me', kind: PostKind.event);
    expect(sent.queryParameters['audience'], contains('year_2'));
    expect(sent.queryParameters['audience'], isNot(contains('specific_dr')));
    expect(sent.queryParameters['limit'], '20');
    expect(sent.queryParameters['mine.user_id'], 'eq.me');
    expect(first.single.rsvpCount, 42);
    expect(first.single.isRsvped, isTrue);
    await repo.getApprovedPosts(
        after: first.single, currentUserId: 'me', dashboard: true);
    expect(sent.queryParameters['or'], contains('id.lt.last'));
    expect(sent.queryParameters.containsKey('audience'), isFalse);
    expect(sent.queryParameters['order'], contains('id.desc'));
  });
  test('Read retries are bounded and never repeat an access denial', () async {
    int n = 0;
    await expectLater(
        retryRead<void>(() async {
          n++;
          throw TimeoutException('timeout');
        }, base: Duration.zero),
        throwsA(isA<TimeoutException>()));
    expect(n, 3);
    await expectLater(retryRead<void>(() async {
      n++;
      throw StateError('denied');
    }), throwsStateError);
    expect(n, 4);
  });
}
