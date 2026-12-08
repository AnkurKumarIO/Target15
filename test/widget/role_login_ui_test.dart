import 'dart:async';

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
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

  testWidgets(
      'LoginScreen defaults to Student, toggles to Role form, validates, and preserves Student text',
      (tester) async {
    await tester.pumpWidget(buildLoginApp());
    await tester.pumpAndSettle();

    // Student is default selected with original UI
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Role'), findsOneWidget);
    expect(find.text('Sign In'), findsNWidgets(2));
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.byType(RoleLoginForm), findsNothing);

    // Type into Student email field to verify it is preserved across toggles
    await tester.enterText(
      find.widgetWithText(TextFormField, 'student@students.vnit.ac.in'),
      'alice@students.vnit.ac.in',
    );

    // Switch to Role
    await tester.tap(find.text('Role'));
    await tester.pumpAndSettle();

    expect(find.byType(RoleLoginForm), findsOneWidget);
    expect(find.text('Enter ID'), findsOneWidget);
    expect(find.text('Enter Password'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Login'), findsOneWidget);

    // Password field starts obscured and toggles visibility
    final passwordFieldFinder =
        find.widgetWithText(TextField, 'Enter your password');
    expect(tester.widget<TextField>(passwordFieldFinder).obscureText, isTrue);

    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(passwordFieldFinder).obscureText, isFalse);

    // Empty submit fails validation
    final loginBtn = find.widgetWithText(FilledButton, 'Login');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('ID is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    // Invalid ID character fails validation without calling Supabase
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter your ID'),
      'bad@id',
    );
    await tester.enterText(passwordFieldFinder, 'sample-pass');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'ID can only contain letters, digits, hyphens (-), and underscores (_)',
      ),
      findsOneWidget,
    );
    verifyNever(
      () => mockAuth.signInWithPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );

    // Switch back to Student -> restores Student form and typed email
    await tester.tap(find.text('Student'));
    await tester.pumpAndSettle();

    expect(find.byType(RoleLoginForm), findsNothing);
    expect(find.text('alice@students.vnit.ac.in'), findsOneWidget);

    // Switch back to Role -> nothing sensitive preserved
    await tester.tap(find.text('Role'));
    await tester.pumpAndSettle();
    expect(find.text('bad@id'), findsNothing);
    expect(find.text('sample-pass'), findsNothing);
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

    await tester.tap(find.text('Role'));
    await tester.pumpAndSettle();

    final idFieldFinder = find.widgetWithText(TextField, 'Enter your ID');
    final passwordFieldFinder =
        find.widgetWithText(TextField, 'Enter your password');
    final loginBtn = find.byType(FilledButton);

    await tester.enterText(idFieldFinder, '  Sample_01  ');
    await tester.enterText(passwordFieldFinder, 'wrong-password');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pump();

    // Loading state: spinner shown, button & fields disabled
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<FilledButton>(loginBtn).onPressed, isNull);
    expect(tester.widget<TextField>(idFieldFinder).enabled, isFalse);
    expect(tester.widget<TextField>(passwordFieldFinder).enabled, isFalse);

    // Complete with AuthException -> generic "Invalid ID or password"
    completer.completeError(const AuthException('User not found'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid ID or password'), findsOneWidget);
    expect(find.text('User not found'), findsNothing);
    expect(tester.widget<TextField>(idFieldFinder).enabled, isTrue);
    expect(tester.widget<TextField>(passwordFieldFinder).enabled, isTrue);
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

    await tester.tap(find.text('Role'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Enter your ID'),
      'sample_02',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Enter your password'),
      'sample-password',
    );

    final loginBtn = find.byType(FilledButton);
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('Check your connection'), findsOneWidget);
    expect(find.text('Invalid ID or password'), findsNothing);
  });

  testWidgets('LoginScreen and RoleLoginForm render cleanly in dark theme',
      (tester) async {
    await tester.pumpWidget(buildLoginApp(theme: AppTheme.darkTheme));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Role'));
    await tester.pumpAndSettle();

    expect(find.byType(RoleLoginForm), findsOneWidget);
    expect(find.text('Enter ID'), findsOneWidget);
    expect(find.text('Enter Password'), findsOneWidget);
  });
}
