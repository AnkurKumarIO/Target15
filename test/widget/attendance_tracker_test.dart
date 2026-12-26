import 'package:college_buddy/features/attendance/data/attendance_controller.dart';
import 'package:college_buddy/features/attendance/presentation/screens/attendance_tracker_screen.dart';
import 'package:college_buddy/features/attendance/presentation/screens/subject_attendance_calendar_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Attendance tracker Home, floating Add Subject, Mark Attendance, and read-only calendar work end-to-end',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final router = GoRouter(
      initialLocation: '/attendance',
      routes: [
        GoRoute(
          path: '/attendance',
          builder: (_, __) => const AttendanceTrackerScreen(),
        ),
        GoRoute(
          path: '/attendance/:id',
          builder: (_, state) => SubjectAttendanceCalendarScreen(
            subjectId: state.pathParameters['id']!,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Empty state shows local disclaimer at top + floating oval Add Subject button
    expect(find.textContaining('Personal reference only:'), findsOneWidget);
    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.shape, isA<StadiumBorder>());
    expect(find.text('Add a subject'), findsOneWidget);

    // Add subject asking only for name
    await tester.tap(find.text('Add a subject'));
    await tester.pumpAndSettle();
    expect(find.text('Subject Name'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Algorithms');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('Algorithms'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Click to view details'), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    // Disclaimer moves below the subjects list when non-empty
    final subjectY = tester.getTopLeft(find.text('Algorithms')).dy;
    final disclaimerY =
        tester.getTopLeft(find.textContaining('Personal reference only:')).dy;
    expect(subjectY, lessThan(disclaimerY));

    // Switch to Mark Attendance tab
    await tester.tap(find.text('Mark Attendance'));
    await tester.pumpAndSettle();

    // FAB disappears on Mark Attendance tab; reminder shows below calendar and above subjects
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(
      find.text("Don't mark Present or Absent if no lecture is scheduled."),
      findsOneWidget,
    );
    expect(find.textContaining('Selected: Today ·'), findsOneWidget);

    // Mark today Present -> 100%, then reverse Present -> 0%, then mark Present again
    await tester.ensureVisible(find.text('Present'));
    await tester.tap(find.text('Present'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);

    await tester.ensureVisible(find.text('Present'));
    await tester.tap(find.text('Present'));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);

    await tester.ensureVisible(find.text('Present'));
    await tester.tap(find.text('Present'));
    await tester.pumpAndSettle();

    // Select a different date (or yesterday) when day > 1, or mark another subject scenario
    final now = DateTime.now();
    if (now.day > 1) {
      await tester.ensureVisible(find.text('${now.day - 1}').first);
      await tester.tap(find.text('${now.day - 1}').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Selected: Yesterday ·'), findsOneWidget);
      await tester.ensureVisible(find.text('Absent'));
      await tester.tap(find.text('Absent'));
      await tester.pumpAndSettle();
      // 1 present (today) + 1 absent (yesterday) = 50%
      expect(find.text('50%'), findsOneWidget);
    }

    // Switch back to Home tab
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    if (now.day > 1) {
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Attendance is low'), findsOneWidget);
    }

    // Open read-only subject calendar detail
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    expect(
      find.byType(SubjectAttendanceCalendarScreen),
      findsOneWidget,
    );
    expect(
      find.text('View only — edit in Mark Attendance tab'),
      findsOneWidget,
    );

    // Tapping a day on read-only calendar does not change attendance
    await tester.tap(find.text('${now.day}').first);
    await tester.pumpAndSettle();
    expect(find.text(now.day > 1 ? '50%' : '100%'), findsOneWidget);
  });
}
