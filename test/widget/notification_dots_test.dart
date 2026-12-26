import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/unread_red_dot.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/club_detail_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/clubs_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/sports_screen.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/notifications/data/notifications_repository.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _FakeNotificationsRepository implements NotificationsRepository {
  final List<String> markedIds = [];

  @override
  Future<void> markAsRead(String id) async {
    markedIds.add(id);
  }

  @override
  Future<void> markIdsAsRead(String uid, Iterable<String> ids) async {
    markedIds.addAll(ids);
  }

  @override
  Future<void> markAllAsRead(String uid, DateTime through) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository(this._profile);
  final ProfileModel _profile;

  @override
  Future<ProfileModel?> getProfile(String userId) async => _profile;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const user = User(
    id: 'student-1',
    appMetadata: <String, dynamic>{'provider': 'google'},
    userMetadata: <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-12-01T00:00:00.000Z',
    email: 'student1@students.vnit.ac.in',
  );

  const dept = DepartmentModel(
    id: 'dept-cse',
    name: 'Computer Science and Engineering',
    code: 'CSE',
  );
  const cls = ClassModel(
    id: 'cls-cse-1a',
    departmentId: 'dept-cse',
    year: 1,
    section: 'A',
  );
  const studentProfile = ProfileModel(
    id: 'student-1',
    email: 'student1@students.vnit.ac.in',
    fullName: 'Ananya Rao',
    rollNo: 'BT25CSE002',
    departmentId: 'dept-cse',
    year: 1,
    classId: 'cls-cse-1a',
    isOnboarded: true,
    department: dept,
    classModel: cls,
  );
  const studentRoles = UserRolesState(
    roles: [
      UserRoleModel(id: 'r-1', userId: 'student-1', role: AppRole.student),
    ],
  );

  NotificationModel makeNotif(String id, String route) => NotificationModel(
        id: id,
        userId: 'student-1',
        title: 'Notice $id',
        body: 'Tap to view',
        type: AppNotificationType.general,
        targetRoute: route,
        createdAt: DateTime(2026, 12, 14, 10, 0),
        isRead: false,
      );

  group('Unread dot providers & student notification routing', () {
    test('maps DR, TNP, Class, Club, Sports, Intramural, and L&F dots', () {
      final items = [
        makeNotif('n-dept', '/dept-notices'),
        makeNotif('n-tnp', '/tnp'),
        makeNotif('n-class', '/academics'),
        makeNotif('n-club', '/clubs/club-acm'),
        makeNotif('n-sports', '/sports-feed'),
        makeNotif('n-intra', '/sports'),
        makeNotif('n-lf', '/lost-found'),
      ];

      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith((ref) => user),
          notificationsControllerProvider
              .overrideWith((ref) => Stream.value(items)),
        ],
      );
      addTearDown(container.dispose);

      // Prime the stream provider
      container.listen(notificationsControllerProvider, (_, __) {});
      return Future<void>.delayed(Duration.zero).then((_) {
        expect(container.read(unreadNotificationsCountProvider), 7);
        expect(container.read(hasUnreadAcademicsClassProvider), isTrue);
        expect(container.read(hasUnreadAcademicsDeptProvider), isTrue);
        expect(container.read(hasUnreadAcademicsTnpProvider), isTrue);
        expect(container.read(hasUnreadAcademicsAnyProvider), isTrue);
        expect(container.read(unreadClubIdsProvider), {'club-acm'});
        expect(container.read(hasUnreadClubsAnyProvider), isTrue);
        expect(container.read(hasUnreadSportsMainProvider), isTrue);
        expect(container.read(hasUnreadIntramuralProvider), isTrue);
        expect(container.read(hasUnreadSportsAnyProvider), isTrue);
        expect(container.read(hasUnreadLostFoundProvider), isTrue);
      });
    });

    test('resolveNotificationNavigationRoute directs students into shell tabs',
        () {
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('1', '/dept-notices'),
          studentRoles,
        ),
        '/academics?tab=dept',
      );
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('2', '/tnp'),
          studentRoles,
        ),
        '/academics?tab=tnp',
      );
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('3', '/sports-feed'),
          studentRoles,
        ),
        '/sports',
      );
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('4', '/sports'),
          studentRoles,
        ),
        '/sports?tab=intramural',
      );
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('5', '/clubs/club-acm'),
          studentRoles,
        ),
        '/clubs/club-acm',
      );

      final tnpRoles = UserRolesState(
        roles: const [
          UserRoleModel(id: 'r-1', userId: 'student-1', role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'd-1',
            departmentId: 'dept-cse',
            userId: 'student-1',
            post: 'tnp_rep',
            canPost: true,
            canManageMembers: false,
            createdAt: DateTime(2026, 12, 1),
          ),
        ],
      );
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('2', '/tnp'),
          tnpRoles,
          isStudentView: false,
        ),
        '/tnp',
      );
      expect(
        resolveNotificationNavigationRoute(
          makeNotif('2', '/tnp'),
          tnpRoles,
          isStudentView: true,
        ),
        '/academics?tab=tnp',
      );
    });
  });

  group('Red dot indicators & auto-clearing when viewed', () {
    testWidgets(
        'TNP notification shows dot on TNP tab and clears both tab dot and bell when TNP is opened',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final profileRepo = _FakeProfileRepository(studentProfile);
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(user);
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          currentUserProvider.overrideWith((ref) => user),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              profileRepo,
              user.id,
              userEmail: studentProfile.email,
            ),
          ),
          effectiveUserRolesProvider.overrideWith(
            (ref) => const AsyncValue.data(studentRoles),
          ),
          crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
          notificationsRepositoryProvider.overrideWithValue(repo),
          notificationsControllerProvider.overrideWith(
            (ref) => Stream.value([makeNotif('notif-tnp-1', '/tnp')]),
          ),
          classPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          departmentPostsProvider
              .overrideWith((ref, id) => Stream.value(const [])),
          tnpPostsProvider.overrideWith(
            (ref, id) => Stream.value([
              GroupPostModel(
                id: 'gp-tnp-1',
                authorId: 'tnp-rep-1',
                groupType: GroupType.tnp,
                departmentId: 'dept-cse',
                title: 'Google Internship Drive',
                body: 'Apply by Friday.',
                isApproved: true,
                createdAt: DateTime(2026, 12, 14, 9, 0),
              ),
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);

      container.read(activeShellBranchProvider.notifier).state = 1;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: AcademicsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // Still on Class tab (index 0): TNP dot & Academics/bell count must remain
      expect(find.byType(UnreadRedDot), findsOneWidget);
      expect(container.read(hasUnreadAcademicsTnpProvider), isTrue);
      expect(container.read(hasUnreadAcademicsAnyProvider), isTrue);
      expect(container.read(unreadNotificationsCountProvider), 1);
      expect(repo.markedIds, isEmpty);

      // Tap the TNP tab to read the TNP notice
      await tester.tap(find.text('TNP'));
      await tester.pumpAndSettle();

      expect(find.text('Google Internship Drive'), findsOneWidget);
      expect(repo.markedIds, ['notif-tnp-1']);
      expect(container.read(hasUnreadAcademicsTnpProvider), isFalse);
      expect(container.read(hasUnreadAcademicsAnyProvider), isFalse);
      expect(container.read(unreadNotificationsCountProvider), 0);
      expect(find.byType(UnreadRedDot), findsNothing);
    });

    testWidgets(
        'Hidden Academics tab does not clear unread notifications while user is on Home',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final profileRepo = _FakeProfileRepository(studentProfile);
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(user);
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          currentUserProvider.overrideWith((ref) => user),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              profileRepo,
              user.id,
              userEmail: studentProfile.email,
            ),
          ),
          effectiveUserRolesProvider.overrideWith(
            (ref) => const AsyncValue.data(studentRoles),
          ),
          crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
          notificationsRepositoryProvider.overrideWithValue(repo),
          notificationsControllerProvider.overrideWith(
            (ref) => Stream.value([makeNotif('notif-class-1', '/academics')]),
          ),
          classPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          departmentPostsProvider
              .overrideWith((ref, id) => Stream.value(const [])),
          tnpPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      // Branch 2 = Home (Academics is mounted offstage in IndexedStack)
      container.read(activeShellBranchProvider.notifier).state = 2;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: AcademicsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(hasUnreadAcademicsClassProvider), isTrue);
      expect(container.read(unreadNotificationsCountProvider), 1);
      expect(repo.markedIds, isEmpty);
    });

    testWidgets(
        'Club card shows red dot and opening the club clears both card dot and bell count',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final profileRepo = _FakeProfileRepository(studentProfile);
      const clubs = [
        ClubModel(
          id: 'club-acm',
          name: 'ACM Student Chapter',
          status: 'active',
          isFollowing: true,
        ),
        ClubModel(
          id: 'club-ieee',
          name: 'IEEE Student Branch',
          status: 'active',
          isFollowing: false,
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith((ref) => user),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              profileRepo,
              user.id,
              userEmail: studentProfile.email,
            ),
          ),
          effectiveUserRolesProvider.overrideWith(
            (ref) => const AsyncValue.data(studentRoles),
          ),
          crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
          notificationsRepositoryProvider.overrideWithValue(repo),
          notificationsControllerProvider.overrideWith(
            (ref) =>
                Stream.value([makeNotif('notif-club-1', '/clubs/club-acm')]),
          ),
          clubsListProvider.overrideWith((ref) async => clubs),
          clubFollowedIdsProvider.overrideWith((ref) async => {'club-acm'}),
          clubPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: ClubsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UnreadRedDot), findsOneWidget);
      expect(container.read(unreadNotificationsCountProvider), 1);

      // Navigate into ClubDetailScreen
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ClubDetailScreen(clubId: 'club-acm'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.markedIds, ['notif-club-1']);
      expect(container.read(unreadClubIdsProvider), isEmpty);
      expect(container.read(hasUnreadClubsAnyProvider), isFalse);
      expect(container.read(unreadNotificationsCountProvider), 0);
    });

    testWidgets(
        'Sports & Intramural tabs show red dots for 1st-year student and clear when read',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final profileRepo = _FakeProfileRepository(studentProfile);
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(user);
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          currentUserProvider.overrideWith((ref) => user),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              profileRepo,
              user.id,
              userEmail: studentProfile.email,
            ),
          ),
          effectiveUserRolesProvider.overrideWith(
            (ref) => const AsyncValue.data(studentRoles),
          ),
          crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
          notificationsRepositoryProvider.overrideWithValue(repo),
          notificationsControllerProvider.overrideWith(
            (ref) => Stream.value([
              makeNotif('notif-sports-1', '/sports-feed'),
              makeNotif('notif-intra-1', '/sports'),
            ]),
          ),
          sportsPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
          intramuralPostsProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      container.read(activeShellBranchProvider.notifier).state = 3;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: SportsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // Sports tab (index 0) auto-cleared, Intramural tab (index 1) still has dot
      expect(repo.markedIds, ['notif-sports-1']);
      expect(container.read(hasUnreadSportsMainProvider), isFalse);
      expect(container.read(hasUnreadIntramuralProvider), isTrue);
      expect(container.read(unreadNotificationsCountProvider), 1);
      expect(find.byType(UnreadRedDot), findsOneWidget);

      await tester.tap(find.text('Intramural'));
      await tester.pumpAndSettle();

      expect(repo.markedIds, ['notif-sports-1', 'notif-intra-1']);
      expect(container.read(hasUnreadIntramuralProvider), isFalse);
      expect(container.read(hasUnreadSportsAnyProvider), isFalse);
      expect(container.read(unreadNotificationsCountProvider), 0);
      expect(find.byType(UnreadRedDot), findsNothing);
    });
  });
}
