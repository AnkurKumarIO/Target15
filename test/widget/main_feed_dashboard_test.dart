import 'package:college_buddy/features/council/presentation/widgets/institute_destination.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/features/admin/data/admin_providers.dart';
import 'package:college_buddy/features/admin/data/admin_repository.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/presentation/screens/council_dashboard_screen.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_feed_tab.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

void main() {
  testWidgets('Student View hides Home creation and dashboard management',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container
        .read(devRoleProvider.notifier)
        .setRole(DevPreviewRole.councilMember);
    expect(container.read(canCreateCampusPostProvider), isTrue);
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pump(Duration.zero);
    expect(container.read(canCreateCampusPostProvider), isFalse);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: MainFeedTab()))));
    expect(find.text('Create post'), findsNothing);
    expect(find.byTooltip('Delete post'), findsNothing);
  });

  for (final admin in [false, true]) {
    testWidgets(
        'Dashboard posts and deletes independently of Home filters, admin=$admin',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 820);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = _Client();
      final auth = _Auth();
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentUser).thenReturn(null);
      final container = ProviderContainer(overrides: [
        supabaseClientProvider.overrideWithValue(client),
        devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
        devRoleProvider.overrideWith((_) => DevRoleNotifier()
          ..setRole(
              admin ? DevPreviewRole.admin : DevPreviewRole.councilMember)),
        overviewStatsProvider.overrideWith((_) async => const <String, int>{}),
        studentMentorsProvider.overrideWith((_) async => const [
          (department: 'ECE', name: 'Maya'),
          (department: 'CSE', name: 'Zoya'),
          (department: 'CSE', name: 'aarav'),
        ]),
        adminStatsProvider.overrideWith((_) async => const AdminStats(
            totalStudents: 1,
            onboardedStudents: 1,
            totalDepartments: 1,
            totalClubs: 1,
            totalClasses: 1,
            pendingPosts: 0,
            totalPosts: 1)),
        allClassesSummaryProvider.overrideWith((_) async => const []),
        pendingApprovalsProvider.overrideWith((_) => Stream.value(const [])),
        notificationsControllerProvider
            .overrideWith((_) => Stream.value(const [])),
      ]);
      addTearDown(container.dispose);
      container.read(campusFeedFilterProvider.notifier).state =
          const FeedFilter(clubId: 'unrelated');
      container.read(devCampusPostOverridesProvider.notifier).state = [
        CampusPostModel(
            id: 'example',
            authorId: 'another',
            kind: PostKind.notice,
            title: 'Campus meeting',
            body: 'Tomorrow',
            createdAt: DateTime(2026),
            status: PostStatus.approved)
      ];
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: admin ? AppTheme.lightTheme : AppTheme.darkTheme,
              home: admin
                  ? const AdminDashboardScreen()
                  : const CouncilDashboardScreen())));
      await tester.pumpAndSettle();
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
      }
      // Open the real directory directly from a phone-sized Overview.
      await tester.tap(find.byKey(const ValueKey(InstituteDestination.mentors)));
      await tester.pumpAndSettle();
      expect(find.text('Student Mentors'), findsOneWidget);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('CSE'), lessThan(top('ECE')));
      expect(top('aarav'), lessThan(top('Zoya')));
      expect(top('Zoya'), lessThan(top('ECE')));
      await tester.ensureVisible(find.text('Main Feed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main Feed'));
      await tester.pumpAndSettle();
      expect(find.byType(MainFeedTab), findsOneWidget);
      expect(find.text('Campus meeting'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete post').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Campus meeting'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete post').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Campus meeting'), findsNothing);
      expect(container.read(deletedDevCampusIdsProvider), contains('example'));
      await tester.tap(find.text('Create post'));
      await tester.pumpAndSettle();
      expect(find.byType(CreatePostSheet), findsOneWidget);
      expect(find.text('Audience'), admin ? findsNothing : findsOneWidget);
      await tester.tap(find.text('Notice'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
          of: find.byType(CreatePostSheet),
          matching: find.byType(TextFormField));
      await tester.enterText(fields.at(0), 'New campus notice');
      await tester.enterText(fields.at(1), 'Library hours');
      await tester.ensureVisible(find.text('Submit Post'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Post'));
      await tester.pumpAndSettle();
      expect(find.byType(CreatePostSheet), findsNothing);
      final created = container.read(devCampusPostOverridesProvider).first;
      expect(created.title, 'New campus notice');
      expect(created.status, admin ? PostStatus.pending : PostStatus.approved);
      expect(find.text(created.title), admin ? findsNothing : findsOneWidget);
      expect(container.read(campusFeedFilterProvider).clubId, 'unrelated');
    });
  }
}
