import 'dart:async';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:college_buddy/features/auth/data/google_sign_in.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/router/app_router.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/auth/data/auth_repository.dart';
import 'package:college_buddy/features/auth/presentation/screens/login_screen.dart';
import 'package:college_buddy/features/auth/presentation/screens/create_password_screen.dart';
import 'package:college_buddy/features/auth/presentation/widgets/role_login_form.dart';
import 'package:college_buddy/features/auth/presentation/mobile_auth_links.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockRoute extends Mock implements GoRouterState {}

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockProfileRepository extends Mock implements ProfileRepository {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  late MockSupabaseClient mockSupabase;
  late MockGoTrueClient mockAuth;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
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

  testWidgets(
      'College Google sign-in requests the registered app callback '
      'and opens the authorize URL externally', (tester) async {
    const callback = 'collegebuddy://login-callback/';
    const authorizeUrl = 'https://auth.example/authorize?provider=google';
    final container = ProviderContainer(overrides: [
      supabaseClientProvider.overrideWithValue(mockSupabase),
    ]);
    addTearDown(container.dispose);
    when(() => mockAuth.getOAuthSignInUrl(
          provider: OAuthProvider.google,
          queryParams: const {'prompt': 'select_account'},
          redirectTo: callback,
        )).thenAnswer((_) async => const OAuthResponse(
          provider: OAuthProvider.google,
          url: authorizeUrl,
        ));
    Uri? launched;
    await container.read(authRepositoryProvider).signInWithCollegeGoogle(
        launch: (uri) async {
      launched = uri;
      return true;
    });
    verify(() => mockAuth.getOAuthSignInUrl(
          provider: OAuthProvider.google,
          queryParams: const {'prompt': 'select_account'},
          redirectTo: callback,
        )).called(1);
    expect(launched?.toString(), authorizeUrl);
    expect(await GoogleSignIn.takePending(), isTrue);
    await expectLater(
        container
            .read(authRepositoryProvider)
            .signInWithCollegeGoogle(launch: (_) async => false),
        throwsA(isA<GoogleLaunchFailure>()));
    expect(await GoogleSignIn.takePending(), isFalse);
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.android, TargetPlatform.iOS}));

  Future<GoRouter> start(WidgetTester tester, Stream<Uri> links,
      {bool google = false}) async {
    late GoRouter router;
    final profiles = MockProfileRepository();
    if (google) {
      when(() => profiles.getProfile('new-user')).thenAnswer((_) async =>
          const ProfileModel(
              id: 'new-user', email: 'student@students.vnit.ac.in'));
      when(() => profiles.getDepartments()).thenAnswer((_) async => []);
    } else {
      when(() => profiles.getProfile('new-user'))
          .thenThrow(StateError('Profile not ready'));
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        mobileAuthLinksProvider.overrideWithValue(links),
        profileRepositoryProvider.overrideWithValue(profiles),
        effectiveUserRolesProvider
            .overrideWith((_) => const AsyncValue.loading()),
      ],
      child: Consumer(builder: (context, ref, _) {
        router = ref.watch(appRouterProvider);
        return MaterialApp.router(
          routerConfig: router,
          builder: (context, child) =>
              MobileAuthLinks(router: router, child: child!),
        );
      }),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  test('Google errors are safe and cancellation is silent', () {
    expect(GoogleSignIn.collegeEmail('student@students.vnit.ac.in'), isTrue);
    expect(GoogleSignIn.collegeEmail('faculty@vnit.ac.in'), isTrue);
    expect(GoogleSignIn.collegeEmail('person@gmail.com'), isFalse);
    expect(GoogleSignIn.collegeEmail('admin@roles.collegebuddy.vnit'), isFalse);
    expect(GoogleSignIn.failure(const GoogleLaunchFailure()),
        GoogleSignIn.launchFailure);
    expect(
        GoogleSignIn.failure(TimeoutException('private')), contains('longer'));
    expect(GoogleSignIn.failure(AuthRetryableFetchException()),
        contains('internet'));
    expect(
        GoogleSignIn.webNotice(Uri.parse(
            'https://example.invalid/#error=access_denied&error_code=provider_error')),
        isNull);
    expect(
        GoogleSignIn.webNotice(Uri.parse(
            'https://example.invalid/?error=server_error&error_description=private')),
        GoogleSignIn.failed);
    for (final sep in ['?', '#', '#/login?']) {
      final params = GoogleSignIn.callbackParams(
          Uri.parse('https://example.invalid/${sep}error=access_denied'));
      expect(GoogleSignIn.callbackError(params), isNull);
    }
  });

  testWidgets(
      'Google cancellation and rejection never give email-link instructions',
      (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    await start(tester, links.stream);
    await GoogleSignIn.markStarted();
    links.add(Uri.parse('$mobileAuthCallback?error=access_denied'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await GoogleSignIn.markStarted();
    links.add(Uri.parse(
        '$mobileAuthCallback#error=server_error&error_description=private+domain+error'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(GoogleSignIn.collegeAccounts)),
        findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    await GoogleSignIn.markStarted();
    when(() => mockAuth.exchangeCodeForSession('failed'))
        .thenThrow(const AuthException('private'));
    links.add(Uri.parse('$mobileAuthCallback?code=failed'));
    await tester.pumpAndSettle();
    expect(find.text(GoogleSignIn.failed), findsOneWidget);
    expect(find.textContaining('newest email'), findsNothing);
  });

  for (final cold in [true, false]) {
    testWidgets(
        'Google callback opens onboarding without password setup (cold: $cold)',
        (tester) async {
      final links = StreamController<Uri>();
      final events = StreamController<AuthState>.broadcast();
      addTearDown(links.close);
      addTearDown(events.close);
      const user = User(
          id: 'new-user',
          appMetadata: {'provider': 'google'},
          userMetadata: {},
          email: 'student@students.vnit.ac.in',
          aud: 'authenticated',
          createdAt: '');
      final session =
          Session(accessToken: 'fixture', tokenType: 'bearer', user: user);
      User? current;
      when(() => mockAuth.onAuthStateChange).thenAnswer((_) => events.stream);
      when(() => mockAuth.currentUser).thenAnswer((_) => current);
      when(() => mockAuth.exchangeCodeForSession('google'))
          .thenAnswer((_) async {
        current = user;
        if (!cold) {
          events.add(AuthState(AuthChangeEvent.signedIn, session));
        }
        return AuthSessionUrlResponse(session: session, redirectType: null);
      });
      await GoogleSignIn.markStarted();
      final link = Uri.parse('$mobileAuthCallback?code=google');
      if (cold) links.add(link);
      final router = await start(tester, links.stream, google: true);
      if (!cold) links.add(link);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.onboarding);
      expect(find.byType(CreatePasswordScreen), findsNothing);
      verify(() => mockAuth.exchangeCodeForSession('google')).called(1);
    });
  }

  testWidgets('A personal Google account cannot continue to onboarding',
      (tester) async {
    const user = User(
        id: 'new-user',
        appMetadata: {'provider': 'google'},
        userMetadata: {},
        email: 'person@gmail.com',
        aud: 'authenticated',
        createdAt: '');
    when(() => mockAuth.currentUser).thenReturn(user);
    await start(tester, const Stream<Uri>.empty(), google: true);
    expect(find.text('College account required'), findsOneWidget);
    expect(find.text('Use another account'), findsOneWidget);
    expect(find.byType(CreatePasswordScreen), findsNothing);
  });

  for (final admin in [false, true]) {
    testWidgets(
        'Returning Google user routes directly to the correct dashboard (admin: $admin)',
        (tester) async {
      final user = User(
          id: 'new-user',
          appMetadata: admin
              ? const {'provider': 'google'}
              : const {
                  'provider': 'email',
                  'providers': ['email', 'google']
                },
          userMetadata: {},
          email: 'staff@vnit.ac.in',
          aud: 'authenticated',
          createdAt: '');
      when(() => mockAuth.currentUser).thenReturn(user);
      final profiles = MockProfileRepository();
      when(() => profiles.getProfile('new-user')).thenAnswer((_) async =>
          const ProfileModel(
              id: 'new-user', email: 'staff@vnit.ac.in', isOnboarded: true));
      final container = ProviderContainer(overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        profileRepositoryProvider.overrideWithValue(profiles),
        effectiveUserRolesProvider.overrideWithValue(AsyncData(admin
            ? devRolesStateFor(DevPreviewRole.admin)
            : const UserRolesState.empty())),
      ]);
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      addTearDown(router.dispose);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final state = MockRoute();
      when(() => state.uri).thenReturn(Uri.parse(AppRoutes.finishSignIn));
      expect(
          await router.configuration
              .topRedirect(tester.element(find.byType(MaterialApp)), state),
          admin ? AppRoutes.adminDashboard : AppRoutes.mainPage);
    });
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
        if (!coldStart) {
          events.add(AuthState(AuthChangeEvent.signedIn, session));
        }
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

  testWidgets('Compact login scrolls to admin fields with the keyboard open',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    // Use production font metrics when checking the compact viewport.
    await tester.runAsync(() async {
      for (final family in ['Inter', 'Jakarta']) {
        final loader = FontLoader(family)
          ..addFont(rootBundle.load('assets/fonts/$family.ttf'));
        await loader.load();
      }
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const LoginScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google').hitTestable(), findsOneWidget);
    final admin = find.byKey(const Key('adminLoginToggle'));
    await tester.ensureVisible(admin);
    await tester.tap(admin);
    await tester.pumpAndSettle();
    expect(find.byType(TextField).first.hitTestable(), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'example');
    tester.view.viewInsets = const FakeViewPadding(bottom: 236);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('Login').hitTestable(), findsOneWidget);
    expect(find.text('example'), findsOneWidget);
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
    expect(find.widgetWithText(AppButton, 'Sign In'), findsNothing);
    expect(find.text('Sign Up'), findsNothing);
    expect(
        find.widgetWithText(AppButton, 'Continue with Google'), findsOneWidget);
    // Admin / System login and ACM credit are anchored at the bottom.
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(
      tester.getTopLeft(find.byKey(const Key('adminLoginToggle'))).dy,
      greaterThan(screenHeight * 0.7),
    );
    // The role/admin tab never offers OAuth: role accounts stay password-only.
    expect(find.byType(RoleLoginForm), findsNothing);
    await tester.tap(find.byKey(const Key('adminLoginToggle')));
    await tester.pumpAndSettle();
    expect(find.byType(RoleLoginForm), findsOneWidget);
  });
}
