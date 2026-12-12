import 'dart:async';

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/data/role_id_mapper.dart';
import 'package:college_buddy/features/auth/presentation/screens/login_screen.dart';
import 'package:college_buddy/features/auth/presentation/widgets/role_login_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  late _MockSupabaseClient mockSupabase;
  late _MockGoTrueClient mockAuth;

  setUp(() {
    mockSupabase = _MockSupabaseClient();
    mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);
    when(() => mockAuth.onAuthStateChange).thenAnswer(
      (_) => const Stream<AuthState>.empty(),
    );
  });

  Widget buildLoginApp({ThemeData? theme}) {
    return ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        home: const LoginScreen(),
      ),
    );
  }

  /// Scrolls to and taps the admin toggle to expand the admin panel.
  Future<void> expandAdminPanel(WidgetTester tester) async {
    final toggleFinder = find.byKey(const Key('adminLoginToggle'));
    await tester.scrollUntilVisible(
      toggleFinder,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();
  }

  /// Scoped finders for widgets inside RoleLoginForm.
  Finder inRoleForm(Finder matcher) =>
      find.descendant(of: find.byType(RoleLoginForm), matching: matcher);

  testWidgets(
      'LoginScreen shows Sign In / Sign Up tabs and RoleLoginForm is hidden by default',
      (tester) async {
    await tester.pumpWidget(buildLoginApp());
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.byType(RoleLoginForm), findsNothing);
    expect(find.text('Admin / System login'), findsOneWidget);

    // Expand -> RoleLoginForm appears
    await expandAdminPanel(tester);
    expect(find.byType(RoleLoginForm), findsOneWidget);
    expect(find.text('Enter ID'), findsOneWidget);
    expect(find.text('Enter Password'), findsOneWidget);
    expect(inRoleForm(find.widgetWithText(FilledButton, 'Login')), findsOneWidget);

    // Collapse -> RoleLoginForm disappears
    await tester.tap(find.byKey(const Key('adminLoginToggle')));
    await tester.pumpAndSettle();
    expect(find.byType(RoleLoginForm), findsNothing);
  });

  testWidgets(
      'RoleLoginForm validates fields and toggles password visibility',
      (tester) async {
    await tester.pumpWidget(buildLoginApp());
    await tester.pumpAndSettle();
    await expandAdminPanel(tester);

    final passwordField =
        inRoleForm(find.widgetWithText(TextField, 'Enter your password'));
    final visibilityIcon =
        inRoleForm(find.byIcon(Icons.visibility_off_outlined));
    final loginBtn = inRoleForm(find.widgetWithText(FilledButton, 'Login'));

    // Password starts obscured
    expect(tester.widget<TextField>(passwordField).obscureText, isTrue);

    // Toggle visibility - scroll to icon first
    await tester.scrollUntilVisible(
      visibilityIcon,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(visibilityIcon);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(passwordField).obscureText, isFalse);

    // Empty submit fails validation
    await tester.scrollUntilVisible(
      loginBtn,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();
    expect(find.text('ID is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    // Invalid ID fails validation, Supabase never called
    await tester.enterText(
      inRoleForm(find.widgetWithText(TextFormField, 'Enter your ID')),
      'bad@id',
    );
    await tester.enterText(passwordField, 'sample-pass');
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(
      find.text(
          'ID can only contain letters, digits, hyphens (-), and underscores (_)'),
      findsOneWidget,
    );
    verifyNever(() => mockAuth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ));
  });

  testWidgets(
      'RoleLoginForm shows loading/disabled state during auth and generic error on failure',
      (tester) async {
    final completer = Completer<AuthResponse>();
    when(
      () => mockAuth.signInWithPassword(
        email: 'sample_01@${RoleIdMapper.roleDomain}',
        password: 'wrong-password',
      ),
    ).thenAnswer((_) => completer.future);

    await tester.pumpWidget(buildLoginApp());
    await tester.pumpAndSettle();
    await expandAdminPanel(tester);

    final idField =
        inRoleForm(find.widgetWithText(TextField, 'Enter your ID'));
    final passwordField =
        inRoleForm(find.widgetWithText(TextField, 'Enter your password'));
    // Find the login FilledButton by type scoped to RoleLoginForm
    final loginBtn = inRoleForm(find.byType(FilledButton));

    await tester.enterText(idField, '  Sample_01  ');
    await tester.enterText(passwordField, 'wrong-password');
    await tester.scrollUntilVisible(
      loginBtn,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(loginBtn);
    await tester.pump();

    // Loading state
    expect(inRoleForm(find.byType(CircularProgressIndicator)), findsOneWidget);
    expect(tester.widget<FilledButton>(loginBtn).onPressed, isNull);
    expect(tester.widget<TextField>(idField).enabled, isFalse);
    expect(tester.widget<TextField>(passwordField).enabled, isFalse);

    // Complete with error -> shows generic message
    completer.completeError(const AuthException('User not found'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid ID or password'), findsOneWidget);
    expect(find.text('User not found'), findsNothing);
    expect(tester.widget<TextField>(idField).enabled, isTrue);
    expect(tester.widget<TextField>(passwordField).enabled, isTrue);
  });

  testWidgets('RoleLoginForm shows connection message on network error',
      (tester) async {
    when(
      () => mockAuth.signInWithPassword(
        email: 'sample_02@${RoleIdMapper.roleDomain}',
        password: 'sample-password',
      ),
    ).thenThrow(AuthRetryableFetchException(message: 'Failed to fetch'));

    await tester.pumpWidget(buildLoginApp());
    await tester.pumpAndSettle();
    await expandAdminPanel(tester);

    await tester.enterText(
      inRoleForm(find.widgetWithText(TextField, 'Enter your ID')),
      'sample_02',
    );
    await tester.enterText(
      inRoleForm(find.widgetWithText(TextField, 'Enter your password')),
      'sample-password',
    );

    final loginBtn = inRoleForm(find.widgetWithText(FilledButton, 'Login'));
    await tester.scrollUntilVisible(
      loginBtn,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('Check your connection'), findsOneWidget);
    expect(find.text('Invalid ID or password'), findsNothing);
  });

  testWidgets('LoginScreen and RoleLoginForm render cleanly in dark theme',
      (tester) async {
    await tester.pumpWidget(buildLoginApp(theme: AppTheme.darkTheme));
    await tester.pumpAndSettle();
    await expandAdminPanel(tester);

    expect(find.byType(RoleLoginForm), findsOneWidget);
    expect(find.text('Enter ID'), findsOneWidget);
    expect(find.text('Enter Password'), findsOneWidget);
  });

  testWidgets(
      'LoginScreen only shows Club dev login and hides all other dev login accounts',
      (tester) async {
    await tester.pumpWidget(buildLoginApp());
    await tester.pumpAndSettle();

    expect(
      find.text('Dev Club Head Login ($devClubHeadEmail)'),
      findsOneWidget,
    );
    expect(find.text('Dev Core Member Login'), findsOneWidget);
    expect(find.text('Dev Login (Test Account)'), findsNothing);
    expect(find.textContaining('Dev CR Login'), findsNothing);
    expect(find.textContaining('Dev Sports Sec Login'), findsNothing);
  });
}
