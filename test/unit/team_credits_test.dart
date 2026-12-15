import 'dart:convert';

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/about/team_credits.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('public team cache follows edits and an empty list clears old names',
      () async {
    SharedPreferences.setMockInitialValues({});
    final rows = <Map<String, dynamic>>[];
    final client = SupabaseClient('https://example.invalid', 'test-key',
        httpClient: MockClient((request) async {
      expect(request.url.path, '/rest/v1/app_team_credits');
      const id = 'credit-1';
      switch (request.method) {
        case 'POST':
          rows.add(
              {'id': id, ...jsonDecode(request.body) as Map<String, dynamic>});
        case 'PATCH':
          expect(request.url.queryParameters['id'], 'eq.$id');
          rows.single.addAll(jsonDecode(request.body) as Map<String, dynamic>);
        case 'DELETE':
          expect(request.url.queryParameters['id'], 'eq.$id');
          rows.clear();
      }
      return http.Response(
          jsonEncode(request.method == 'GET' ? rows : {'id': id}), 200,
          headers: {'content-type': 'application/json'}, request: request);
    }));
    addTearDown(client.dispose);
    final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(client)]);
    addTearDown(container.dispose);
    final repo = container.read(teamRepositoryProvider);
    await repo.save(
        const TeamCredit(name: 'Example', section: CreditSection.development));
    final first = (await repo.load()).single;
    expect(first.name, 'Example');
    await repo.save(TeamCredit(
        id: first.id,
        name: 'Edited',
        section: CreditSection.contributors,
        order: 5));
    await repo.load();
    final saved = (await repo.saved())!.single;
    expect(saved.name, 'Edited');
    expect(saved.order, 5);
    expect(saved.section, CreditSection.contributors);
    await repo.remove(saved.id!);
    expect(await repo.load(), isEmpty);
    expect(await repo.saved(), isEmpty);
  });
}
