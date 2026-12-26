import 'dart:async';

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/auth_repository.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/data/role_id_mapper.dart';
import 'package:college_buddy/features/auth/presentation/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  group('RoleIdMapper', () {
    test('maps valid IDs with letters, digits, hyphens, and underscores', () {
      expect(
        RoleIdMapper.toEmail('sample_id-01'),
        'sample_id-01@${RoleIdMapper.roleDomain}',
      );
      expect(RoleIdMapper.validate('sample_id-01'), isNull);
    });

    test('trims whitespace and converts uppercase to lowercase', () {
      expect(
        RoleIdMapper.toEmail('  Sample_ID-99  '),
        'sample_id-99@${RoleIdMapper.roleDomain}',
      );
      expect(RoleIdMapper.validate('  Sample_ID-99  '), isNull);
    });

    test('rejects empty input and invalid characters', () {
      for (final invalid in [
        '',
        '   ',
        'user@domain',
        'user.name',
        'user name',
        'user/name',
        'user!1',
      ]) {
        expect(RoleIdMapper.validate(invalid), isNotNull);
        expect(() => RoleIdMapper.toEmail(invalid), throwsFormatException);
      }
    });
  });

  group('AuthRepository & AuthController role vs student sign-in', () {
    late _MockSupabaseClient mockSupabase;
    late _MockGoTrueClient mockAuth;
    late ProviderContainer container;

    setUp(() {
      mockSupabase = _MockSupabaseClient();
      mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(null);
      when(() => mockAuth.onAuthStateChange).thenAnswer(
        (_) => const Stream<AuthState>.empty(),
      );

      container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('Student sign-in still rejects non-VNIT emails', () async {
      final repo = container.read(authRepositoryProvider);

      await expectLater(
        repo.signInWithPassword(
          email: 'outsider@gmail.com',
          password: 'Password123',
        ),
        throwsFormatException,
      );
      await expectLater(
        repo.signInWithPassword(
          email: 'sample@${RoleIdMapper.roleDomain}',
          password: 'Password123',
        ),
        throwsFormatException,
      );

      verifyNever(
        () => mockAuth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    test('Role sign-in never triggers dev bypass and calls Supabase directly',
        () async {
      when(
        () => mockAuth.signInWithPassword(
          email: 'testuser@${RoleIdMapper.roleDomain}',
          password: 'mock-only-input',
        ),
      ).thenAnswer((_) async => AuthResponse());

      final controller = container.read(authControllerProvider.notifier);
      final result = await controller.signInWithRoleId(
        'TestUser',
        'mock-only-input',
      );

      expect(result, isTrue);
      expect(container.read(devModeProvider), isFalse);
      verify(
        () => mockAuth.signInWithPassword(
          email: 'testuser@${RoleIdMapper.roleDomain}',
          password: 'mock-only-input',
        ),
      ).called(1);
    });

    test('roleLoginErrorMessage distinguishes network vs auth errors', () {
      expect(
        AuthController.roleLoginErrorMessage(
          AuthRetryableFetchException(message: 'Failed to fetch'),
        ),
        'Check your connection',
      );
      expect(
        AuthController.roleLoginErrorMessage(
          http.ClientException('Network failure'),
        ),
        'Check your connection',
      );
      expect(
        AuthController.roleLoginErrorMessage(
          TimeoutException('Timed out'),
        ),
        'Check your connection',
      );
      expect(
        AuthController.roleLoginErrorMessage(
          const AuthException('Invalid login credentials'),
        ),
        'Invalid ID or password',
      );
    });
  });
}
