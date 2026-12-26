import 'dart:convert';

import 'package:college_buddy/features/communities/data/communities_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Search continues past 100 existing members and stays in the club',
      () async {
    final offsets = <int>[];
    final db = SupabaseClient('https://test.invalid', 'demo',
        httpClient: MockClient((request) async {
      final params = request.url.queryParameters;
      expect(params['club_id'], 'eq.club');
      expect(params['profiles.or'], contains('roll_no.ilike.*bt25*'));
      expect(params['select'], contains('!inner'));
      expect(params['order'], startsWith('user_id.asc'));
      final offset = int.parse(params['offset']!);
      offsets.add(offset);
      final rows = List.generate(offset == 0 ? 100 : 1, (i) => {
            'user_id': '${offset + i}',
            'profiles': {'roll_no': 'BT25${offset + i}'},
          });
      return http.Response(jsonEncode(rows), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    addTearDown(db.dispose);
    final hits = await CommunitiesRepository(db).searchClubFollowers(
      'club',
      query: ' BT25 ',
      existingMemberIds: {for (var i = 0; i < 100; i++) '$i'},
    );
    expect(offsets, [0, 100]);
    expect(hits.single['user_id'], '100');
  });
}
