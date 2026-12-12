import 'dart:async';

import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/data/communities_repository.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/dept_council_directory_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/dept_notices_feed_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/dr/data/dr_providers.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/dr/presentation/screens/dept_student_statistics_screen.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_dashboard_screen.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_department_council_tab.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_overview_tab.dart';
import 'package:college_buddy/features/dr/presentation/widgets/add_dept_post_sheet.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockCouncilRepository extends Mock implements CouncilRepository {}

class _MockCommunitiesRepository extends Mock implements CommunitiesRepository {}

void main() {
  late _MockSupabaseClient mockSupabase;
  late _MockGoTrueClient mockAuth;
  late _MockCouncilRepository mockCouncilRepo;

  setUp(() {
    mockSupabase = _MockSupabaseClient();
    mockAuth = _MockGoTrueClient();
    mockCouncilRepo = _MockCouncilRepository();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);
    when(() => mockAuth.onAuthStateChange).thenAnswer(
      (_) => const Stream<AuthState>.empty(),
    );
    when(() => mockCouncilRepo.searchUsers(any())).thenAnswer(
      (_) async => const [
        ProfileModel(
          id: 'stu-pick-1',
          email: 'bt25cse055@students.vnit.ac.in',
          fullName: 'Kiran Deshpande',
          rollNo: 'BT25CSE055',
          departmentId: 'dept-cse',
          year: 3,
          classId: 'cls-cse-3a',
        ),
      ],
    );
    when(() => mockCouncilRepo.getUserExistingPosts(any()))
        .thenAnswer((_) async => const []);
  });

  ProviderContainer createDrContainer() {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        councilRepositoryProvider.overrideWithValue(mockCouncilRepo),
      ],
    );
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.dr);
    return container;
  }

  testWidgets(
      'DrDashboardScreen has Overview, Department Council with slidedowns, and Dept Notices',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DrDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Overview tab & removed legacy tabs
    expect(find.text('DR Dashboard'), findsOneWidget);
    expect(find.byType(StudentViewButton), findsOneWidget);
    expect(find.text('Post Department Notice'), findsOneWidget);
    expect(find.text('Department Council'), findsOneWidget);
    expect(find.text('CRs & ACRs'), findsNothing);
    expect(find.text('TnP & Sports'), findsNothing);

    // Tab 2: Department Council with slidedowns
    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Department Council'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DrDepartmentCouncilTab), findsOneWidget);
    expect(find.text('Add Post'), findsOneWidget);
    expect(find.text('CR / ACR'), findsOneWidget);
    expect(find.text('TnP Secretary'), findsOneWidget);
    expect(find.text('Sports Secretary'), findsOneWidget);
    expect(find.text('ADR'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Technical Secretary'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(DrDepartmentCouncilTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Technical Secretary'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('CR / ACR'),
      -150,
      scrollable: find
          .descendant(
            of: find.byType(DrDepartmentCouncilTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    // Expand CR / ACR slidedown -> sees all 4 years inside + per-year Dept Notices checkbox
    await tester.tap(find.text('CR / ACR'));
    await tester.pumpAndSettle();

    expect(find.text('1st Year'), findsOneWidget);
    expect(find.byKey(const ValueKey('year_dept_notice_cb_1')), findsOneWidget);
    expect(find.text('CR 1'), findsAtLeastNWidgets(1));
    expect(find.text('ACR 1'), findsAtLeastNWidgets(1));

    // Toggle 1st Year Dept Notices checkbox on
    await tester.tap(find.byKey(const ValueKey('year_dept_notice_cb_1')));
    await tester.pumpAndSettle();
    expect(container.read(drDeptNoticeDefaultsProvider)['cr_year_1'], isTrue);

    await tester.scrollUntilVisible(
      find.text('4th Year'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(DrDepartmentCouncilTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('4th Year'), findsOneWidget);

    // Collapse CR / ACR so slidedowns below are easy to inspect
    await tester.scrollUntilVisible(
      find.text('CR / ACR'),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(DrDepartmentCouncilTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('CR / ACR'));
    await tester.pumpAndSettle();

    // Expand TnP Secretary slidedown -> flat list (not yearwise) + whole-post Dept Notices checkbox
    expect(find.text('Can post under Dept Notices'), findsAtLeastNWidgets(2));
    await tester.tap(find.text('TnP Secretary'));
    await tester.pumpAndSettle();
    expect(find.text('Bhavna Deshmukh'), findsOneWidget);
  });

  testWidgets(
      'Add Post filters CR/ACR candidates by selected year and maps Others case-insensitively',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DrDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Department Council'),
      ),
    );
    await tester.pumpAndSettle();

    // Open Add Post sheet
    await tester.tap(find.text('Add Post'));
    await tester.pumpAndSettle();
    expect(find.byType(AddDeptPostSheet), findsOneWidget);

    // Verify all 7 post options exist in Post dropdown
    await tester.tap(find.text('Select a post'));
    await tester.pumpAndSettle();
    for (final label in [
      'CR',
      'ACR',
      'ADR',
      'TnP Secretary',
      'Sports Secretary',
      'Technical Secretary',
      'Others',
    ]) {
      expect(find.text(label).last, findsOneWidget);
    }

    // Pick CR -> Year mandatory, candidate prompts to select year first
    await tester.tap(find.text('CR').last);
    await tester.pumpAndSettle();
    expect(find.text('Year *'), findsOneWidget);
    expect(find.text('Section (Optional)'), findsOneWidget);
    expect(find.text('Select a year first'), findsOneWidget);

    // Select 1st Year -> Candidate dropdown shows ONLY 1st Year students
    await tester.tap(find.text('Select academic year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1st Year').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select student'));
    await tester.pumpAndSettle();
    // 1st Year students are present; 2nd year Meera Nair is excluded
    expect(find.textContaining('Ananya Patil').last, findsOneWidget);
    expect(find.textContaining('Meera Nair'), findsNothing);

    await tester.tap(find.textContaining('Ananya Patil').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Position'));
    await tester.tap(find.text('Save Position'));
    await tester.pumpAndSettle();

    // Open Add Post -> Others ('Cultural Secretary') with optional Year/Section
    await tester.tap(find.text('Add Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select a post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Others').last);
    await tester.pumpAndSettle();

    expect(find.text('Post Name *'), findsOneWidget);
    expect(find.text('Year (Optional)'), findsOneWidget);
    expect(find.text('Section (Optional)'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Cultural Secretary'),
      'Cultural Secretary',
    );
    await tester.tap(find.text('Select student'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Meera Nair').last);
    await tester.pumpAndSettle();

    // Verify checkbox exists inside Add Post sheet and check it for Cultural Secretary
    await tester.ensureVisible(find.text('Can post under Department Notices'));
    await tester.tap(find.text('Can post under Department Notices'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Position'));
    await tester.tap(find.text('Save Position'));
    await tester.pumpAndSettle();

    // Open Add Post -> Others again with different casing ('cultural secretary')
    await tester.tap(find.text('Add Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select a post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Others').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Cultural Secretary'),
      'cultural secretary',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Maps to existing post: Cultural Secretary'),
      findsOneWidget,
    );

    await tester.tap(find.text('Select student'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Karan Joshi').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Position'));
    await tester.tap(find.text('Save Position'));
    await tester.pumpAndSettle();

    // Scroll past the bottom DevRoleSwitcher bar so Cultural Secretary is tappable
    final councilScrollable = find
        .descendant(
          of: find.byType(DrDepartmentCouncilTab),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Cultural Secretary'),
      200,
      scrollable: councilScrollable,
    );
    await tester.drag(councilScrollable, const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(find.text('Cultural Secretary'), findsOneWidget);
    await tester.tap(find.text('Cultural Secretary'));
    await tester.pumpAndSettle();
    await tester.drag(councilScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.text('Meera Nair'), findsOneWidget);
    expect(find.text('Karan Joshi'), findsOneWidget);

    final updatedRoster = await container.read(drRosterProvider.future);
    expect(
      updatedRoster.customPostGroups.single.members.any(
        (m) => m.canPostDeptNotices,
      ),
      isTrue,
    );
  });

  testWidgets(
      'DR posts notice in Dept Notices and normal student sees it in Academics -> Department',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DrDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Dept Notices'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(find.byType(ComposePostSheet), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Give your post a headline...'),
      'CSE Lab Timetable Update',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Write your message or paste links here...'),
      'Lab slots updated for all CSE students.',
    );
    await tester.ensureVisible(find.text('Publish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    expect(
      container.read(devGroupPostsProvider).any(
            (p) => p.title == 'CSE Lab Timetable Update',
          ),
      isTrue,
    );

    // Switch to normal student view and inspect Academics -> Department tab
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.student);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          key: ValueKey('student_academics_view'),
          home: Scaffold(body: AcademicsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Department'));
    await tester.pumpAndSettle();

    expect(find.text('CSE Lab Timetable Update'), findsOneWidget);
    expect(find.text('Lab slots updated for all CSE students.'), findsOneWidget);
  });

  testWidgets(
      'Top Student button exits DR Dashboard into pure Student View and hides extra settings',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: AppRoutes.drDashboard,
      routes: [
        GoRoute(
          path: AppRoutes.drDashboard,
          builder: (_, __) => const DrDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.mainPage,
          builder: (_, __) => const SettingsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Tap unified top-bar 'Student' button
    await tester.tap(find.byType(StudentViewButton));
    await tester.pumpAndSettle();

    expect(container.read(studentViewModeProvider), isTrue);
    expect(container.read(rawUserRolesProvider).value?.isDeptCouncilLead, isTrue);
    expect(find.text('DR Dashboard'), findsNothing);
    expect(find.text('Class Adoption Dashboard'), findsNothing);
    expect(find.text('Student'), findsOneWidget);

    // ProfileScreen has no View Mode toggle card
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('View Mode'), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets(
      'ComposePostSheet guards against double-tap so a notice publishes strictly once',
      (tester) async {
    final mockCommRepo = _MockCommunitiesRepository();
    final completer = Completer<GroupPostModel>();
    var createCalls = 0;

    registerFallbackValue(
      GroupPostModel(
        id: '',
        authorId: 'u1',
        groupType: GroupType.department,
        body: 'fallback',
        createdAt: DateTime(2026),
      ),
    );
    when(() => mockCommRepo.createPost(any())).thenAnswer((inv) {
      createCalls++;
      return completer.future;
    });
    when(() => mockCommRepo.watchDepartmentPosts(any()))
        .thenAnswer((_) => Stream.value(const []));

    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        communitiesRepositoryProvider.overrideWithValue(mockCommRepo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ComposePostSheet(
                groupType: GroupType.department,
                scopeId: 'dept-cse',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Give your post a headline...'),
      'Single Notice Test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Write your message or paste links here...'),
      'Published only once.',
    );

    await tester.ensureVisible(find.text('Publish'));
    await tester.tap(find.text('Publish'));
    // Tap again immediately while the async request is still pending
    await tester.tap(find.text('Publish'), warnIfMissed: false);
    await tester.pump();

    expect(createCalls, 1);

    completer.complete(
      GroupPostModel(
        id: 'gp-1',
        authorId: 'u1',
        groupType: GroupType.department,
        departmentId: 'dept-cse',
        title: 'Single Notice Test',
        body: 'Published only once.',
        isApproved: true,
        createdAt: DateTime(2026),
      ),
    );
    await tester.pumpAndSettle();

    expect(createCalls, 1);
  });

  testWidgets(
      'DR opens Department Student Statistics, sees total, year-wise counts & roll-sorted students',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: AppRoutes.drDashboard,
      routes: [
        GoRoute(
          path: AppRoutes.drDashboard,
          builder: (_, __) => const DrDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.drStudentStats,
          builder: (_, __) => const DeptStudentStatisticsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Department Onboarding Adoption'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Department Student Statistics'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(DrOverviewTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Department Student Statistics'), findsOneWidget);

    await tester.tap(find.text('Department Student Statistics'));
    await tester.pumpAndSettle();

    expect(find.byType(DeptStudentStatisticsScreen), findsOneWidget);
    expect(find.text('Total Students in CSE'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('1st Year Students'), findsOneWidget);

    // Year 1 natural roll order: BT26CSE001 < BT26CSE002 < BT26CSE010
    expect(find.text('BT26CSE001'), findsOneWidget);
    expect(find.text('Ananya Patil'), findsOneWidget);
    expect(find.text('bt26cse001@students.vnit.ac.in'), findsOneWidget);
    expect(find.text('BT26CSE002'), findsOneWidget);

    final y1 = tester.getTopLeft(find.text('BT26CSE001')).dy;
    final y2 = tester.getTopLeft(find.text('BT26CSE002')).dy;
    expect(y1, lessThan(y2));

    // Filter to 2nd Year and verify 2nd year students appear
    await tester.tap(find.text('2nd Year (2)'));
    await tester.pumpAndSettle();

    expect(find.text('2nd Year Students'), findsOneWidget);
    expect(find.text('BT25CSE001'), findsOneWidget);
    expect(find.text('Meera Nair'), findsOneWidget);
    expect(find.text('bt25cse001@students.vnit.ac.in'), findsOneWidget);
    expect(find.text('BT26CSE001'), findsNothing);
  });

  testWidgets(
      'DeptNoticesFeedScreen shows Post button when DR enables Dept Notices and read-only when disabled',
      (tester) async {
    // 1. Permitted Technical Secretary sees Post FAB and Department Notices banner
    final container = ProviderContainer(
      overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
    );
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container
        .read(devRoleProvider.notifier)
        .setRole(DevPreviewRole.techSecretary);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DeptNoticesFeedScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Department Notices'), findsOneWidget);
    expect(find.text('Technical Secretary'), findsOneWidget);
    expect(find.text('Post'), findsOneWidget);
    expect(find.byType(StudentViewButton), findsOneWidget);

    // 2. Non-permitted custom post sees view-only banner and no Post button
    final roContainer = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        effectiveUserRolesProvider.overrideWithValue(
          AsyncValue.data(
            UserRolesState(
              roles: const [],
              deptCouncilRoles: [
                DeptCouncilMemberModel(
                  id: 'dc-cult-1',
                  departmentId: 'dept-cse',
                  userId: 'u-1',
                  post: 'cultural_secretary',
                  canPost: true,
                  canPostDeptNotices: false,
                  canManageMembers: false,
                  createdAt: DateTime(2026),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(roContainer.dispose);
    roContainer.read(devModeProvider.notifier).loginAsDev();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: roContainer,
        child: const MaterialApp(
          key: ValueKey('ro_dept_notices'),
          home: DeptNoticesFeedScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cultural Secretary'), findsOneWidget);
    expect(find.text('Post'), findsNothing);
    expect(
      find.textContaining('View-only mode'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Role dashboard and ProfileScreen expose Sign Out without entering Student View',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: AppRoutes.drDashboard,
      routes: [
        GoRoute(
          path: AppRoutes.drDashboard,
          builder: (_, __) => const DrDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.mainPage,
          builder: (_, __) => const Scaffold(body: Text('Logged Out')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SignOutIconButton), findsOneWidget);
    await tester.tap(find.byType(SignOutIconButton));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Sign Out'), findsOneWidget);
    await tester.tap(find.text('Sign Out').last);
    await tester.pumpAndSettle();
    expect(container.read(devModeProvider), isFalse);

    // ProfileScreen also includes Sign Out button
    container.read(devModeProvider.notifier).loginAsDev();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SignOutButton), findsOneWidget);
  });

  testWidgets(
      'Student tapping Department Council in Academics sees DR, ADR, council posts & only same-year CRs',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        devDrMembersProvider.overrideWith(
          (ref) => const [
            DrMemberAssignment(
              id: 'm-dr',
              departmentId: 'dept-cse',
              userId: 'u-dr',
              post: 'dr',
              fullName: 'Raghav DR',
              rollNo: 'BT23CSE001',
              email: 'dr@students.vnit.ac.in',
            ),
            DrMemberAssignment(
              id: 'm-adr',
              departmentId: 'dept-cse',
              userId: 'u-adr',
              post: 'adr',
              fullName: 'Sneha ADR',
              rollNo: 'BT24CSE002',
              email: 'adr@students.vnit.ac.in',
            ),
            DrMemberAssignment(
              id: 'm-cr-y1',
              departmentId: 'dept-cse',
              userId: 'u-cr1',
              post: 'cr',
              fullName: 'First Year CR',
              rollNo: 'BT26CSE001',
              email: 'cr1@students.vnit.ac.in',
              classYear: 1,
              profileYear: 1,
            ),
            DrMemberAssignment(
              id: 'm-cr-y3',
              departmentId: 'dept-cse',
              userId: 'u-cr3',
              post: 'cr',
              fullName: 'Third Year CR',
              rollNo: 'BT24CSE010',
              email: 'cr3@students.vnit.ac.in',
              classYear: 3,
              classSection: 'A',
              profileYear: 3,
            ),
            DrMemberAssignment(
              id: 'm-acr-y3',
              departmentId: 'dept-cse',
              userId: 'u-acr3',
              post: 'acr',
              fullName: 'Third Year ACR',
              rollNo: 'BT24CSE011',
              email: 'acr3@students.vnit.ac.in',
              classYear: 3,
              profileYear: 3,
            ),
            DrMemberAssignment(
              id: 'm-cr-y4',
              departmentId: 'dept-cse',
              userId: 'u-cr4',
              post: 'cr',
              fullName: 'Fourth Year CR',
              rollNo: 'BT23CSE020',
              email: 'cr4@students.vnit.ac.in',
              classYear: 4,
              profileYear: 4,
            ),
            DrMemberAssignment(
              id: 'm-tnp',
              departmentId: 'dept-cse',
              userId: 'u-tnp',
              post: 'tnp_rep',
              fullName: 'Bhavna TnP',
              rollNo: 'BT23CSE030',
              email: 'tnp@students.vnit.ac.in',
            ),
            DrMemberAssignment(
              id: 'm-cult',
              departmentId: 'dept-cse',
              userId: 'u-cult',
              post: 'cultural_secretary',
              fullName: 'Meera Cultural',
              rollNo: 'BT24CSE040',
              email: 'cult@students.vnit.ac.in',
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);

    // Log in as Year 3 normal student in dept-cse
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.student);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: AcademicsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    // Open Academics -> Department tab
    await tester.tap(find.text('Department'));
    await tester.pumpAndSettle();

    expect(find.text('Department Council'), findsOneWidget);
    await tester.tap(find.text('Department Council'));
    await tester.pumpAndSettle();

    expect(find.byType(DeptCouncilDirectoryScreen), findsOneWidget);
    expect(find.text('Department Leads'), findsNothing);
    expect(find.text('DR'), findsOneWidget);
    expect(find.text('ADR'), findsOneWidget);
    expect(find.text('Raghav DR'), findsOneWidget);
    expect(find.text('Sneha ADR'), findsOneWidget);
    expect(find.text('3rd Year CRs & ACRs'), findsOneWidget);
    expect(find.text('Third Year CR'), findsOneWidget);
    expect(find.text('Third Year ACR'), findsOneWidget);

    // Other years' CRs are hidden
    expect(find.text('First Year CR'), findsNothing);
    expect(find.text('Fourth Year CR'), findsNothing);

    // Scroll down to verify other council posts (TnP & Cultural Secretary)
    await tester.scrollUntilVisible(
      find.text('Meera Cultural'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(DeptCouncilDirectoryScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Bhavna TnP'), findsOneWidget);
    expect(find.text('Meera Cultural'), findsOneWidget);
  });

  testWidgets(
      'DR in Student View or Academics never sees tracker or statistics outside DR Dashboard',
      (tester) async {
    final container = createDrContainer();
    addTearDown(container.dispose);

    // Even when DR role is active, AcademicsScreen hides Class Adoption & Login Tracker
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: AcademicsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Class Adoption & Login Tracker'), findsNothing);
    expect(find.text('Department Student Statistics'), findsNothing);

    // In Student View, Post FAB is also hidden in Academics -> Department
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Department'));
    await tester.pumpAndSettle();

    expect(find.text('Post'), findsNothing);
    expect(find.text('Class Adoption & Login Tracker'), findsNothing);
    expect(find.text('Department Student Statistics'), findsNothing);
  });
}
