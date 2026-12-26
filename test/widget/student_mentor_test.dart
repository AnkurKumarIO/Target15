import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_mentorship_tab.dart';
import 'package:college_buddy/features/mentor/data/mentor_repository.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/council/presentation/screens/council_mentors_tab.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import 'package:college_buddy/features/mentor/domain/mentor_models.dart';
import 'package:college_buddy/features/mentor/presentation/screens/mentor_dashboard_screen.dart';
import 'package:college_buddy/features/mentor/presentation/screens/mentorship_screen.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockClient extends Mock implements SupabaseClient {}

class _MockAuth extends Mock implements GoTrueClient {}

ProviderContainer _makeDevContainer({
  DevPreviewRole role = DevPreviewRole.studentMentor,
  int? year,
}) {
  final client = _MockClient();
  final auth = _MockAuth();
  when(() => client.auth).thenReturn(auth);
  when(() => auth.currentUser).thenReturn(null);

  final container = ProviderContainer(
    overrides: [
      if (year != null) commonMentorYearProvider.overrideWithValue(year),
      supabaseClientProvider.overrideWithValue(client),
      devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
      devRoleProvider.overrideWith((_) => DevRoleNotifier()..setRole(role)),
      notificationsControllerProvider
          .overrideWith((_) => Stream.value(const [])),
    ],
  );
  return container;
}

class _Roster extends Fake implements MentorRepository {
  final calls = <String>[];
  @override
  Future<Map<String, dynamic>?> departmentMentorship(String department,
      {String action = 'view',
      int? year,
      String? target,
      String? student}) async {
    if (action != 'view') {
      calls.add('$department:$action:$year:$target');
      return null;
    }
    return {
      'adrs': [
        {'id': 'a', 'name': 'Assistant', 'delegated': false}
      ],
      'people': [
        {
          'id': 'm',
          'name': 'Senior',
          'roll': 'M',
          'year': 3,
          'appointed': true
        },
        {
          'id': 'n',
          'name': 'Candidate',
          'roll': 'N',
          'year': 3,
          'appointed': false
        },
        {
          'id': 'o',
          'name': 'Fourth',
          'roll': 'O',
          'year': 4,
          'appointed': false
        },
        {
          'id': 's',
          'name': 'Junior',
          'roll': 'S',
          'year': 1,
          'appointed': false
        },
      ],
    };
  }
}

