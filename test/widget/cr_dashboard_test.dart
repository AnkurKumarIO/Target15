import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/domain/post_schedule_formatter.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/group_post_detail_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/cr/presentation/screens/cr_dashboard_screen.dart';
import 'package:college_buddy/features/cr/presentation/widgets/dept_year_students_view.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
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
              fullName: 'Student 05',
              email: 'bt25cse001@students.vnit.ac.in',
              rollNo: 'BT25CSE001',
              classId: 'cls-cse-3a',
              section: 'A',
            ),
            const CrStudentEntry(
              id: 's2',
              fullName: 'Student 06',
              email: 'bt25cse002@students.vnit.ac.in',
              rollNo: 'BT25CSE002',
              classId: 'cls-cse-3a',
              section: 'A',
            ),
            const CrStudentEntry(
              id: 's10',
              fullName: 'Student 08',
              email: 'bt25cse010@students.vnit.ac.in',
              rollNo: 'BT25CSE010',
              classId: 'cls-cse-3a',
              section: 'A',
            ),
          ],
        ),
      ],
    );
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.cr);
    return container;
  }

  testWidgets(
      'CrDashboardScreen renders Overview, Announcements, and roll-sorted Students',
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
    expect(find.byType(StudentViewButton), findsOneWidget);
    expect(find.text('3'), findsAtLeastNWidgets(1));

    // Switch to Announcements tab -> CR sees Post FAB inside CR Dashboard
    await tester.tap(find.text('Announcements'));
    await tester.pumpAndSettle();
    expect(find.text('Post'), findsOneWidget);

    // Switch to Students tab and verify roll-sorted order
    await tester.tap(find.text('Students'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Copy WhatsApp reminder'), findsOneWidget);
    expect(find.byTooltip('Copy pending emails'), findsOneWidget);
    expect(find.text('BT25CSE001'), findsOneWidget);
    expect(find.text('Student 05'), findsOneWidget);
    expect(find.text('bt25cse001@students.vnit.ac.in'), findsOneWidget);
    expect(find.text('BT25CSE002'), findsOneWidget);

    final y1 = tester.getTopLeft(find.text('BT25CSE001')).dy;
    final y2 = tester.getTopLeft(find.text('BT25CSE002')).dy;
    expect(y1, lessThan(y2));

    await tester.scrollUntilVisible(
      find.text('BT25CSE010'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(DeptYearStudentsBody),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('BT25CSE010'), findsOneWidget);
    final y2After = tester.getTopLeft(find.text('BT25CSE002')).dy;
    final y10 = tester.getTopLeft(find.text('BT25CSE010')).dy;
    expect(y2After, lessThan(y10));
  });

  testWidgets(
      'ProfileScreen has no View Mode toggle and Student View hides extra settings while keeping rawUserRolesProvider',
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

    expect(find.text('View Mode'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(container.read(canCreateCampusPostProvider), isFalse);
    expect(container.read(effectiveUserRolesProvider).value?.isCr, isTrue);

    // Account and role dashboards are removed from SettingsScreen.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          key: ValueKey('settings_cr_mode'),
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CR Dashboard'), findsNothing);
    expect(find.text('Class Adoption Dashboard'), findsNothing);

    // Activate Student View (single top-bar toggle action) -> all extra settings disappear
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();

    expect(container.read(canCreateCampusPostProvider), isFalse);
    expect(container.read(rawUserRolesProvider).value?.isCr, isTrue);
    expect(find.text('CR Dashboard'), findsNothing);
    expect(find.text('Class Adoption Dashboard'), findsNothing);
  });

  testWidgets(
      'ProfileScreen shows Student Mode toggle for TNP Rep and restores TNP posting',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.tnpRep);

    // The View Mode toggle moved to the app-shell top-bar in a later refactor.
    // ProfileScreen no longer carries a Switch or 'View Mode' / 'TnP Mode' label.
    // This test verifies the underlying provider logic that the toggle drives:
    //   - TNP Rep can post to their dept TNP channel but not the general dept feed.
    //   - Activating studentViewModeProvider removes both rights.
    //   - Deactivating it restores TNP posting.
    expect(container.read(canPostTnpProvider('dept-cse')), isTrue);
    expect(container.read(canPostDeptProvider), isFalse);

    // Simulate the shell toggle: enter Student View.
    container.read(studentViewModeProvider.notifier).state = true;
    expect(container.read(studentViewModeProvider), isTrue);
    expect(container.read(canPostTnpProvider('dept-cse')), isFalse);

    // Restore: exit Student View.
    container.read(studentViewModeProvider.notifier).state = false;
    expect(container.read(studentViewModeProvider), isFalse);
    expect(container.read(canPostTnpProvider('dept-cse')), isTrue);

    // ProfileScreen renders without error for a TNP Rep.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // No View Mode switch lives on this screen anymore.
    expect(find.text('My Profile'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets(
      'CrDashboardScreen hides roster/onboarding shortcuts and switches to Students from Overview stat card',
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

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Announcements'), findsOneWidget);
    expect(find.text('Students'), findsOneWidget);
    expect(find.text('View Department & Year Roster'), findsNothing);
    expect(find.text('Class Onboarding Tracker'), findsNothing);

    expect(find.text('Students by roll number'), findsNothing);
    expect(find.text('View announcements'), findsNothing);
    await tester.tap(find.text('Year roster'));
    await tester.pumpAndSettle();

    expect(find.text('BT25CSE001'), findsOneWidget);
    expect(find.text('bt25cse001@students.vnit.ac.in'), findsOneWidget);
  });

  testWidgets(
      'AcademicsScreen never shows student count, tracker, or Post FAB even for CR',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: AcademicsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Even when user is a CR, normal Academics Class tab never shows Post FAB, student count, or tracker
    expect(find.text('Post'), findsNothing);
    expect(find.textContaining('Students in CSE'), findsNothing);
    expect(find.text('Class Adoption & Login Tracker'), findsNothing);

    // Toggle Student View Mode ON -> still hidden
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();

    expect(find.text('Post'), findsNothing);
    expect(find.textContaining('Students in CSE'), findsNothing);
    expect(find.text('Class Adoption & Login Tracker'), findsNothing);

    // Switch back off & set devRoleProvider to DevPreviewRole.student -> still hidden
    container.read(studentViewModeProvider.notifier).state = false;
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.student);
    await tester.pumpAndSettle();

    expect(find.text('Post'), findsNothing);
    expect(find.textContaining('Students in CSE'), findsNothing);
    expect(find.text('Class Adoption & Login Tracker'), findsNothing);
  });

  testWidgets(
      'ComposePostSheet publishes schedule metadata rendered in GroupPostCard',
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
      find.widgetWithText(
          TextFormField, 'Write your message or paste links here...'),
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
    expect(created.first.authorRole, 'CR');
    expect(created.first.title, 'Mid-Sem Timetable');
    expect(created.first.body, contains('Venue: LH-3'));
    expect(created.first.body, contains('09:30 AM'));
    expect(created.first.body, contains('DSA Lecture'));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          key: const ValueKey('group_post_card_test'),
          home: Scaffold(
            body: GroupPostCard(post: created.first),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('VNIT Test Student'), findsOneWidget);
    expect(find.text('CR'), findsOneWidget);
    expect(find.text('SCHEDULE'), findsOneWidget);
    expect(find.text('LH-3'), findsOneWidget);
    expect(find.text('09:30 AM'), findsOneWidget);
    expect(find.text('DSA Lecture'), findsOneWidget);
    expect(find.text('Check syllabus link.'), findsOneWidget);
  });

  testWidgets('Student Mode keeps Academics Class tab free of CR controls',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: AcademicsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();

    expect(find.text('Post'), findsNothing);
    expect(find.textContaining('Students in CSE'), findsNothing);
    expect(find.text('Class Adoption & Login Tracker'), findsNothing);
  });

  testWidgets(
      'Tapping an Academics announcement opens full-screen Classroom-style detail screen',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.student);

    final body = PostScheduleFormatter.composeBody(
      bodyText: 'Prepare chapters 1 to 4 carefully.',
      category: 'Schedule',
      venueLabel: 'LH-3',
      timeLabel: '10:00 AM',
    );
    container.read(devGroupPostsProvider.notifier).state = [
      GroupPostModel(
        id: 'gp-classroom-1',
        authorId: 'cr-1',
        authorName: 'Arjun CR',
        groupType: GroupType.classGroup,
        classId: 'cls-cse-3a',
        title: 'Mid-Sem Exam Schedule',
        body: body,
        attachments: const [
          PostAttachment(
            name: 'Timetable.pdf',
            url: 'https://example.com/Timetable.pdf',
            mimeType: 'application/pdf',
          ),
        ],
        links: const [
          PostLink(
            label: 'Course Syllabus',
            url: 'https://example.com/syllabus',
          ),
        ],
        createdAt: DateTime(2026, 12, 10, 10, 30),
      ),
    ];

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: AcademicsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mid-Sem Exam Schedule'), findsOneWidget);
    expect(find.text('View full announcement'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Mid-Sem Exam Schedule'));
    await tester.pumpAndSettle();

    expect(find.byType(GroupPostDetailScreen), findsOneWidget);
    expect(find.text('Class Announcement'), findsOneWidget);
    expect(find.text('Mid-Sem Exam Schedule'), findsOneWidget);
    expect(find.text('LH-3'), findsOneWidget);
    expect(find.text('Prepare chapters 1 to 4 carefully.'), findsOneWidget);
    expect(find.text('Attachments & Links'), findsOneWidget);
    expect(find.text('Timetable.pdf'), findsOneWidget);
    expect(find.text('Course Syllabus'), findsOneWidget);
  });

  testWidgets(
      'Any CR can delete another CR class announcement inside CR Dashboard but not in Student View',
      (tester) async {
    final container = createCrContainer();
    addTearDown(container.dispose);

    // Override devGroupPostsProvider with a class announcement posted by a DIFFERENT CR
    container.read(devGroupPostsProvider.notifier).state = [
      GroupPostModel(
        id: 'gp-other-cr-1',
        authorId: 'other-cr-999',
        authorName: 'Riya ACR',
        groupType: GroupType.classGroup,
        classId: 'cls-cse-3a',
        title: 'Lab Rescheduled',
        body: 'OS Lab moved to Thursday.',
        createdAt: DateTime(2026, 12, 14, 9, 0),
      ),
    ];

    // 1. In AcademicsScreen (Student View), another CR's post cannot be deleted
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: AcademicsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lab Rescheduled'), findsOneWidget);
    final studentViewDeleteMenu = find.descendant(
      of: find.ancestor(
        of: find.text('Lab Rescheduled'),
        matching: find.byType(GroupPostCard),
      ),
      matching: find.byIcon(Icons.more_vert),
    );
    expect(studentViewDeleteMenu, findsNothing);

    // 2. Inside CrDashboardScreen -> Announcements, the CR CAN delete another CR's post
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          key: ValueKey('cr_dashboard_delete_other_test'),
          home: CrDashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Announcements'));
    await tester.pumpAndSettle();

    expect(find.text('Lab Rescheduled'), findsOneWidget);
    final deleteMenu = find.descendant(
      of: find.ancestor(
        of: find.text('Lab Rescheduled'),
        matching: find.byType(GroupPostCard),
      ),
      matching: find.byIcon(Icons.more_vert),
    );
    expect(deleteMenu, findsOneWidget);

    await tester.tap(deleteMenu);
    await tester.pumpAndSettle();
    expect(find.text('Delete Announcement?'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      container.read(devGroupPostsProvider).any((p) => p.id == 'gp-other-cr-1'),
      isFalse,
    );
  });
}
