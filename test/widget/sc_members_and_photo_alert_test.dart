import 'dart:convert';
import 'dart:typed_data';

import 'package:college_buddy/core/services/file_picker_helper.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/council/presentation/screens/council_dashboard_screen.dart';
import 'package:college_buddy/features/council/presentation/screens/council_members_tab.dart';
import 'package:college_buddy/features/council/presentation/screens/student_council_directory_screen.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _FakeMediaUploadService extends Fake implements MediaUploadService {
  String? uploadedBucket;

  // 1x1 transparent PNG
  static final _pngBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  @override
  Future<List<PickedBinaryFile>> pickImages({bool allowMultiple = true}) async {
    return [
      PickedBinaryFile(
        name: 'avatar.png',
        bytes: Uint8List.fromList(_pngBytes),
        mimeType: 'image/png',
      ),
    ];
  }

  @override
  Future<String> uploadImage(
    PickedBinaryFile file, {
    String bucket = 'communities',
    String folder = 'images',
  }) async {
    uploadedBucket = bucket;
    return 'data:image/png;base64,${base64Encode(_pngBytes)}';
  }
}

class _FakeScCouncilRepository extends Fake implements CouncilRepository {
  _FakeScCouncilRepository(this.members);

  final List<ScMemberAssignment> members;
  String? lastAssignedUserId;
  String? lastAssignedPost;
  String? lastUpdatedPhotoUrl;

  static const _candidates = [
    ProfileModel(
      id: 'stu-1',
      email: 'priya@students.vnit.ac.in',
      fullName: 'Priya Nair',
      rollNo: 'BT23CSE010',
    ),
  ];

  @override
  Future<List<ScMemberAssignment>> getScMembers() async =>
      List<ScMemberAssignment>.from(members);

