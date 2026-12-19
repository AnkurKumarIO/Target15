import 'package:college_buddy/core/router/app_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/presentation/screens/council_dashboard_screen.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/club_member_model.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/screens/role_picker_screen.dart';
import 'package:college_buddy/features/shell/presentation/screens/app_shell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockGoRouterState extends Mock implements GoRouterState {}

UserRolesState _multiRoleAdminState() {
  const uid = 'admin-dr-club-user';
  return UserRolesState(
    roles: const [
      UserRoleModel(id: 'r-stu', userId: uid, role: AppRole.student),
      UserRoleModel(id: 'r-adm', userId: uid, role: AppRole.admin),
      UserRoleModel(
        id: 'r-sc',
        userId: uid,
        role: AppRole.councilMember,
        portfolio: 'General Secretary (Male)',
        photoUrl:
            'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
      ),
      UserRoleModel(id: 'r-mnt', userId: uid, role: AppRole.studentMentor),
    ],
    deptCouncilRoles: [
      DeptCouncilMemberModel(
        id: 'dc-dr',
        departmentId: 'dept-cse',
        userId: uid,
        post: 'dr',
        canPost: true,
        canPostDeptNotices: true,
        canManageMembers: true,
        createdAt: DateTime(2026),
      ),
      DeptCouncilMemberModel(
        id: 'dc-cr',
        departmentId: 'dept-cse',
        userId: uid,
        post: 'cr',
        classId: 'cls-cse-3a',
        canPost: true,
        canManageMembers: false,
        createdAt: DateTime(2026),
      ),
    ],
    clubRoles: const [
      ClubMemberModel(
        id: 'cm-head',
        clubId: 'club-acm',
        userId: uid,
        role: 'head',
        canPost: true,
        canManageMembers: true,
      ),
    ],
  );
}

