import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/cr/presentation/screens/cr_dashboard_screen.dart';
import 'package:college_buddy/features/cr/presentation/widgets/dept_year_students_view.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

  ProviderContainer createCrContainer() {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        crCohortProvider.overrideWith(
          (ref) async => const CrCohortInfo(
            departmentId: 'dept-cse',
            departmentCode: 'CSE',
            departmentName: 'Computer Science & Engineering',
            year: 3,
            classId: 'cls-cse-3a',
            section: 'A',
          ),
        ),
        crYearStudentsProvider.overrideWith(
          (ref) async => [
            const CrStudentEntry(
              id: 's1',
              fullName: 'Aarav Sharma',
              email: 'bt25cse001@students.vnit.ac.in',
              rollNo: 'BT25CSE001',
              classId: 'cls-cse-3a',
              section: 'A',
            ),
            const CrStudentEntry(
              id: 's2',
              fullName: 'Bhavna Deshmukh',
              email: 'bt25cse002@students.vnit.ac.in',
              rollNo: 'BT25CSE002',
              classId: 'cls-cse-3a',
              section: 'A',
            ),
            const CrStudentEntry(
              id: 's10',
              fullName: 'Devika Nair',
              email: 'bt25cse010@students.vnit.ac.in',
              rollNo: 'BT25CSE010',
              classId: 'cls-cse-3b',
              section: 'B',
            ),
          ],
        ),
      ],
    );
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.cr);
    return container;
  }

  testWidgets('CrDashboardScreen renders Overview, Announcements, and roll-sorted Students',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CrDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CR Dashboard'), findsOneWidget);
    expect(find.text('Student Mode'), findsOneWidget);
    expect(find.text('3'), findsAtLeastNWidgets(1));

    // Switch to Students tab and verify roll-sorted order
    await tester.tap(find.text('Students'));
    await tester.pumpAndSettle();

    expect(find.text('BT25CSE001'), findsOneWidget);
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('bt25cse001@students.vnit.ac.in'), findsOneWidget);
    expect(find.text('BT25CSE002'), findsOneWidget);
    expect(find.text('BT25CSE010'), findsOneWidget);

    final y1 = tester.getTopLeft(find.text('BT25CSE001')).dy;
    final y2 = tester.getTopLeft(find.text('BT25CSE002')).dy;
    final y10 = tester.getTopLeft(find.text('BT25CSE010')).dy;
    expect(y1, lessThan(y2));
    expect(y2, lessThan(y10));
  });

  testWidgets('ProfileScreen shows Student Mode toggle for CR and switches privileges',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('View Mode'), findsOneWidget);
    expect(find.text('CR Mode'), findsOneWidget);
    expect(container.read(canCreateCampusPostProvider), isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(container.read(studentViewModeProvider), isTrue);
    expect(container.read(canCreateCampusPostProvider), isFalse);
    expect(find.text('Student Mode'), findsAtLeastNWidgets(1));

    // Toggle back to CR Mode
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(container.read(studentViewModeProvider), isFalse);
    expect(container.read(canCreateCampusPostProvider), isTrue);
  });

  testWidgets('AcademicsScreen shows Dept & Year student count banner and opens sorted list',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: AppRoutes.academics,
      routes: [
        GoRoute(
          path: AppRoutes.academics,
          builder: (_, __) => const Scaffold(body: AcademicsScreen()),
        ),
        GoRoute(
          path: AppRoutes.crStudents,
          builder: (_, __) => const DeptYearStudentsScreen(),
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

    expect(find.textContaining('3 Students in CSE'), findsOneWidget);
    await tester.tap(find.textContaining('3 Students in CSE'));
    await tester.pumpAndSettle();

    expect(find.text('Department Students'), findsOneWidget);
    expect(find.text('BT25CSE001'), findsOneWidget);
    expect(find.text('bt25cse010@students.vnit.ac.in'), findsOneWidget);
  });

  testWidgets('ComposePostSheet publishes schedule metadata rendered in GroupPostCard',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ComposePostSheet(
                groupType: GroupType.classGroup,
                scopeId: 'cls-cse-3a',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Schedule'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Give your post a headline...'),
      'Mid-Sem Timetable',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Write your message or paste links here...'),
      'Check syllabus link.',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. LH-3, CSE Lab 2, or Online'),
      'LH-3',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '10:00 AM'),
      '09:30 AM',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Session / Subject'),
      'DSA Lecture',
    );
    await tester.ensureVisible(find.byTooltip('Add schedule slot'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add schedule slot'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Publish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    final created = container.read(devGroupPostsProvider);
    expect(created.length, 1);
    expect(created.first.title, 'Mid-Sem Timetable');
    expect(created.first.body, contains('Venue: LH-3'));
    expect(created.first.body, contains('09:30 AM'));
    expect(created.first.body, contains('DSA Lecture'));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GroupPostCard(post: created.first),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SCHEDULE'), findsOneWidget);
    expect(find.text('LH-3'), findsOneWidget);
    expect(find.text('09:30 AM'), findsOneWidget);
    expect(find.text('DSA Lecture'), findsOneWidget);
    expect(find.text('Check syllabus link.'), findsOneWidget);
  });
}
