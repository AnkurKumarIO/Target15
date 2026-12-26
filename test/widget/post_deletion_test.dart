import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/data/communities_repository.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/dept_notices_feed_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/models/post_model.dart' show samplePosts;
import 'package:college_buddy/providers/feed_provider.dart';
import 'package:college_buddy/widgets/lf/feed_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

class _Repo extends Mock implements CampusFeedRepository {}

class _GroupRepo extends Mock implements CommunitiesRepository {}

void main() {
  bool allowed(DevPreviewRole role, PostSource source,
          {String? classId, bool own = false}) =>
      canDeletePost(
          source: source,
          userId: 'me',
          authorId: own ? 'me' : 'someone',
          roles: devRolesStateFor(role),
          classId: classId);

  test(
      'Only Lost & Found allows plain-student delete; campus/group require elevated roles',
      () {
    for (final source in PostSource.values) {
      expect(allowed(DevPreviewRole.student, source, own: true),
          source == PostSource.lostFound);
      expect(allowed(DevPreviewRole.student, source), isFalse);
      expect(allowed(DevPreviewRole.admin, source),
          source != PostSource.broadcast);
      expect(allowed(DevPreviewRole.councilMember, source),
          source == PostSource.campus);
    }
    expect(allowed(DevPreviewRole.cr, PostSource.group, classId: 'cls-cse-3a'),
        isTrue);
    expect(allowed(DevPreviewRole.cr, PostSource.group, classId: 'other'),
        isFalse);
    expect(
        allowed(DevPreviewRole.clubHead, PostSource.group, own: true), isTrue);
    expect(allowed(DevPreviewRole.clubHead, PostSource.group), isFalse);
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final status in PostStatus.values) {
    testWidgets(
        'Dashboard campus card lets elevated author delete a ${status.name} post, but student card hides it',
        (tester) async {
      final repo = _Repo();
      when(() => repo.deletePost('item')).thenAnswer((_) async {});
      final post = CampusPostModel(
          id: 'item',
          authorId: devUser.id,
          kind: PostKind.notice,
          status: status,
          title: 'Room change',
          body: 'Meet in 204',
          createdAt: DateTime.now());

      // Student Home CampusPostCard (default allowDelete: false) hides delete even for author.
      await tester.pumpWidget(ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(devUser),
            effectiveUserRolesProvider.overrideWithValue(
                AsyncData(devRolesStateFor(DevPreviewRole.dr))),
            campusFeedRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: CampusPostCard(post: post))))));
      expect(find.byTooltip('Delete post'), findsNothing);

      // Dashboard / MySubmissions CampusPostCard (allowDelete: true) lets elevated author delete,
      // and hides delete when studentViewMode is turned on.
      final container = ProviderContainer(overrides: [
        currentUserProvider.overrideWithValue(devUser),
        effectiveUserRolesProvider.overrideWith((ref) =>
            ref.watch(studentViewModeProvider)
                ? const AsyncData(UserRolesState.empty())
                : AsyncData(devRolesStateFor(DevPreviewRole.dr))),
        campusFeedRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: CampusPostCard(
            showStatusBadge: true,
            allowDelete: true,
            post: post,
          ))))));
      await tap(tester, find.byTooltip('Delete post'));
      await tap(tester, find.text('Cancel'));
      verifyNever(() => repo.deletePost(any()));
      await tap(tester, find.byTooltip('Delete post'));
      await tap(tester, find.text('Delete'));
      verify(() => repo.deletePost('item')).called(1);
      expect(find.text('Post deleted.'), findsOneWidget);

      container.read(studentViewModeProvider.notifier).state = true;
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete post'), findsNothing);
    });
  }

  testWidgets('A rejected delete does not report success', (tester) async {
    final repo = _Repo();
    when(() => repo.deletePost('item')).thenThrow(StateError('Denied'));
    await tester.pumpWidget(ProviderScope(
        overrides: [
          campusFeedRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
            home: Scaffold(
                body: Builder(
                    builder: (context) => TextButton(
                          onPressed: () => confirmPostDeletion(
                              context, PostSource.campus, 'item', 'Test post'),
                          child: const Text('Remove'),
                        ))))));
    await tap(tester, find.text('Remove'));
    await tap(tester, find.text('Delete'));
    expect(find.textContaining('Could not remove'), findsOneWidget);
    expect(find.text('Post deleted.'), findsNothing);
  });

  testWidgets(
      'Lost and Found menu keeps Resolve and removes only the chosen post',
      (tester) async {
    final post = samplePosts.first;
    final container = ProviderContainer(overrides: [
      currentUserProvider.overrideWithValue(
          User.fromJson({...devUser.toJson(), 'id': post.userId})),
      effectiveUserRolesProvider
          .overrideWithValue(const AsyncData(UserRolesState.empty())),
    ]);
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: FeedCard(
                      post: post,
                      currentUserId: post.userId,
                      currentUserName: post.userName))),
        )));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Post actions'));
    expect(find.text('Mark as resolved'), findsOneWidget);
    await tap(tester, find.text('Delete post'));
    await tap(tester, find.text('Delete'));
    final remaining = container.read(feedProvider).posts;
    expect(remaining.length, samplePosts.length - 1);
    expect(remaining.any((p) => p.id == post.id), isFalse);
  });

  for (final postRole in ['cr', 'acr']) {
    testWidgets(
        'Non-dev $postRole can delete another rep class announcement via repository',
        (tester) async {
      final groupRepo = _GroupRepo();
      when(() => groupRepo.deletePost('gp-other-1')).thenAnswer((_) async {});

      final roles = UserRolesState(
        roles: const [],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dcm-1',
            departmentId: 'dept-cse',
            userId: 'me',
            post: postRole,
            classId: 'cls-cse-3a',
            canPost: true,
            canManageMembers: false,
            createdAt: DateTime(2026, 12, 14),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(
              User.fromJson({...devUser.toJson(), 'id': 'me'}),
            ),
            effectiveUserRolesProvider.overrideWithValue(AsyncData(roles)),
            communitiesRepositoryProvider.overrideWithValue(groupRepo),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: GroupPostCard(
                  canDeleteAny: true,
                  post: GroupPostModel(
                    id: 'gp-other-1',
                    authorId: 'other-cr-or-acr',
                    authorName: 'Other Rep',
                    groupType: GroupType.classGroup,
                    classId: 'cls-cse-3a',
                    title: 'Quiz Tomorrow',
                    body: 'Bring calculators.',
                    createdAt: DateTime(2026, 12, 14, 10, 0),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Delete announcement'));
      await tap(tester, find.widgetWithText(ElevatedButton, 'Delete'));

      verify(() => groupRepo.deletePost('gp-other-1')).called(1);
      expect(find.text('Post deleted.'), findsOneWidget);
    });
  }

  testWidgets(
      'Department notices hide delete option in Academics & Student View, and only allow delete in DR dashboard',
      (tester) async {
    const drUser = User(
      id: 'dr-user-1',
      appMetadata: <String, dynamic>{'provider': 'google'},
      userMetadata: <String, dynamic>{},
      aud: 'authenticated',
      createdAt: '2026-12-01T00:00:00.000Z',
      email: 'dr@students.vnit.ac.in',
    );
    final deptPost = GroupPostModel(
      id: 'gp-dept-1',
      authorId: 'dr-user-1',
      authorName: 'DR CSE',
      groupType: GroupType.department,
      departmentId: 'dept-cse',
      title: 'HOD Meeting',
      body: 'Dept seminar at 4 PM.',
      createdAt: DateTime(2026, 12, 14, 11, 0),
    );
    final drRoles = UserRolesState(
      roles: const [],
      deptCouncilRoles: [
        DeptCouncilMemberModel(
          id: 'dcm-dr',
          departmentId: 'dept-cse',
          userId: 'dr-user-1',
          post: 'dr',
          canPost: true,
          canPostDeptNotices: true,
          canManageMembers: true,
          createdAt: DateTime(2026, 12, 1),
        ),
      ],
    );
    const drProfile = ProfileModel(
      id: 'dr-user-1',
      email: 'dr@students.vnit.ac.in',
      departmentId: 'dept-cse',
      year: 3,
      isOnboarded: true,
      department: DepartmentModel(
        id: 'dept-cse',
        name: 'Computer Science and Engineering',
        code: 'CSE',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWithValue(drUser),
        currentProfileProvider.overrideWith(
          (ref) => CurrentProfileNotifier(
            _FakeProfileRepoForDeleteTest(drProfile),
            drUser.id,
            userEmail: drUser.email,
            isDev: false,
          ),
        ),
        crCohortProvider.overrideWith((ref) async => const CrCohortInfo()),
        effectiveUserRolesProvider.overrideWithValue(AsyncData(drRoles)),
        rawUserRolesProvider.overrideWithValue(AsyncData(drRoles)),
        unreadNotificationsCountProvider.overrideWith((ref) => 0),
        hasUnreadAcademicsClassProvider.overrideWith((ref) => false),
        hasUnreadAcademicsDeptProvider.overrideWith((ref) => false),
        hasUnreadAcademicsTnpProvider.overrideWith((ref) => false),
        classPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
        departmentPostsProvider
            .overrideWith((ref, id) => Stream.value([deptPost])),
        tnpPostsProvider.overrideWith((ref, id) => Stream.value(const [])),
      ],
    );
    addTearDown(container.dispose);

    // 1. In AcademicsScreen -> Department tab (even with DR active OR Student View), no delete option
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: AcademicsScreen(initialTabIndex: 1)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HOD Meeting'), findsOneWidget);
    expect(find.byTooltip('Delete announcement'), findsNothing);

    // Also open detail screen from Academics -> Department: no trash delete icon
    await tester.tap(find.text('HOD Meeting'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete announcement'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Even in Student View, Academics -> Department hides delete option
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete announcement'), findsNothing);

    // 2. Inside DeptNoticesFeedScreen (non-DR dashboard), delete option is also hidden
    container.read(studentViewModeProvider.notifier).state = false;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DeptNoticesFeedScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('HOD Meeting'), findsOneWidget);
    expect(find.byTooltip('Delete announcement'), findsNothing);

    // 3. Inside DR Dashboard GroupFeed (default allowDelete: true, studentView = false), DR sees delete option
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: GroupFeed(
              postsAsync: AsyncData([deptPost]),
              canPost: true,
              groupType: GroupType.department,
              scopeId: 'dept-cse',
              emptyTitle: 'No notices',
              emptySubtitle: 'None',
              emptyIcon: Icons.campaign_outlined,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete announcement'), findsOneWidget);
  });
}

class _FakeProfileRepoForDeleteTest implements ProfileRepository {
  _FakeProfileRepoForDeleteTest(this._profile);
  final ProfileModel _profile;

  @override
  Future<ProfileModel?> getProfile(String userId) async => _profile;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
