import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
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
      'LoginScreen defaults to Student, toggles to Role form, validates, and shows SnackBar',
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

    // Empty submit fails validation and does not show SnackBar
    final loginBtn = find.widgetWithText(FilledButton, 'Login');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('ID is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    expect(find.text('Role login coming soon'), findsNothing);

    // Non-empty submit shows "Role login coming soon" SnackBar
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter your ID'),
      'sample-id',
    );
    await tester.enterText(passwordFieldFinder, 'sample-pass');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('Role login coming soon'), findsOneWidget);

    // Switch back to Student -> restores Student form and typed email
    await tester.tap(find.text('Student'));
    await tester.pumpAndSettle();

    expect(find.byType(RoleLoginForm), findsNothing);
    expect(find.text('alice@students.vnit.ac.in'), findsOneWidget);

    // Switch back to Role -> nothing sensitive preserved
    await tester.tap(find.text('Role'));
    await tester.pumpAndSettle();
    expect(find.text('sample-id'), findsNothing);
    expect(find.text('sample-pass'), findsNothing);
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
