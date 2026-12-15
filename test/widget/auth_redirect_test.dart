import 'dart:async';
import 'package:college_buddy/core/router/app_router.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/auth/data/auth_repository.dart';
import 'package:college_buddy/features/auth/presentation/screens/login_screen.dart';
import 'package:college_buddy/features/auth/presentation/screens/create_password_screen.dart';
import 'package:college_buddy/features/auth/presentation/widgets/role_login_form.dart';
import 'package:college_buddy/features/auth/presentation/android_auth_links.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockProfileRepository extends Mock implements ProfileRepository {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  late MockSupabaseClient mockSupabase;
  late MockGoTrueClient mockAuth;

  setUp(() {
    mockSupabase = MockSupabaseClient();
    mockAuth = MockGoTrueClient();

    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);
    when(() => mockAuth.onAuthStateChange).thenAnswer(
      (_) => const Stream<AuthState>.empty(),
    );
  });

  testWidgets('Android sign-up requests the registered app callback',
      (tester) async {
    const email = 'student@students.vnit.ac.in';
    const callback = 'collegebuddy://login-callback/';
    final container = ProviderContainer(overrides: [
      supabaseClientProvider.overrideWithValue(mockSupabase),
    ]);
    addTearDown(container.dispose);
    when(() => mockAuth.signInWithOtp(
          email: email,
          shouldCreateUser: true,
          emailRedirectTo: callback,
        )).thenAnswer((_) async {});

    await container.read(authRepositoryProvider).sendMagicLink(email: email);

    verify(() => mockAuth.signInWithOtp(
          email: email,
          shouldCreateUser: true,
          emailRedirectTo: callback,
        )).called(1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('College Google sign-in requests the registered app callback '
      'and opens the authorize URL externally', (tester) async {
    const callback = 'collegebuddy://login-callback/';
    const authorizeUrl = 'https://auth.example/authorize?provider=google';
    final container = ProviderContainer(overrides: [
      supabaseClientProvider.overrideWithValue(mockSupabase),
    ]);
    addTearDown(container.dispose);
    when(() => mockAuth.getOAuthSignInUrl(
          provider: OAuthProvider.google,
          redirectTo: callback,
        )).thenAnswer((_) async => const OAuthResponse(
              provider: OAuthProvider.google,
              url: authorizeUrl,
            ));
    Uri? launched;
    await container
        .read(authRepositoryProvider)
        .signInWithCollegeGoogle(launch: (uri) async {
      launched = uri;
      return true;
    });
    verify(() => mockAuth.getOAuthSignInUrl(
          provider: OAuthProvider.google,
          redirectTo: callback,
        )).called(1);
    expect(launched?.toString(), authorizeUrl);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  Future<GoRouter> start(WidgetTester tester, Stream<Uri> links) async {
    late GoRouter router;
    final profiles = MockProfileRepository();
    when(() => profiles.getProfile('new-user'))
        .thenThrow(StateError('Profile not ready'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        androidAuthLinksProvider.overrideWithValue(links),
        profileRepositoryProvider.overrideWithValue(profiles),
        effectiveUserRolesProvider
            .overrideWith((_) => const AsyncValue.loading()),
      ],
      child: Consumer(builder: (context, ref, _) {
        router = ref.watch(appRouterProvider);
        return MaterialApp.router(
          routerConfig: router,
          builder: (context, child) =>
              AndroidAuthLinks(router: router, child: child!),
        );
      }),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  for (final coldStart in [true, false]) {
    testWidgets(
        'Verified sign-up opens password setup (cold start: $coldStart)',
        (tester) async {
      final links = StreamController<Uri>();
      addTearDown(links.close);
      final link = Uri.parse('collegebuddy://login-callback/?code=fixture');
      final session = Session(
          accessToken: 'fixture',
          tokenType: 'bearer',
          user: const User(
            id: 'new-user',
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: '',
          ));
      final events = StreamController<AuthState>.broadcast();
      addTearDown(events.close);
      when(() => mockAuth.onAuthStateChange).thenAnswer((_) => events.stream);
      User? user;
      when(() => mockAuth.currentUser).thenAnswer((_) => user);
      when(() => mockAuth.exchangeCodeForSession('fixture'))
          .thenAnswer((_) async {
        user = session.user;
        if (!coldStart)
          events.add(AuthState(AuthChangeEvent.signedIn, session));
        return AuthSessionUrlResponse(session: session, redirectType: null);
      });
      if (coldStart) links.add(link);
      final router = await start(tester, links.stream);
      if (!coldStart) {
        router.push('/otp?email=test%40students.vnit.ac.in');
        await tester.pumpAndSettle();
        expect(find.text('Check Your Email'), findsOneWidget);
        links.add(link);
        await tester.pumpAndSettle();
      }
      expect(find.byType(CreatePasswordScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(router.canPop(), isFalse);
      verify(() => mockAuth.exchangeCodeForSession('fixture')).called(1);
    });
  }

  testWidgets('Missing or rejected verification shows a retry message',
      (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    await start(tester, links.stream);
    links.add(Uri.parse('collegebuddy://login-callback/'));
    await tester.pumpAndSettle();
    expect(find.textContaining('without a verification code'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    when(() => mockAuth.exchangeCodeForSession('expired'))
        .thenThrow(const AuthException('expired'));
    links.add(Uri.parse('collegebuddy://login-callback/?code=expired'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in incomplete'), findsOneWidget);
    expect(find.byType(CreatePasswordScreen), findsNothing);
  });

  testWidgets('Unauthenticated user is redirected to LoginScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final router = ref.watch(appRouterProvider);
            return MaterialApp.router(
              routerConfig: router,
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify LoginScreen is shown
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('College Buddy'), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Sign In'), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Continue with College Google'),
        findsOneWidget);
    expect(find.text('or'), findsOneWidget);
    // The role/admin tab never offers OAuth: role accounts stay password-only.
    expect(find.byType(RoleLoginForm), findsNothing);
  });
}
