import 'package:college_buddy/core/router/app_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/profile/presentation/screens/onboarding_screen.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository(this._profile);

  final ProfileModel _profile;
  ProfileModel? lastUpdatedProfile;

  @override
  Future<ProfileModel?> getProfile(String userId) async => _profile;

  @override
  Future<List<DepartmentModel>> getDepartments() async => const [
        DepartmentModel(
          id: 'dept-cse',
          name: 'Computer Science and Engineering',
          code: 'CSE',
        ),
      ];

  @override
  Future<List<ClassModel>> getClassesByDepartmentAndYear({
    required String departmentId,
    required int year,
  }) async =>
      const [
        ClassModel(
          id: 'cls-cse-2a',
          departmentId: 'dept-cse',
          year: 2,
          section: 'A',
        ),
      ];

  @override
  Future<ProfileModel> updateProfile(ProfileModel profile) async {
    lastUpdatedProfile = profile;
    return profile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const dept = DepartmentModel(
    id: 'dept-cse',
    name: 'Computer Science and Engineering',
    code: 'CSE',
  );
  const cls = ClassModel(
    id: 'cls-cse-2a',
    departmentId: 'dept-cse',
    year: 2,
    section: 'A',
  );
  const onboardedProfile = ProfileModel(
    id: 'student-1',
    email: 'ananya@students.vnit.ac.in',
    fullName: 'Ananya Rao',
    rollNo: 'BT23CSE002',
    departmentId: 'dept-cse',
    year: 2,
    classId: 'cls-cse-2a',
    isOnboarded: true,
    department: dept,
    classModel: cls,
  );
  const roles = UserRolesState(
    roles: [
      UserRoleModel(id: 'r-1', userId: 'student-1', role: AppRole.student),
    ],
  );

  testWidgets('ProfileScreen displays all entered details with no edit options',
      (tester) async {
    final repo = _FakeProfileRepository(onboardedProfile);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              repo,
              'student-1',
              userEmail: onboardedProfile.email,
            ),
          ),
          effectiveUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          rawUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          campusFeedProvider.overrideWith((ref) => Stream.value(const [])),
          pendingApprovalsProvider
              .overrideWith((ref) => Stream.value(const [])),
          unreadNotificationsCountProvider.overrideWith((ref) => 0),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Entered details & role badges are visible
    expect(find.text('Ananya Rao'), findsOneWidget);
    expect(find.text('ananya@students.vnit.ac.in'), findsOneWidget);
    expect(find.text('BT23CSE002'), findsOneWidget);
    expect(find.text('Computer Science and Engineering'), findsOneWidget);
    expect(find.text('2 Year'), findsOneWidget);
    expect(find.text('Year 2 - Sec A'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    expect(
      find.text('Profile details are locked after onboarding.'),
      findsOneWidget,
    );

    // No edit actions anywhere on ProfileScreen
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.byTooltip('Edit Profile'), findsNothing);
    expect(find.text('Edit Academic Info'), findsNothing);
  });

  testWidgets('SettingsScreen does not display Account, Roles, or View Profile',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          rawUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          campusFeedProvider.overrideWith((ref) => Stream.value(const [])),
          pendingApprovalsProvider
              .overrideWith((ref) => Stream.value(const [])),
          unreadNotificationsCountProvider.overrideWith((ref) => 0),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Account & Roles'), findsNothing);
    expect(find.text('Your Active Roles:'), findsNothing);
    expect(find.text('View Profile'), findsNothing);
    expect(find.text('View & Edit Profile'), findsNothing);
  });

  testWidgets('OnboardingScreen locks editing and warns user before submission',
      (tester) async {
    final repo =
        _FakeProfileRepository(onboardedProfile.copyWith(isOnboarded: false));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              repo,
              'student-1',
              userEmail: onboardedProfile.email,
            ),
          ),
        ],
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Complete Your Profile'), findsOneWidget);
    expect(find.text('Complete Onboarding'), findsOneWidget);
    expect(
      find.textContaining('cannot be changed once submitted'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Onboarded student navigating to /profile/edit is redirected to ProfileScreen',
      (tester) async {
    final mockSupabase = _MockSupabaseClient();
    final mockAuth = _MockGoTrueClient();
    const user = User(
      id: 'student-1',
      appMetadata: <String, dynamic>{},
      userMetadata: <String, dynamic>{'has_password': true},
      aud: 'authenticated',
      createdAt: '2026-01-01T00:00:00.000Z',
      email: 'ananya@students.vnit.ac.in',
    );
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(user);
    when(() => mockAuth.onAuthStateChange)
        .thenAnswer((_) => const Stream<AuthState>.empty());

    final repo = _FakeProfileRepository(onboardedProfile);
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        profileRepositoryProvider.overrideWithValue(repo),
        currentProfileProvider.overrideWith(
          (ref) => CurrentProfileNotifier(
            repo,
            'student-1',
            userEmail: onboardedProfile.email,
          ),
        ),
        effectiveUserRolesProvider
            .overrideWith((ref) => const AsyncValue.data(roles)),
        rawUserRolesProvider
            .overrideWith((ref) => const AsyncValue.data(roles)),
        campusFeedProvider.overrideWith((ref) => Stream.value(const [])),
        pendingApprovalsProvider.overrideWith((ref) => Stream.value(const [])),
        unreadNotificationsCountProvider.overrideWith((ref) => 0),
      ],
    );
    addTearDown(container.dispose);

    // Let CurrentProfileNotifier.loadProfile() settle before initial route check.
    container.read(currentProfileProvider);
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    final router = container.read(appRouterProvider);
    router.go(AppRoutes.editProfile);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('OnboardingScreen allows submission without selecting a section',
      (tester) async {
    const incompleteProfile = ProfileModel(
      id: 'student-1',
      email: 'ananya@students.vnit.ac.in',
      isOnboarded: false,
    );
    final repo = _FakeProfileRepository(incompleteProfile);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              repo,
              'student-1',
              userEmail: incompleteProfile.email,
            ),
          ),
        ],
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Ananya Rao',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'BT23CSE002',
    );

    // Select Department
    await tester
        .ensureVisible(find.byType(DropdownButtonFormField<DepartmentModel>));
    await tester.tap(find.byType(DropdownButtonFormField<DepartmentModel>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSE - Computer Science and Engineering').last);
    await tester.pumpAndSettle();

    // Select Year
    await tester.ensureVisible(find.byType(DropdownButtonFormField<int>));
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2nd Year').last);
    await tester.pumpAndSettle();

    // Section dropdown appears marked optional, leave unselected and submit
    expect(find.text('Class / Section (Optional)'), findsOneWidget);
    await tester.ensureVisible(find.text('Complete Onboarding'));
    await tester.tap(find.text('Complete Onboarding'));
    await tester.pumpAndSettle();

    expect(repo.lastUpdatedProfile, isNotNull);
    expect(repo.lastUpdatedProfile!.isOnboarded, isTrue);
    expect(repo.lastUpdatedProfile!.departmentId, 'dept-cse');
    expect(repo.lastUpdatedProfile!.year, 2);
    expect(repo.lastUpdatedProfile!.classId, isNull);
  });
}