void main() {
  testWidgets(
      'DR can distribute vacancies and appoint only in the matching cohort',
      (tester) async {
    final repo = _Roster();
    await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(null),
          mentorRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
            home: Scaffold(
                body: DrMentorshipTab(
                    scope: DrScopeInfo(
                        departmentId: 'cs',
                        departmentCode: 'CS',
                        departmentName: 'Computing',
                        post: 'dr'))))));
    await tester.pumpAndSettle();
    expect(find.text('Students 1 · Mentors 1 · Unassigned 1'), findsOneWidget);
    expect(find.byTooltip('Remove mentor'), findsNothing);
    await tester.tap(find.text('Appointed mentors'));
    await tester.pumpAndSettle();
    expect(find.text('Senior'), findsOneWidget);
    expect(find.byTooltip('Remove mentor'), findsOneWidget);
    await tester.tap(find.text('Appointed mentors'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Distribute'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Distribute').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appoint mentor'));
    await tester.pumpAndSettle();
    expect(find.text('Fourth'), findsNothing);
    await tester.tap(find.text('Candidate'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['cs:distribute:1:null', 'cs:appoint:1:n']);
  });

  for (final delegated in [false, true]) {
    testWidgets('ADR mentorship respects DR delegation (delegated=$delegated)',
        (tester) async {
      await tester.pumpWidget(ProviderScope(
          overrides: [
            departmentRosterProvider('cs').overrideWith((_) async =>
                delegated ? await _Roster().departmentMentorship('cs') : null),
          ],
          child: const MaterialApp(
              home: Scaffold(
                  body: DrMentorshipTab(
                      scope: DrScopeInfo(
                          departmentId: 'cs',
                          departmentCode: 'CS',
                          departmentName: 'Computing',
                          post: 'adr'))))));
      await tester.pumpAndSettle();
      expect(find.text('ADR permissions'), findsNothing);
      if (!delegated) {
        expect(
            find.text('DR delegation required · Check again'), findsOneWidget);
        expect(find.text('Distribute'), findsNothing);
        return;
      }
      expect(find.text('Appointed mentors'), findsOneWidget);
      expect(find.byTooltip('Remove mentor'), findsNothing);
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No students to show'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'junior');
      await tester.pumpAndSettle();
      expect(find.text('Junior'), findsOneWidget);
      await tester.tap(find.text('Second year'));
      await tester.pumpAndSettle();
      expect(find.text('Junior'), findsNothing);
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          isEmpty);
    });
  }

  group('Student Mentor role & student-view toggle', () {
    test('AppRole serialises student_mentor cleanly', () {
      expect(AppRole.fromString('student_mentor'), AppRole.studentMentor);
      expect(AppRole.studentMentor.toDbValue(), 'student_mentor');
      expect(AppRole.studentMentor.displayName, 'Student Mentor');
    });

    test('Normal student is default and has no mentor or elevated permissions',
        () {
      final container = _makeDevContainer(role: DevPreviewRole.student);
      addTearDown(container.dispose);

      final effective = container.read(effectiveUserRolesProvider).requireValue;
      expect(effective.isStudentMentor, isFalse);
      expect(effective.hasAnyElevatedRole, isFalse);
      expect(container.read(canPostMentorProvider), isFalse);
    });

    test(
        'Toggling between Student Mentor role and normal Student View masks/restores all powers',
        () {
      final container = _makeDevContainer(role: DevPreviewRole.studentMentor);
      addTearDown(container.dispose);

      // Role view active by default
      final roleView = container.read(effectiveUserRolesProvider).requireValue;
      expect(roleView.isStudentMentor, isTrue);
      expect(roleView.hasAnyElevatedRole, isTrue);
      expect(roleView.primaryRoleModeLabel, 'Mentor Mode');
      expect(container.read(canPostMentorProvider), isTrue);
      expect(
        canDeletePost(
          source: PostSource.group,
          userId: devUser.id,
          authorId: devUser.id,
          roles: roleView,
        ),
        isTrue,
      );

      // Switch to Normal Student View
      container.read(studentViewModeProvider.notifier).state = true;
      final studentView =
          container.read(effectiveUserRolesProvider).requireValue;
      expect(studentView.isStudentMentor, isFalse);
      expect(studentView.hasAnyElevatedRole, isFalse);
      expect(container.read(canPostMentorProvider), isFalse);
      expect(
        canDeletePost(
          source: PostSource.group,
          userId: devUser.id,
          authorId: devUser.id,
          roles: studentView,
        ),
        isFalse,
      );

      // Underlying raw role remains intact so student can toggle back
      final raw = container.read(rawUserRolesProvider).requireValue;
      expect(raw.isStudentMentor, isTrue);

      // Toggle back to Student Mentor role
      container.read(studentViewModeProvider.notifier).state = false;
      final restored = container.read(effectiveUserRolesProvider).requireValue;
      expect(restored.isStudentMentor, isTrue);
      expect(container.read(canPostMentorProvider), isTrue);
    });
  });

  group('MentorDashboardScreen', () {
    testWidgets(
        'renders Overview, Mentees, and Posts tabs, shows a read-only roster, and creates mentor posts',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 860);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = _makeDevContainer(role: DevPreviewRole.studentMentor);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: MentorDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Overview tab
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('View mentees'), findsNothing);
      expect(find.text('Latest mentor post'), findsNothing);
      expect(find.text('Posts'), findsOneWidget);
      expect(find.text('Mentees'), findsOneWidget);
      expect(find.text('Mentor posts'), findsOneWidget);
      expect(find.text('Post update for mentees'), findsOneWidget);
      expect(find.text('Select mentees'), findsNothing);

      // Open the roster from its overview metric.
      await tester.tap(find.text('Assigned mentees'));
      await tester.pumpAndSettle();
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('Priya Nair'), findsOneWidget);
      expect(find.text('Add Mentee'), findsNothing);
      expect(find.byTooltip('Remove mentee'), findsNothing);

      // Switch to Posts tab and create a mentor post
      await tester.tap(find.text('Posts'));
      await tester.pumpAndSettle();
      expect(find.text('No mentor posts yet'), findsOneWidget);

      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(find.byType(ComposePostSheet), findsOneWidget);
      expect(find.text('Mentor Update'), findsOneWidget);

      final fields = find.descendant(
        of: find.byType(ComposePostSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(0), 'Weekly Mentorship Check-in');
      await tester.enterText(
        fields.at(1),
        'Let us meet tomorrow at 5 PM near the library lawn.',
      );
      await tester.ensureVisible(find.text('Publish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();

      final posts = container.read(devGroupPostsProvider);
      expect(posts, hasLength(1));
      expect(posts.first.groupType, GroupType.mentor);
      expect(posts.first.title, 'Weekly Mentorship Check-in');
      expect(find.text('Weekly Mentorship Check-in'), findsOneWidget);

      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Latest mentor post'), findsOneWidget);
      await tester.tap(find.text('Common Feed'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly Mentorship Check-in'), findsNothing);
      expect(find.text('Year 1 · All departments'), findsOneWidget);
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Visible to all Year 1'), findsOneWidget);
      await tester.enterText(fields.first, 'First-year orientation');
      await tester.enterText(fields.at(1), 'Meet at the auditorium.');
      await tester.ensureVisible(find.text('Publish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      final shared = container.read(devGroupPostsProvider).first;
      expect(shared.groupType, GroupType.mentorYear);
      expect(shared.toInsertJson()['mentor_year'], 1);
      expect(find.text('First-year orientation'), findsOneWidget);
      await tester.tap(find.text('Posts'));
      await tester.pumpAndSettle();
      expect(find.text('First-year orientation'), findsNothing);
      expect(find.text('Weekly Mentorship Check-in'), findsOneWidget);
    });

    testWidgets(
        'unassigned students can open only their year from a notification',
        (tester) async {
      final container =
          _makeDevContainer(role: DevPreviewRole.student, year: 2);
      addTearDown(container.dispose);
      container.read(devGroupPostsProvider.notifier).state = [
        for (final year in [1, 2])
          GroupPostModel(
            id: 'shared-$year',
            authorId: 'mentor',
            groupType: GroupType.mentorYear,
            mentorYear: year,
            title: 'Orientation $year',
            body: 'Welcome',
            isApproved: true,
            createdAt: DateTime(2026),
          ),
      ];
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MentorshipScreen(openCommon: true)),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Year 2 · All departments'), findsOneWidget);
      expect(find.text('Common updates'), findsNothing);
      expect(find.byTooltip('Search common feed'), findsOneWidget);
      expect(find.text('Orientation 2'), findsOneWidget);
      expect(find.text('Orientation 1'), findsNothing);
      expect(find.text('Post'), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });
  });

  group('MentorshipScreen (Normal student view)', () {
    testWidgets('shows assigned mentor and posts read-only without post/delete',
        (tester) async {
      final client = _MockClient();
      final auth = _MockAuth();
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentUser).thenReturn(null);

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (_) => DevRoleNotifier()..setRole(DevPreviewRole.student)),
          notificationsControllerProvider
              .overrideWith((_) => Stream.value(const [])),
          myAssignedMentorsProvider.overrideWith(
            (_) async => [
              const AssignedMentorInfo(
                mentorId: 'mentor-1',
                fullName: 'Senior Mentor',
                rollNo: 'BT22CSE005',
                email: 'mentor@students.vnit.ac.in',
                year: 4,
                departmentCode: 'CSE',
              ),
            ],
          ),
          menteeMentorPostsProvider.overrideWith(
            (_) => Stream.value([
              GroupPostModel(
                id: 'mp-1',
                authorId: 'mentor-1',
                groupType: GroupType.mentor,
                title: 'Orientation Guide',
                body: 'Welcome to VNIT!',
                isApproved: true,
                createdAt: DateTime(2026, 8, 5),
                authorName: 'Senior Mentor',
                authorRole: 'Student Mentor',
              ),
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: MentorshipScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Senior Mentor'), findsWidgets);
      expect(find.text('Orientation Guide'), findsOneWidget);
      // Normal student cannot post or delete
      expect(find.text('Post'), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });
  });

  group('CouncilMentorsTab', () {
    testWidgets('shows only names by department', (tester) async {
      final container = _makeDevContainer(role: DevPreviewRole.councilMember);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: CouncilMentorsTab())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Student Mentors'), findsOneWidget);
      expect(find.text('VNIT Test Student'), findsOneWidget);
      expect(find.text('CSE'), findsOneWidget);
      expect(find.byTooltip('Remove mentor'), findsNothing);
      expect(find.text('BT21CSE001'), findsNothing);
    });
  });
}
