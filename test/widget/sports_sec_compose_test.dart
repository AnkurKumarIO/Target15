import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/academics_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/sports_feed_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/sports_screen.dart';
import 'package:college_buddy/features/communities/presentation/screens/tnp_feed_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _FakeProfileNotifier extends StateNotifier<AsyncValue<ProfileModel?>>
    implements CurrentProfileNotifier {
  _FakeProfileNotifier(ProfileModel profile) : super(AsyncValue.data(profile));

  @override
  bool get isDev => true;

  @override
  Future<void> loadProfile() async {}

  @override
  Future<void> completeSection(ClassModel selected) async {
    throw UnsupportedError('Section selection is outside this fixture');
  }

  @override
  Future<bool> updateProfile({
    required String fullName,
    required String rollNo,
    required String departmentId,
    required int year,
    String? classId,
    DepartmentModel? department,
    ClassModel? classModel,
  }) async =>
      true;
}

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

  ProviderContainer createSportsSecContainer() {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        devModeProvider.overrideWith(
          (ref) => DevModeNotifier()..loginAsDev(),
        ),
        currentProfileProvider.overrideWith(
          (ref) => _FakeProfileNotifier(
            const ProfileModel(
              id: 'dev-user-001',
              email: 'sports@students.vnit.ac.in',
              fullName: 'Sports Sec',
              departmentId: 'dept-cse',
              year: 3,
              classId: 'cls-cse-3a',
              isOnboarded: true,
            ),
          ),
        ),
      ],
    );
    container
        .read(devRoleProvider.notifier)
        .setRole(DevPreviewRole.sportsSecretary);
    return container;
  }

  testWidgets(
      'SportsScreen hides post button while SportsFeedScreen dashboard allows Sports Secretary to post',
      (tester) async {
    final container = createSportsSecContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: SportsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Campus sports'), findsNothing);
    expect(find.text('Sports notices'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SportsFeedScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.text('Sports Secretary')),
        findsOneWidget);
    expect(find.text('Sports notices'), findsOneWidget);
    expect(find.text('Campus sports'), findsNothing);
    expect(find.text('Sports Feed'), findsNothing);
    expect(find.byTooltip('Search sports notices'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('AcademicsScreen can open directly on the TNP feed',
      (tester) async {
    final container = createSportsSecContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: AcademicsScreen(initialTabIndex: 2),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Training & Placement'), findsNothing);
    expect(find.text('Opportunities & Notices'), findsOneWidget);
    expect(
        find.byTooltip('Search companies and opportunities'), findsOneWidget);
  });

  testWidgets('Sports Secretary publishes to their department Sports feed',
      (tester) async {
    final container = createSportsSecContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SportsFeedScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<ComposePostSheet>(find.byType(ComposePostSheet)).scopeId,
        'dept-cse');
    expect(find.text('Sports Notice'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'CSE badminton trials start Friday.',
    );
    final publishButton = find.text('Publish');
    await tester.ensureVisible(publishButton);
    await tester.tap(publishButton);
    await tester.pumpAndSettle();

    final created = container.read(devGroupPostsProvider).single;
    expect(created.authorRole, 'Sports Secretary');
    expect(created.groupType, GroupType.sports);
    expect(created.departmentId, 'dept-cse');
  });

  testWidgets('TNP posts are saved under the selected department',
      (tester) async {
    final container = createSportsSecContainer();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.tnpRep);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: TnpFeedScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('TNP Rep'), findsOneWidget);
    expect(find.text('Opportunities & Notices'), findsOneWidget);
    expect(find.text('Training & Placement'), findsNothing);
    expect(find.text('TNP Feed'), findsNothing);
    expect(
        find.byTooltip('Search companies and opportunities'), findsOneWidget);
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<ComposePostSheet>(find.byType(ComposePostSheet)).scopeId,
        'dept-cse');
    expect(find.text('TNP Notice'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'CSE placement drive eligibility is published.',
    );
    final publishButton = find.text('Publish');
    await tester.ensureVisible(publishButton);
    await tester.tap(publishButton);
    await tester.pumpAndSettle();

    final created = container.read(devGroupPostsProvider).single;
    expect(created.authorRole, 'T&P Representative');
    expect(created.groupType, GroupType.tnp);
    expect(created.departmentId, 'dept-cse');
  });

  testWidgets('GroupPostCard renders schedule metadata', (tester) async {
    final container = createSportsSecContainer();
    addTearDown(container.dispose);
    final post = GroupPostModel(
      id: 'gp-trial-1',
      authorId: 'dev-user-001',
      groupType: GroupType.department,
      departmentId: 'dept-cse',
      title: 'Cricket Trials',
      body:
          '[Schedule]\nDate: Fri, 18 Dec 2026\nTime: 6:30 AM\nVenue: Main Ground\n\nBring kit.',
      isApproved: true,
      createdAt: DateTime.now(),
      authorName: 'Sports Secretary',
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: GroupPostCard(post: post),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SCHEDULE'), findsOneWidget);
    expect(find.text('Fri, 18 Dec 2026'), findsOneWidget);
    expect(find.text('6:30 AM'), findsOneWidget);
    expect(find.text('Main Ground'), findsOneWidget);
    expect(find.text('Cricket Trials'), findsOneWidget);
  });
}
