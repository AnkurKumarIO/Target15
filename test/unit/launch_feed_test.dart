import 'dart:convert';
import 'dart:async';
import 'package:college_buddy/features/communities/data/communities_repository.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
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
    late String body;
    final db = SupabaseClient('https://test.invalid', 'demo',
        httpClient: MockClient((req) async {
      sent = req.url;
      body = req.body;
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
        after: first.single,
        currentUserId: 'me',
        studentYear: 2,
        clubId: 'club',
        kind: PostKind.event,
        date: DateTime(2026, 12, 26),
        search: 'AI, C++ & 50%');
    expect(sent.path, endsWith('/rpc/search_campus_posts'));
    expect(jsonDecode(body), {'p_query': 'AI, C++ & 50%'});
    expect(sent.queryParameters['or'], contains('id.lt.last'));
    expect(sent.queryParameters['audience'], contains('year_2'));
    expect(sent.queryParameters['club_id'], 'eq.club');
    expect(sent.queryParameters['kind'], 'eq.event');
    expect(sent.queryParametersAll['starts_at'], hasLength(2));
    expect(sent.queryParameters['select'], contains('mine:rsvps'));
    expect(sent.queryParameters['mine.user_id'], 'eq.me');
    await repo.getApprovedPosts(
        after: first.single, currentUserId: 'me', dashboard: true);
    expect(sent.queryParameters['or'], contains('id.lt.last'));
    expect(sent.queryParameters.containsKey('audience'), isFalse);
    expect(sent.queryParameters['order'], contains('id.desc'));
  });
  test(
      'Common feed search keeps its year and query when fetching older matches',
      () async {
    var calls = 0;
    final db = SupabaseClient('https://test.invalid', 'demo',
        httpClient: MockClient((request) async {
      calls++;
      expect(request.url.path, endsWith('/rpc/search_group_posts'));
      expect(jsonDecode(request.body), {
        'p_query': 'Orientation.pdf',
        'p_channel': 'mentor_year',
        'p_year': 2,
        'p_scope': null,
      });
      final order = request.url.queryParameters['order']!.split(',');
      expect(order, [startsWith('created_at.desc'), startsWith('id.desc')]);
      if (calls == 2) {
        expect(request.url.queryParameters['or'], contains('id.lt.row101'));
      }
      final size = int.parse(request.url.queryParameters['limit']!);
      final rows = List.generate(
          calls == 1 ? size : 1,
          (i) => {
                'id': 'row${calls == 1 ? 200 - i : 100}',
                'group_type': 'mentor_year',
                'mentor_year': 2,
                'author_id': 'mentor',
                'body': 'Welcome',
                'created_at': '2026-12-01T00:00:00Z',
              });
      return http.Response(jsonEncode(rows), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    addTearDown(db.dispose);
    final matches = await CommunitiesRepository(db).searchPosts(
        query: 'Orientation.pdf',
        type: GroupType.mentorYear,
        year: 2,
        cancelled: () => false);
    expect(calls, 2);
    expect(matches, hasLength(101));
    expect(matches.last.id, 'row100');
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
