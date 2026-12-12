import 'dart:async';

import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/data/communities_repository.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/dr/presentation/screens/dept_student_statistics_screen.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_class_reps_tab.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_dashboard_screen.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_overview_tab.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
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
      'DrDashboardScreen shows Overview, 4-year CR/ACR slots, TnP(3) & Sports(2) slots',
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

    // Overview tab
    expect(find.text('DR Dashboard'), findsOneWidget);
    expect(find.byType(StudentViewButton), findsOneWidget);
    expect(find.text('Post Department Notice'), findsOneWidget);
    expect(find.text('1 / 16'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);

    // Tab 2: CRs & ACRs across all 4 years
    await tester.tap(find.text('CRs & ACRs'));
    await tester.pumpAndSettle();

    expect(find.text('1st Year'), findsOneWidget);
    expect(find.text('CR 1'), findsAtLeastNWidgets(1));
    expect(find.text('ACR 1'), findsAtLeastNWidgets(1));

    await tester.scrollUntilVisible(
      find.text('4th Year'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(DrClassRepsTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('4th Year'), findsOneWidget);

    // Tab 3: TnP & Sports (3 TnP + 2 Sports slots) and appoint a TnP coordinator
    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('TnP & Sports'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TnP Coordinators'), findsOneWidget);
    expect(find.text('Sports Secretaries'), findsOneWidget);
    expect(find.text('TnP 1'), findsOneWidget);
    expect(find.text('TnP 2'), findsOneWidget);
    expect(find.text('TnP 3'), findsOneWidget);
    expect(find.text('Sports 1'), findsOneWidget);
    expect(find.text('Sports 2'), findsOneWidget);

    // Tap Appoint for TnP 2 (first "Appoint" button in TnP card)
    await tester.tap(find.text('Appoint').first);
    await tester.pumpAndSettle();

    // Search and select Kiran Deshpande
    await tester.enterText(find.byType(TextField), 'Kiran');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiran Deshpande'));
    await tester.pumpAndSettle();

    expect(find.text('Kiran Deshpande'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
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
}
