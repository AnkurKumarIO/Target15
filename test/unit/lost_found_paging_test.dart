import 'dart:convert';

import 'package:college_buddy/services/post_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Lost and Found includes posts, comments and likes after row 1000',
      () async {
    final db = SupabaseClient('https://test.invalid', 'demo',
        httpClient: MockClient((request) async {
      final params = request.url.queryParameters;
      final start = int.parse(params['offset']!);
      expect(params['limit'], '500');
      expect(params['order'], contains(','));
      final rows = List.generate(start < 1000 ? 500 : 1, (index) {
        final id = '${start + index}';
        return {
          'id': id,
          'post_id': id,
          'user_id': id,
          'user_name': 'Student',
          'created_at': '2026-01-01T00:00:00Z',
          'type': 'lost',
          'title': 'Keys',
          'description': 'Lost keys',
          'category': 'Other',
          'location': 'Campus',
          'text': 'Comment',
        };
      });
      return http.Response(jsonEncode(rows), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    addTearDown(db.dispose);
    final posts = await PostService(client: db, userId: 'me').loadPosts();
    expect(posts, hasLength(1001));
    expect(posts.last.id, '1000');
    expect(posts.last.comments.single.id, '1000');
    expect(posts.last.likedBy, ['1000']);
  });
}