  @override
  Future<List<ProfileModel>> searchUsers(String query) async {
    final q = query.trim().toLowerCase();
    return _candidates
        .where((p) => (p.fullName ?? '').toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<List<String>> getUserExistingPosts(String userId) async => const [];

  @override
  Future<void> assignScMember({
    required String userId,
    required String post,
  }) async {
    lastAssignedUserId = userId;
    lastAssignedPost = post;
    final p = _candidates.firstWhere((c) => c.id == userId);
    members.add(ScMemberAssignment(
      rowId: 'row-${members.length + 1}',
      userId: userId,
      fullName: p.fullName ?? 'Unknown',
      rollNo: p.rollNo ?? '—',
      email: p.email,
      portfolio: post,
    ));
  }

  @override
  Future<void> updateScMemberPhoto({
    required String userId,
    required String photoUrl,
  }) async {
    lastUpdatedPhotoUrl = photoUrl;
  }

  @override
  Future<Map<String, int>> getOverviewStats() async => const {
        'totalStudents': 100,
        'pendingApprovals': 0,
        'deptsMissingDr': 0,
        'clubsMissingHead': 0,
      };
}

void main() {
  testWidgets(
      'CouncilMembersTab enforces compulsory Post + Candidate and renders SC photo state',
      (tester) async {
    final mockSupabase = _MockSupabaseClient();
    final mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(
      const User(
        id: 'sc-self',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01T00:00:00Z',
      ),
    );

    final repo = _FakeScCouncilRepository([
      const ScMemberAssignment(
        rowId: 'row-self',
        userId: 'sc-self',
        fullName: 'Rohan Sharma',
        rollNo: 'BT22CSE001',
        email: 'rohan@students.vnit.ac.in',
        portfolio: 'General Secretary (Male)',
      ),
    ]);

    const rolesState = UserRolesState(
      roles: [
        UserRoleModel(
          id: 'row-self',
          userId: 'sc-self',
          role: AppRole.councilMember,
          portfolio: 'General Secretary (Male)',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          councilRepositoryProvider.overrideWithValue(repo),
          currentUserRolesProvider
              .overrideWith((_) => Stream.value(rolesState)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CouncilMembersTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Upload Your Profile Picture'), findsOneWidget);
    expect(find.text('General Secretary (Male)'), findsOneWidget);
    expect(find.text('Photo pending'), findsOneWidget);
    expect(find.text('Council Members (1)'), findsOneWidget);
    expect(find.text('Student Council'), findsNothing);

    // Open Add Member sheet
    await tester.tap(find.text('Add Member'));
    await tester.pumpAndSettle();

    expect(find.text('Add Council Member'), findsOneWidget);
    expect(find.text('Post *'), findsOneWidget);
    expect(find.text('Candidate *'), findsOneWidget);

    // Submitting empty shows compulsory validation errors
    await tester.tap(find.text('Appoint Member'));
    await tester.pumpAndSettle();

    expect(find.text('Please select a post'), findsOneWidget);
    expect(find.text('Please select a candidate'), findsOneWidget);
    expect(repo.lastAssignedUserId, isNull);

    // Select General Secretary (Female) post
    await tester.tap(find.byType(DropdownButtonFormField<ScPostOption>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('General Secretary (Female)').last);
    await tester.pumpAndSettle();

    // Select candidate from search
    await tester.tap(find.text('Search & select student candidate…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Priya');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Priya Nair'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Appoint Member'));
    await tester.pumpAndSettle();

    expect(repo.lastAssignedUserId, 'stu-1');
    expect(repo.lastAssignedPost, 'General Secretary (Female)');
    expect(find.text('General Secretary (Female)'), findsOneWidget);
  });

  testWidgets(
      'CouncilDashboardScreen alerts SC member without photo and clears prompt on upload',
      (tester) async {
    final mockSupabase = _MockSupabaseClient();
    final mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);

    final fakeUploader = _FakeMediaUploadService();
    final repo = _FakeScCouncilRepository(const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          mediaUploadServiceProvider.overrideWithValue(fakeUploader),
          councilRepositoryProvider.overrideWithValue(repo),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (_) => DevRoleNotifier()..setRole(DevPreviewRole.councilMember),
          ),
          overviewStatsProvider.overrideWith((_) async => const {
                'totalStudents': 100,
                'pendingApprovals': 0,
                'deptsMissingDr': 0,
                'clubsMissingHead': 0,
              }),
          allClassesSummaryProvider.overrideWith((_) async => const []),
          pendingApprovalsProvider.overrideWith((_) => Stream.value(const [])),
          notificationsControllerProvider
              .overrideWith((_) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: CouncilDashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Login alert dialog and persistent upload banner appear immediately
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Upload Profile Picture'), findsOneWidget);
    expect(find.text('Upload your profile picture'), findsOneWidget);

    // Tap Upload Photo in the alert dialog -> uploads to sc_avatars & clears banner
    await tester.tap(find.text('Upload Photo'));
    await tester.pumpAndSettle();

    expect(fakeUploader.uploadedBucket, 'sc_avatars');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Upload your profile picture'), findsNothing);
  });

  testWidgets(
      'ProfileScreen displays uploaded SC profile picture and post in SC mode',
      (tester) async {
    final mockSupabase = _MockSupabaseClient();
    final mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);

    const scPhotoDataUri =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (_) => DevRoleNotifier()..setRole(DevPreviewRole.councilMember),
          ),
          devScPhotoUrlProvider.overrideWith((_) => scPhotoDataUri),
          pendingApprovalsProvider.overrideWith((_) => Stream.value(const [])),
          notificationsControllerProvider
              .overrideWith((_) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('General Secretary (Male)'), findsOneWidget);
    expect(find.byTooltip('Change SC photo'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets(
      'StudentCouncilDirectoryScreen renders all council members in hierarchy with photos',
      (tester) async {
    const photoDataUri =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

    final repo = _FakeScCouncilRepository(const [
      ScMemberAssignment(
        rowId: 'r-custom',
        userId: 'u-4',
        fullName: 'Zoya Khan',
        rollNo: 'BT23ARC005',
        email: 'zoya@students.vnit.ac.in',
        year: 3,
        departmentCode: 'ARC',
        portfolio: 'Hostel Secretary',
      ),
      ScMemberAssignment(
        rowId: 'r-cult',
        userId: 'u-3',
        fullName: 'Kabir Verma',
        rollNo: 'BT23MEC021',
        email: 'kabir@students.vnit.ac.in',
        year: 3,
        departmentCode: 'MEC',
        portfolio: 'Cultural Secretary',
        photoUrl: photoDataUri,
      ),
      ScMemberAssignment(
        rowId: 'r-gsf',
        userId: 'u-2',
        fullName: 'Ananya Rao',
        rollNo: 'BT22ECE014',
        email: 'ananya@students.vnit.ac.in',
        year: 4,
        departmentCode: 'ECE',
        portfolio: 'General Secretary (Female)',
        photoUrl: photoDataUri,
      ),
      ScMemberAssignment(
        rowId: 'r-gsm',
        userId: 'u-1',
        fullName: 'Aarav Sharma',
        rollNo: 'BT22CSE001',
        email: 'aarav@students.vnit.ac.in',
        year: 4,
        departmentCode: 'CSE',
        portfolio: 'General Secretary (Male)',
        photoUrl: photoDataUri,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          councilRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          home: StudentCouncilDirectoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('General Secretaries'), findsOneWidget);
    expect(find.text('Secretaries & Office Bearers'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(3));

    final gsMaleY = tester.getTopLeft(find.text('Aarav Sharma')).dy;
    final gsFemaleY = tester.getTopLeft(find.text('Ananya Rao')).dy;
    final cultY = tester.getTopLeft(find.text('Kabir Verma')).dy;
    expect(gsMaleY, lessThan(gsFemaleY));
    expect(gsFemaleY, lessThan(cultY));

    await tester.scrollUntilVisible(find.text('Zoya Khan'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Hostel Secretary'), findsOneWidget);
    expect(find.text('Zoya Khan'), findsOneWidget);
  });
}
