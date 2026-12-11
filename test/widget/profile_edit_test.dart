import 'package:college_buddy/core/router/app_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/profile/presentation/screens/onboarding_screen.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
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

  testWidgets(
      'Clicking Edit Academic Info in dev mode opens edit screen and saves changes',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        campusFeedProvider.overrideWith((ref) => Stream.value([])),
        pendingApprovalsProvider.overrideWith((ref) => Stream.value([])),
        unreadNotificationsCountProvider.overrideWith((ref) => 0),
        currentUserRolesProvider.overrideWith(
          (ref) => Stream.value(const UserRolesState.empty()),
        ),
      ],
    );
    addTearDown(container.dispose);

    // Log in using dev credentials
    container.read(devModeProvider.notifier).loginAsDev();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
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

    // Navigate to profile screen
    container.read(appRouterProvider).push(AppRoutes.profile);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    // Tap Edit Academic Info
    final editButton = find.text('Edit Academic Info');
    await tester.ensureVisible(editButton);
    await tester.pumpAndSettle();
    await tester.tap(editButton);
    await tester.pumpAndSettle();

    // Should open OnboardingScreen in edit mode with prefilled values
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('VNIT Test Student'), findsOneWidget);
    expect(find.text('BT21CSE001'), findsOneWidget);

    // Edit Full Name and Roll Number
    await tester.enterText(
      find.widgetWithText(TextFormField, 'VNIT Test Student'),
      'Updated Student',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'BT21CSE001'),
      'bt22ece099',
    );

    // Change Department to ECE
    await tester.tap(find.text('CSE - Computer Science and Engineering'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('ECE - Electronics and Communication Engineering').last,
    );
    await tester.pumpAndSettle();

    // Change Year to 2nd Year
    await tester.tap(find.text('3rd Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2nd Year').last);
    await tester.pumpAndSettle();

    // Select Section B
    final sectionField = find.byType(DropdownButtonFormField<ClassModel>);
    await tester.ensureVisible(sectionField);
    await tester.tap(sectionField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year 2 - Sec B').last);
    await tester.pumpAndSettle();

    // Save changes
    final saveButton = find.text('Save Changes');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(
      container.read(currentProfileProvider).value?.fullName,
      'Updated Student',
      reason: 'updateProfile should have updated currentProfileProvider',
    );
    expect(
      find.byType(ProfileScreen),
      findsOneWidget,
      reason:
          'Matches: ${container.read(appRouterProvider).routerDelegate.currentConfiguration.matches.map((m) => m.matchedLocation).toList()}, canPop: ${container.read(appRouterProvider).canPop()}, hasOnboarding: ${find.byType(OnboardingScreen).evaluate().length}, snackbars: ${find.byType(SnackBar).evaluate().length}',
    );
    expect(find.text('Updated Student'), findsOneWidget);
    expect(find.text('BT22ECE099'), findsOneWidget);
    expect(find.text('Electronics and Communication Engineering'), findsOneWidget);
    expect(find.text('2 Year'), findsOneWidget);
    expect(find.text('Year 2 - Sec B'), findsOneWidget);
  });
}
