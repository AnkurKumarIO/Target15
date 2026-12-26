import 'package:college_buddy/features/profile/presentation/screens/section_screen.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/cr/presentation/screens/cr_sections_screen.dart';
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
  bool multiple = false;
  bool noSections = false;
  String? initialSection;
  String? decision;
  Map<String, dynamic>? latest;

  @override
  Future<Map<String, dynamic>?> latestSectionRequest(String userId) async =>
      latest;

  @override
  Future<String> chooseSection(String classId, {required bool initial}) async {
    if (initial) {
      initialSection = classId;
      return 'assigned';
    }
    latest = {
      'id': 'request-1',
      'requested_class': classId,
      'status': 'pending',
      'classes': {'section': 'B'}
    };
    return 'pending';
  }

  @override
  Future<void> decideSection(String id, String action) async {
    decision = action;
    latest = null;
  }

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
      noSections
          ? []
          : [
              if (multiple)
                const ClassModel(
                    id: 'cls-cse-2b',
                    departmentId: 'dept-cse',
                    year: 2,
                    section: 'B'),
              const ClassModel(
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
    const message = 'Profile details are locked after onboarding.';
    expect(find.text(message), findsNothing);
    await tester.tap(find.byTooltip(message));
    await tester.pumpAndSettle();
    expect(
      find.text(message),
      findsOneWidget,
    );

    expect(find.text('Saved Items'), findsNothing);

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
      appMetadata: <String, dynamic>{'provider': 'google'},
      userMetadata: <String, dynamic>{},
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

  for (final mode in ['single', 'multiple', 'unconfigured']) {
    testWidgets('Onboarding section selection for $mode cohort',
        (tester) async {
      const incompleteProfile = ProfileModel(
        id: 'student-1',
        email: 'ananya@students.vnit.ac.in',
        isOnboarded: false,
      );
      final repo = _FakeProfileRepository(incompleteProfile)
        ..multiple = mode == 'multiple'
        ..noSections = mode == 'unconfigured';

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
      await tester
          .tap(find.text('CSE - Computer Science and Engineering').last);
      await tester.pumpAndSettle();

      // Select Year
      await tester.ensureVisible(find.byType(DropdownButtonFormField<int>));
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2nd Year').last);
      await tester.pumpAndSettle();

      if (mode == 'multiple') {
        await tester.ensureVisible(find.text('Complete Onboarding'));
        await tester.tap(find.text('Complete Onboarding'));
        await tester.pumpAndSettle();
        expect(repo.lastUpdatedProfile, isNull);
        expect(find.text('Please select your section'), findsOneWidget);
        final field = find.byType(DropdownButtonFormField<ClassModel>);
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Section B').last);
        await tester.pumpAndSettle();
      }
      if (mode == 'unconfigured') {
        expect(find.textContaining('No sections have been set up'),
            findsOneWidget);
      }
      await tester.ensureVisible(find.text('Complete Onboarding'));
      await tester.tap(find.text('Complete Onboarding'));
      await tester.pumpAndSettle();

      expect(repo.lastUpdatedProfile, isNotNull);
      expect(repo.lastUpdatedProfile!.isOnboarded, isTrue);
      expect(repo.lastUpdatedProfile!.departmentId, 'dept-cse');
      expect(repo.lastUpdatedProfile!.year, 2);
      expect(
          repo.lastUpdatedProfile!.classId,
          mode == 'unconfigured'
              ? null
              : mode == 'single'
                  ? 'cls-cse-2a'
                  : 'cls-cse-2b');
    });
  }

  testWidgets(
      'Returning student must confirm a section without editing profile',
      (tester) async {
    const profile = ProfileModel(
        id: 'student-1',
        email: 'a@students.vnit.ac.in',
        isOnboarded: true,
        fullName: 'A',
        departmentId: 'dept-cse',
        year: 2,
        department: dept);
    final repo = _FakeProfileRepository(profile);
    final client = _MockSupabaseClient();
    final auth = _MockGoTrueClient();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(const User(
        id: 'student-1',
        appMetadata: {'provider': 'google'},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '',
        email: 'a@students.vnit.ac.in'));
    when(() => auth.onAuthStateChange)
        .thenAnswer((_) => const Stream<AuthState>.empty());
    final container = ProviderContainer(overrides: [
      supabaseClientProvider.overrideWithValue(client),
      activeDashboardProvider.overrideWith((_) => AppRoutes.profileView),
      profileRepositoryProvider.overrideWithValue(repo),
      currentProfileProvider
          .overrideWith((ref) => CurrentProfileNotifier(repo, profile.id)),
      effectiveUserRolesProvider.overrideWithValue(const AsyncData(roles)),
      rawUserRolesProvider.overrideWithValue(const AsyncData(roles)),
      campusFeedProvider.overrideWith((_) => Stream.value(const [])),
      pendingApprovalsProvider.overrideWith((_) => Stream.value(const [])),
      notificationsControllerProvider
          .overrideWith((_) => Stream.value(const [])),
      unreadNotificationsCountProvider.overrideWithValue(0),
    ]);
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    router.go(AppRoutes.profileView);
    await tester.pumpAndSettle();
    expect(find.byType(SectionScreen), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.text('Confirm section'));
    await tester.pumpAndSettle();
    expect(repo.initialSection, cls.id);
    expect(repo.lastUpdatedProfile, isNull);
    expect(container.read(sectionRequiredProvider), isFalse);
    expect(find.byType(SectionScreen), findsNothing);
  });

  testWidgets(
      'Request and withdraw a section correction without changing the profile',
      (tester) async {
    final repo = _FakeProfileRepository(onboardedProfile)..multiple = true;
    await tester.pumpWidget(ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          currentProfileProvider
              .overrideWith((_) => CurrentProfileNotifier(repo, 'student-1')),
        ],
        child: const MaterialApp(
            home:
                Scaffold(body: SectionCorrection(profile: onboardedProfile)))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request section change'));
    await tester.pumpAndSettle();
    expect(find.text('Request section A'), findsNothing);
    await tester.tap(find.text('Request section B'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Awaiting CR approval'), findsOneWidget);
    expect(repo.lastUpdatedProfile, isNull);
    await tester.tap(find.text('Withdraw request'));
    await tester.pumpAndSettle();
    expect(repo.decision, 'cancelled');
  });

  testWidgets('CR sees missing students and confirms the requested move',
      (tester) async {
    final repo = _FakeProfileRepository(onboardedProfile);
    await tester.pumpWidget(ProviderScope(overrides: [
      profileRepositoryProvider.overrideWithValue(repo),
      canManageSectionsProvider.overrideWithValue(true),
      currentUserProvider.overrideWithValue(null),
      notificationsControllerProvider
          .overrideWith((_) => Stream.value(const [])),
      crSectionInboxProvider.overrideWith((_) async => const SectionInbox(
            missing: [
              {
                'name': 'Missing student',
                'roll': '101',
                'year': 2,
                'department': 'CSE'
              }
            ],
            requests: [
              {
                'id': 'request-1',
                'name': 'Ananya',
                'roll': '102',
                'department': 'CSE',
                'year': 2,
                'from': 'A',
                'to': 'B'
              }
            ],
          )),
    ], child: const MaterialApp(home: CrSectionsScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Missing sections (1)'), findsOneWidget);
    expect(find.textContaining('Missing student'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(repo.decision, isNull);
    await tester.tap(find.text('Approve').last);
    await tester.pumpAndSettle();
    expect(repo.decision, 'approved');
  });
}
