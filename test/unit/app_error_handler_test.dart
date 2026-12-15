import 'dart:async';

import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/errors/connection_monitor.dart';
import 'package:college_buddy/features/adoption/data/adoption_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const private = 'private-server-detail';
  const fallback = 'Check My Posts before posting again.';
  test('unknown failures only display the action-specific fallback', () {
    for (final error in [
      Exception(private),
      const FormatException(private),
      const AuthException(private),
      const PostgrestException(
          message: private, details: private, hint: private),
      const StorageException(private),
      PlatformException(code: private, message: private),
    ]) {
      expect(AppErrorHandler.message(error, fallback), fallback);
    }
  });

  test(
      'known failures use safe messages and uncertain writes preserve guidance',
      () {
    expect(
        AppErrorHandler.message(
            const AuthException(private, statusCode: '429'), fallback),
        AppErrorHandler.limited);
    expect(
        AppErrorHandler.message(
            const PostgrestException(message: private, code: '42501'),
            fallback),
        'You don’t have permission to do this.');
    expect(
        AppErrorHandler.message(
            const PostgrestException(message: private, code: '23505'), fallback,
            duplicate: 'Already joined.'),
        'Already joined.');
    expect(AppErrorHandler.message(UploadIssue.tooLarge, fallback),
        AppErrorHandler.tooLarge);
    expect(AppErrorHandler.message(TimeoutException(private), fallback),
        AppErrorHandler.timeout);
    for (final error in [
      TimeoutException(private),
      http.ClientException(private)
    ]) {
      expect(
          AppErrorHandler.message(error, fallback, submission: true), fallback);
    }
  });

  testWidgets('connection recovery checks the origin without replaying writes',
      (tester) async {
    final requests = <http.Request>[];
    final url = Uri.parse('https://example.invalid/data');
    final client = ConnectionMonitor(MockClient((request) async {
      requests.add(request);
      if (requests.length == 1) throw http.ClientException(private);
      return http.Response('', 403);
    }), url);
    addTearDown(client.close);
    await expectLater(
        client.post(url, headers: {'Authorization': private}, body: private),
        throwsA(isA<http.ClientException>()));
    expect(client.disconnected.value, isTrue);
    await tester.pump(const Duration(seconds: 15));
    expect(client.disconnected.value, isFalse);
    await tester.pump(const Duration(seconds: 30));
    expect(requests.map((r) => r.method), ['POST', 'HEAD']);
    expect(requests.last.url, Uri.parse(url.origin));
    expect(requests.last.headers.containsKey('Authorization'), isFalse);
    expect(requests.last.body, isEmpty);
  });

  test('failed registration reports never substitute preview data', () async {
    final client = SupabaseClient('https://example.invalid', 'test-key',
        httpClient: MockClient((request) async => http.Response(
            '{"message":"private","code":"42501"}', 403,
            request: request,
            reasonPhrase: 'Forbidden',
            headers: {'content-type': 'application/json'})));
    addTearDown(client.dispose);
    final repo = AdoptionRepository(client);
    for (final call in [
      () => repo.getClassSummary('abc'),
      repo.getAllClassSummaries,
      () => repo.getClassStudents('abc')
    ]) {
      await expectLater(call(), throwsA(isA<PostgrestException>()));
    }
    expect(
        await AdoptionRepository(client, preview: true).getClassStudents('abc'),
        isNotEmpty);
  });
}
