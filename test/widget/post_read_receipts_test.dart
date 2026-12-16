import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/group_post_detail_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_council_messages_tab.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_feed_tab.dart';
import 'package:college_buddy/features/main_page/presentation/screens/my_posts_screen.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CampusPostModel _sampleCampusPost({
  String id = 'post-1',
  PostStatus status = PostStatus.approved,
  CampusPostAudience audience = CampusPostAudience.everyone,
  List<String> audienceTargetIds = const [],
}) {
  return CampusPostModel(
    id: id,
    authorId: 'sc-author-1',
    authorName: 'General Secretary',
    authorRole: 'Council Member',
    audience: audience,
    audienceTargetIds: audienceTargetIds,
    kind: PostKind.notice,
    title: 'Important Campus Notice',
    body: 'Please read carefully.',
    status: status,
    createdAt: DateTime(2026, 12, 16, 10, 0),
  );
}

GroupPostModel _sampleGroupPost({
  String id = 'gpost-1',
  GroupType groupType = GroupType.classGroup,
}) {
  return GroupPostModel(
    id: id,
    authorId: 'cr-user-1',
    authorName: 'Class CR',
    authorRole: 'CR',
    groupType: groupType,
    classId: 'cls-cse-3a',
    title: 'Lab Rescheduled',
    body: 'OS Lab moved to 3 PM in Lab 2.',
    createdAt: DateTime(2026, 12, 16, 9, 30),
  );
}

void main() {
  testWidgets(
      'Student CampusPostCard marks post as read and hides seen count; pending hides control',
      (tester) async {
    final repo = PreviewPostReadRepository(
      getCurrentUserId: () => 'student-1',
      initialCampusReads: {
        'post-1': {'student-0', 'student-9'},
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          postReadRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                CampusPostCard(post: _sampleCampusPost(id: 'post-1')),
                CampusPostCard(
                  post: _sampleCampusPost(
                    id: 'post-pending',
                    status: PostStatus.pending,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mark as read'), findsOneWidget);
    expect(find.textContaining('Seen by'), findsNothing);

    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();

    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Mark as read'), findsNothing);
    expect(
      await repo.getCampusPostStats('post-1'),
      const PostReadStats(isRead: true, readCount: 3),
    );
  });

  testWidgets(
      'DR marks Council message as read, and SC sees updated count in MainFeedTab & MyPostsScreen',
      (tester) async {
    var activeUser = 'dr-user-1';
    final repo = PreviewPostReadRepository(
      getCurrentUserId: () => activeUser,
      initialCampusReads: {
        'council-msg-1': {'dr-user-2', 'dr-user-3'},
      },
    );

    final msg = _sampleCampusPost(
      id: 'council-msg-1',
      audience: CampusPostAudience.specificDr,
      audienceTargetIds: const ['dr-user-1', 'dr-user-2'],
    );

    // 1. DR views DrCouncilMessagesTab and marks as read
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (ref) => DevRoleNotifier()..setRole(DevPreviewRole.dr)),
          postReadRepositoryProvider.overrideWithValue(repo),
          drCouncilMessagesProvider.overrideWith((ref) => Stream.value([msg])),
        ],
        child: const MaterialApp(
          home: Scaffold(body: DrCouncilMessagesTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mark as read'), findsOneWidget);
    expect(find.textContaining('Seen by'), findsNothing);

    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();

    expect(find.text('Read'), findsOneWidget);

    // 2. SC views MainFeedTab -> sees "Seen by 3" and no "Mark as read"
    activeUser = 'sc-author-1';
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('sc-main-feed'),
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (ref) => DevRoleNotifier()..setRole(DevPreviewRole.councilMember)),
          postReadRepositoryProvider.overrideWithValue(repo),
          dashboardFeedProvider.overrideWith((ref) => Stream.value([msg])),
          myPostsProvider.overrideWith((ref) async => [msg]),
        ],
        child: const MaterialApp(
          home: Scaffold(body: MainFeedTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seen by 3'), findsOneWidget);
    expect(find.text('Mark as read'), findsNothing);

    // 3. Author views MyPostsScreen -> also sees "Seen by 3"
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('sc-my-posts'),
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (ref) => DevRoleNotifier()..setRole(DevPreviewRole.councilMember)),
          postReadRepositoryProvider.overrideWithValue(repo),
          dashboardFeedProvider.overrideWith((ref) => Stream.value([msg])),
          myPostsProvider.overrideWith((ref) async => [msg]),
        ],
        child: const MaterialApp(
          home: MyPostsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seen by 3'), findsOneWidget);
    expect(find.text('Mark as read'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'GroupPostCard shows Mark as read to students, Seen by count to CR/DR, and propagates to detail screen',
      (tester) async {
    final repo = PreviewPostReadRepository(
      getCurrentUserId: () => 'student-1',
      initialGroupReads: {
        'gpost-1': {'student-2', 'student-3', 'student-4'},
      },
    );

    final post = _sampleGroupPost();

    // Student view GroupPostCard
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          postReadRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: GroupPostCard(
              post: post,
              allowDelete: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mark as read'), findsOneWidget);
    expect(find.textContaining('Seen by'), findsNothing);

    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    expect(find.text('Read'), findsOneWidget);

    // Open full announcement detail screen
    await tester.tap(find.text('View full announcement'));
    await tester.pumpAndSettle();

    expect(find.byType(GroupPostDetailScreen), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    expect(find.textContaining('Seen by'), findsNothing);

    // Sender / CR dashboard view sees "Seen by 4" and no "Mark as read"
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('cr-dashboard-card'),
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          postReadRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: GroupPostCard(
              post: post,
              allowDelete: true,
              showMarkAsRead: false,
              showReadCount: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seen by 4'), findsOneWidget);
    expect(find.text('Mark as read'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
