import 'package:college_buddy/core/constants/app_colors.dart';
import 'package:college_buddy/core/constants/app_spacing.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/router/app_router.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/attendance/data/attendance_controller.dart';
import 'package:college_buddy/features/attendance/presentation/screens/attendance_tracker_screen.dart';
import 'package:college_buddy/features/study_buddy/presentation/screens/set_reminders_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/sports_screen.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/council/presentation/screens/student_council_directory_screen.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_page_placeholder.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:college_buddy/features/update/data/app_update_service.dart';
import 'package:college_buddy/providers/feed_provider.dart';
import 'package:college_buddy/screens/lf/feed_screen.dart';
import 'package:college_buddy/services/post_service.dart';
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

  @override
  Future<ProfileModel?> getProfile(String userId) async => _profile;

  @override
  Future<List<ClassModel>> getClassesByDepartmentAndYear({
    required String departmentId,
    required int year,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
    testWidgets(
        'dark=$dark AppShell has Clubs, Academics, Home, Sports, Profile bottom tabs and top-right hamburger drawer with Lost & Found, Settings, and Log Out',
        (tester) async {
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      const user = User(
        id: 'student-1',
        appMetadata: <String, dynamic>{'provider': 'google'},
        userMetadata: <String, dynamic>{},
        aud: 'authenticated',
        createdAt: '2026-12-01T00:00:00.000Z',
        email: 'student1@students.vnit.ac.in',
      );
      const profile = ProfileModel(
        id: 'student-1',
        email: 'student1@students.vnit.ac.in',
        fullName: 'Ananya Rao',
        rollNo: 'BT23CSE002',
        departmentId: 'dept-cse',
        year: 2,
        isOnboarded: true,
        department: DepartmentModel(
          id: 'dept-cse',
          name: 'Computer Science and Engineering',
          code: 'CSE',
        ),
      );
      const roles = UserRolesState(
        roles: [
          UserRoleModel(id: 'r-1', userId: 'student-1', role: AppRole.student),
        ],
      );

      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(user);
      when(() => mockAuth.onAuthStateChange)
          .thenAnswer((_) => const Stream<AuthState>.empty());

      final repo = _FakeProfileRepository(profile);
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          currentUserProvider.overrideWith((ref) => user),
          profileRepositoryProvider.overrideWithValue(repo),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              repo,
              user.id,
              userEmail: profile.email,
            ),
          ),
          effectiveUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          rawUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          upcomingCampusEventsProvider.overrideWith((ref) async => const []),
          campusFeedProvider.overrideWith((ref) => Stream.value(const [])),
          pendingApprovalsProvider
              .overrideWith((ref) => Stream.value(const [])),
          canCreateCampusPostProvider.overrideWith((ref) => false),
          crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
          scMembersProvider.overrideWith((ref) async => const [
                ScMemberAssignment(
                  rowId: 'sc-1',
                  userId: 'u-sc-1',
                  fullName: 'Aarav Sharma',
                  rollNo: 'BT22CSE001',
                  email: 'aarav@students.vnit.ac.in',
                  portfolio: 'General Secretary (Male)',
                ),
              ]),
          clubsListProvider.overrideWith((ref) async => const []),
          classPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          departmentPostsProvider
              .overrideWith((ref, id) => Stream.value(const [])),
          tnpPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          sportsPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          intramuralPostsProvider.overrideWith((ref) => Stream.value(const [])),
          notificationsControllerProvider
              .overrideWith((ref) => Stream.value(const [])),
          unreadNotificationsCountProvider.overrideWith((ref) => 0),
          pendingUpdateProvider.overrideWith((ref) async => null),
          postServiceProvider.overrideWith((ref) => PostService()),
          sharedPreferencesProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      container.read(currentProfileProvider);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      final router = container.read(appRouterProvider);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(theme: theme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Top-right has notifications & hamburger menu, no settings or profile icon buttons
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byTooltip('Settings'), findsNothing);
      expect(find.byTooltip('My Profile'), findsNothing);

      // Bottom NavigationBar has Clubs, Academics, Home, Sports, Profile (5 tabs)
      // wrapped in a sleek floating rounded dock container.
      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);
      final pillClip = tester.widget<ClipRRect>(
        find.ancestor(of: navBar, matching: find.byType(ClipRRect)).first,
      );
      expect(
        pillClip.borderRadius,
        BorderRadius.circular(AppSpacing.radiusXl - 1),
      );
      final navContainer = tester.widget<Container>(
        find.ancestor(of: navBar, matching: find.byType(Container)).first,
      );
      final navDecoration = navContainer.decoration! as BoxDecoration;
      expect(navDecoration.border, isNull);
      final navForegroundDecoration =
          navContainer.foregroundDecoration! as BoxDecoration;
      expect(navForegroundDecoration.border!.top.width, 1);
      expect(
        navForegroundDecoration.border!.top.color,
        AppColors.adaptiveBorder(dark ? Brightness.dark : Brightness.light),
      );
      final screenWidth =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      final navRect = tester.getRect(navBar);
      expect(navRect.left, greaterThan(0));
      expect(navRect.right, lessThan(screenWidth));
      expect(navRect.height, 52);
      final firstNavIcon =
          find.descendant(of: navBar, matching: find.byType(Icon)).first;
      expect(
        tester.getTopLeft(firstNavIcon).dy - navRect.top,
        lessThanOrEqualTo(7),
      );
      final navTheme = NavigationBarTheme.of(tester.element(navBar));
      expect(navTheme.indicatorColor,
          dark ? AppColors.gold.withValues(alpha: .14) : AppColors.champagne);
      expect(navTheme.iconTheme!.resolve({WidgetState.selected})!.color,
          dark ? AppColors.gold : AppColors.bronze);
      expect(navTheme.iconTheme!.resolve({WidgetState.selected})!.size, 25);
      final navLabels = tester
          .widgetList<NavigationDestination>(
            find.descendant(
                of: navBar, matching: find.byType(NavigationDestination)),
          )
          .map((d) => d.label)
          .toList();
      expect(navLabels, ['Clubs', 'Academics', 'Home', 'Sports', 'Profile']);

      await tester
          .tap(find.descendant(of: navBar, matching: find.text('Clubs')));
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.textContaining('·  0')),
          findsOneWidget);
      // Tap Sports (4th tab)
      await tester
          .tap(find.descendant(of: navBar, matching: find.text('Sports')));
      await tester.pumpAndSettle();
      expect(find.byType(SportsScreen), findsOneWidget);

      // Tap Profile (5th tab) — renders ProfileScreen embedded without duplicate AppBar
      await tester
          .tap(find.descendant(of: navBar, matching: find.text('Profile')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Ananya Rao'), findsOneWidget);

      // Open top-right hamburger drawer
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();

      final drawer = find.byType(Drawer);
      expect(drawer, findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('Clubs')),
          findsNothing);
      expect(find.descendant(of: drawer, matching: find.text('Academics')),
          findsNothing);
      expect(find.descendant(of: drawer, matching: find.text('Home')),
          findsNothing);
      expect(find.descendant(of: drawer, matching: find.text('Sports')),
          findsNothing);
      expect(find.descendant(of: drawer, matching: find.text('Saved Items')),
          findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('Lost & Found')),
          findsOneWidget);
      expect(
          find.descendant(of: drawer, matching: find.text('Student Council')),
          findsOneWidget);
      expect(
          find.descendant(
              of: drawer, matching: find.text('Attendance Tracker')),
          findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('Set reminders')),
          findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('Profile')),
          findsNothing);
      expect(find.descendant(of: drawer, matching: find.text('Settings')),
          findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('Log Out')),
          findsOneWidget);

      // Settings appears above Log Out at the bottom
      final settingsTop = tester
          .getTopLeft(
              find.descendant(of: drawer, matching: find.text('Settings')))
          .dy;
      final logoutTop = tester
          .getTopLeft(
              find.descendant(of: drawer, matching: find.text('Log Out')))
          .dy;
      expect(settingsTop, lessThan(logoutTop));

      // Tapping Lost & Found in drawer navigates to LostFoundFeedScreen
      await tester.tap(
          find.descendant(of: drawer, matching: find.text('Lost & Found')));
      await tester.pumpAndSettle();
      expect(find.byType(LostFoundFeedScreen), findsOneWidget);

      // Navigate back, open drawer -> Student Council opens hierarchical directory
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.descendant(
          of: find.byType(Drawer), matching: find.text('Student Council')));
      await tester.tap(find.descendant(
          of: find.byType(Drawer), matching: find.text('Student Council')));
      await tester.pumpAndSettle();
      expect(find.byType(StudentCouncilDirectoryScreen), findsOneWidget);
      expect(find.text('Student Council'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);

      // Navigate back, open drawer -> Attendance Tracker opens local attendance tracker
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.descendant(
          of: find.byType(Drawer), matching: find.text('Attendance Tracker')));
      await tester.tap(find.descendant(
          of: find.byType(Drawer), matching: find.text('Attendance Tracker')));
      await tester.pumpAndSettle();
      expect(find.byType(AttendanceTrackerScreen), findsOneWidget);

      // Navigate back, open drawer -> Set reminders opens the local reminder screen
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.descendant(
          of: find.byType(Drawer), matching: find.text('Set reminders')));
      await tester.tap(find.descendant(
          of: find.byType(Drawer), matching: find.text('Set reminders')));
      await tester.pumpAndSettle();
      expect(find.byType(SetRemindersScreen), findsOneWidget);
      expect(
          find.text(
              'Local alerts: 24h, 10h, 5h, and 1h before, plus at the reminder time.'),
          findsOneWidget);

      // Navigate back, open drawer -> Settings
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(Drawer), matching: find.text('Settings')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Close Settings and return to AppShell
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to Academics -> TNP tab, then press system Back:
      // should land on Home first, and only allow app exit from Home.
      await tester
          .tap(find.descendant(of: navBar, matching: find.text('Academics')));
      await tester.pumpAndSettle();
      expect(find.byType(AcademicsScreen), findsOneWidget);
      await tester.tap(find.text('TNP'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MainPagePlaceholder), findsOneWidget);
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 2);

      // On Home, PopScope allows system Back to pop/exit
      final homePopScope = tester.widget<PopScope<dynamic>>(
        find.byWidgetPredicate((w) => w is PopScope).first,
      );
      expect(homePopScope.canPop, isTrue);

      // Opening drawer on Academics lets system Back close drawer without leaving Academics
      await tester
          .tap(find.descendant(of: navBar, matching: find.text('Academics')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 1);
    });
  }

  testWidgets(
    'Bottom NavigationBar height is not inflated by system top/bottom padding',
    (tester) async {
      tester.view.padding = const FakeViewPadding(top: 120, bottom: 144);
      addTearDown(tester.view.resetPadding);

      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      const user = User(
        id: 'student-1',
        appMetadata: <String, dynamic>{'provider': 'google'},
        userMetadata: <String, dynamic>{},
        aud: 'authenticated',
        createdAt: '2026-12-01T00:00:00.000Z',
        email: 'student1@students.vnit.ac.in',
      );
      const profile = ProfileModel(
        id: 'student-1',
        email: 'student1@students.vnit.ac.in',
        fullName: 'Ananya Rao',
        rollNo: 'BT23CSE002',
        departmentId: 'dept-cse',
        year: 2,
        isOnboarded: true,
        department: DepartmentModel(
          id: 'dept-cse',
          name: 'Computer Science and Engineering',
          code: 'CSE',
        ),
      );
      const roles = UserRolesState(
        roles: [
          UserRoleModel(id: 'r-1', userId: 'student-1', role: AppRole.student),
        ],
      );

      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(user);
      when(() => mockAuth.onAuthStateChange)
          .thenAnswer((_) => const Stream<AuthState>.empty());

      final repo = _FakeProfileRepository(profile);
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          currentUserProvider.overrideWith((ref) => user),
          profileRepositoryProvider.overrideWithValue(repo),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              repo,
              user.id,
              userEmail: profile.email,
            ),
          ),
          effectiveUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          rawUserRolesProvider
              .overrideWith((ref) => const AsyncValue.data(roles)),
          upcomingCampusEventsProvider.overrideWith((ref) async => const []),
          campusFeedProvider.overrideWith((ref) => Stream.value(const [])),
          pendingApprovalsProvider
              .overrideWith((ref) => Stream.value(const [])),
          canCreateCampusPostProvider.overrideWith((ref) => false),
          crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
          scMembersProvider.overrideWith((ref) async => const []),
          clubsListProvider.overrideWith((ref) async => const []),
          classPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          departmentPostsProvider
              .overrideWith((ref, id) => Stream.value(const [])),
          tnpPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          sportsPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          intramuralPostsProvider.overrideWith((ref) => Stream.value(const [])),
          notificationsControllerProvider
              .overrideWith((ref) => Stream.value(const [])),
          unreadNotificationsCountProvider.overrideWith((ref) => 0),
          pendingUpdateProvider.overrideWith((ref) async => null),
          postServiceProvider.overrideWith((ref) => PostService()),
          sharedPreferencesProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      container.read(currentProfileProvider);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      final router = container.read(appRouterProvider);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);
      final navRect = tester.getRect(navBar);
      expect(navRect.height, lessThanOrEqualTo(64));
    },
  );
}
