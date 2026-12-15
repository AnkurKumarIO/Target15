import 'package:college_buddy/features/admin/presentation/screens/admin_feedback_tabs.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/feedback/data/feedback_repository.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'AdminReviewsTab displays average rating, messages, and student identity',
      (tester) async {
    final repo = PreviewFeedbackRepository(
      initialReviews: [
        AppReviewRecord(
          id: 'r1',
          userId: 'u1',
          fullName: 'Aarav Sharma',
          rollNo: 'BT23CSE042',
          email: 'aarav@students.vnit.ac.in',
          rating: 5,
          message: 'Super clean UI!',
          appVersion: '1.0.16',
          platform: 'android',
          createdAt: DateTime(2026, 12, 15, 10, 30),
        ),
        AppReviewRecord(
          id: 'r2',
          userId: 'u2',
          fullName: 'Meera Nair',
          rollNo: 'BT24ECE011',
          email: 'meera@students.vnit.ac.in',
          rating: 4,
          message: '',
          appVersion: '1.0.16',
          platform: 'ios',
          createdAt: DateTime(2026, 12, 15, 11, 0),
        ),
      ],
    );

    final container = ProviderContainer(
      overrides: [
        devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
        devRoleProvider.overrideWith(
          (_) => DevRoleNotifier()..setRole(DevPreviewRole.admin),
        ),
        feedbackRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: AdminReviewsTab())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Average Rating'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('2 reviews'), findsOneWidget);

    expect(find.text('Super clean UI!'), findsOneWidget);
    expect(find.text('No written message'), findsOneWidget);

    expect(find.text('Name: Aarav Sharma'), findsOneWidget);
    expect(find.text('Enrolment No: BT23CSE042'), findsOneWidget);
    expect(find.text('Email: aarav@students.vnit.ac.in'), findsOneWidget);

    expect(find.text('Name: Meera Nair'), findsOneWidget);
    expect(find.text('Enrolment No: BT24ECE011'), findsOneWidget);
    expect(find.text('Email: meera@students.vnit.ac.in'), findsOneWidget);
  });

  testWidgets(
      'AdminProblemReportsTab displays student identity, filters, and toggles resolved status',
      (tester) async {
    final repo = PreviewFeedbackRepository(
      initialReports: [
        ProblemReportRecord(
          id: 'p1',
          userId: 'u1',
          fullName: 'Rohan Verma',
          rollNo: 'BT23MEC018',
          email: 'rohan@students.vnit.ac.in',
          message: 'Timetable PDF fails to download on cellular data',
          appVersion: '1.0.16',
          platform: 'android',
          status: 'unresolved',
          createdAt: DateTime(2026, 12, 15, 9, 15),
        ),
      ],
    );

    final container = ProviderContainer(
      overrides: [
        devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
        devRoleProvider.overrideWith(
          (_) => DevRoleNotifier()..setRole(DevPreviewRole.admin),
        ),
        feedbackRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child:
            const MaterialApp(home: Scaffold(body: AdminProblemReportsTab())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not Resolved'), findsOneWidget);
    expect(
      find.text('Timetable PDF fails to download on cellular data'),
      findsOneWidget,
    );
    expect(find.text('Name: Rohan Verma'), findsOneWidget);
    expect(find.text('Enrolment No: BT23MEC018'), findsOneWidget);
    expect(find.text('Email: rohan@students.vnit.ac.in'), findsOneWidget);

    // Mark Resolved
    await tester.tap(find.text('Mark Resolved'));
    await tester.pumpAndSettle();

    expect(repo.problemReports.single.isResolved, isTrue);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('Mark Not Resolved'), findsOneWidget);

    // Filter to Not Resolved -> empty
    await tester.tap(find.text('Not Resolved (0)'));
    await tester.pumpAndSettle();
    expect(find.text('No problem reports here'), findsOneWidget);

    // Filter back to Resolved and reopen
    await tester.tap(find.text('Resolved (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark Not Resolved'));
    await tester.pumpAndSettle();
    expect(repo.problemReports.single.isResolved, isFalse);
  });

  testWidgets('Non-admin users cannot access Admin feedback tabs',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveUserRolesProvider
              .overrideWithValue(const AsyncData(UserRolesState.empty())),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(child: AdminReviewsTab()),
                Expanded(child: AdminProblemReportsTab()),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Admin access required.'), findsNWidgets(2));
  });
}