void main() {
  late _MockSupabaseClient mockSupabase;
  late _MockGoTrueClient mockAuth;
  late _MockProfileRepository mockProfiles;

  setUp(() {
    mockSupabase = _MockSupabaseClient();
    mockAuth = _MockGoTrueClient();
    mockProfiles = _MockProfileRepository();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.onAuthStateChange)
        .thenAnswer((_) => const Stream<AuthState>.empty());
  });

  test('hasMultipleDashboardsFor detects Admin paired with DR or Club Head', () {
    expect(
      hasMultipleDashboardsFor(devRolesStateFor(DevPreviewRole.admin)),
      isFalse,
    );
    expect(hasMultipleDashboardsFor(_multiRoleAdminState()), isTrue);
  });

  testWidgets('Router opens RolePicker for multi-role Admin and allows SC route',
      (tester) async {
    const user = User(
      id: 'admin-dr-club-user',
      appMetadata: {'provider': 'google'},
      userMetadata: {},
      email: 'bt25cse006@students.vnit.ac.in',
      aud: 'authenticated',
      createdAt: '',
    );
    when(() => mockAuth.currentUser).thenReturn(user);
    when(() => mockProfiles.getProfile(user.id)).thenAnswer(
      (_) async => const ProfileModel(
        id: 'admin-dr-club-user',
        email: 'bt25cse006@students.vnit.ac.in',
        rollNo: 'BT25CSE006',
        isOnboarded: true,
      ),
    );

    final multiRoles = _multiRoleAdminState();
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        profileRepositoryProvider.overrideWithValue(mockProfiles),
        effectiveUserRolesProvider.overrideWithValue(AsyncData(multiRoles)),
        currentUserRolesProvider.overrideWith((_) => Stream.value(multiRoles)),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    addTearDown(router.dispose);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final ctx = tester.element(find.byType(MaterialApp));

    final finishState = _MockGoRouterState();
    when(() => finishState.uri).thenReturn(Uri.parse(AppRoutes.finishSignIn));
    expect(
      await router.configuration.topRedirect(ctx, finishState),
      AppRoutes.rolePicker,
    );

    // Multi-role Admin + SC can access Council Dashboard & Approvals
    final councilState = _MockGoRouterState();
    when(() => councilState.uri)
        .thenReturn(Uri.parse(AppRoutes.councilDashboard));
    expect(await router.configuration.topRedirect(ctx, councilState), isNull);

    final approvalsState = _MockGoRouterState();
    when(() => approvalsState.uri)
        .thenReturn(Uri.parse(AppRoutes.councilApprovals));
    expect(await router.configuration.topRedirect(ctx, approvalsState), isNull);

    // Admin + DR can still access DR Dashboard and Admin Console
    final drState = _MockGoRouterState();
    when(() => drState.uri).thenReturn(Uri.parse(AppRoutes.drDashboard));
    expect(await router.configuration.topRedirect(ctx, drState), isNull);

    final adminState = _MockGoRouterState();
    when(() => adminState.uri).thenReturn(Uri.parse(AppRoutes.adminDashboard));
    expect(await router.configuration.topRedirect(ctx, adminState), isNull);
  });

  testWidgets('RolePickerScreen lists Admin alongside DR, SC, CR, Mentor, Club Head',
      (tester) async {
    final multiRoles = _multiRoleAdminState();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          currentUserRolesProvider
              .overrideWith((_) => Stream.value(multiRoles)),
        ],
        child: const MaterialApp(home: RolePickerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admin Console'), findsOneWidget);
    expect(find.text('Student Council'), findsOneWidget);
    expect(find.text('Department Representative'), findsOneWidget);
    expect(find.text('Class Representative'), findsOneWidget);
    expect(find.text('Student Mentor'), findsOneWidget);
    expect(find.text('Club Head'), findsOneWidget);
  });

  testWidgets(
      'AppShell Your Roles sheet preserves DR, SC, CR, Mentor, and Club Head for Admins',
      (tester) async {
    final multiRoles = _multiRoleAdminState();
    when(() => mockAuth.currentUser).thenReturn(null);

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/clubs', builder: (_, __) => const SizedBox()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/academics', builder: (_, __) => const SizedBox()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/home', builder: (_, __) => const SizedBox()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/sports', builder: (_, __) => const SizedBox()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/profile', builder: (_, __) => const SizedBox()),
            ]),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          rawUserRolesProvider.overrideWith((_) => AsyncData(multiRoles)),
          effectiveUserRolesProvider.overrideWith((_) => AsyncData(multiRoles)),
          unreadNotificationsCountProvider.overrideWith((_) => 0),
          hasUnreadClubsAnyProvider.overrideWith((_) => false),
          hasUnreadAcademicsAnyProvider.overrideWith((_) => false),
          hasUnreadLostFoundProvider.overrideWith((_) => false),
          hasUnreadSportsAnyProvider.overrideWith((_) => false),
          hasUnreadMentorshipProvider.overrideWith((_) => false),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Top-right Admin pill opens the "Your Roles" bottom sheet
    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Console'), findsOneWidget);
    expect(find.text('Council Dashboard'), findsOneWidget);
    expect(find.text('DR Dashboard'), findsOneWidget);
    expect(find.text('CR Dashboard'), findsOneWidget);
    expect(find.text('Mentor Dashboard'), findsOneWidget);
    expect(find.text('Club Head Dashboard'), findsOneWidget);
  });

  testWidgets('CouncilDashboardScreen stays accessible when SC member is also Admin',
      (tester) async {
    final multiRoles = _multiRoleAdminState();
    when(() => mockAuth.currentUser).thenReturn(null);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          effectiveUserRolesProvider.overrideWith((_) => AsyncData(multiRoles)),
          rawUserRolesProvider.overrideWith((_) => AsyncData(multiRoles)),
          overviewStatsProvider.overrideWith((_) async => const {
                'totalStudents': 100,
                'pendingApprovals': 0,
                'deptsMissingDr': 0,
                'clubsMissingHead': 0,
              }),
          allClassesSummaryProvider.overrideWith((_) async => const []),
          pendingApprovalsProvider.overrideWith((_) => Stream.value(const [])),
          notificationsControllerProvider
              .overrideWith((_) => Stream.value(const [])),
        ],
        child: const MaterialApp(home: CouncilDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Student Council'), findsOneWidget);
  });
}
