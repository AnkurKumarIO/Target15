import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/models/post_model.dart' show samplePosts;
import 'package:college_buddy/providers/feed_provider.dart';
import 'package:college_buddy/widgets/lf/feed_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

class _Repo extends Mock implements CampusFeedRepository {}

void main() {
  bool allowed(DevPreviewRole role, PostSource source,
          {String? classId, bool own = false}) =>
      canDeletePost(
          source: source,
          userId: 'me',
          authorId: own ? 'me' : 'someone',
          roles: devRolesStateFor(role),
          classId: classId);

  test('Authors, admins and council get only their own moderation scope', () {
    for (final source in PostSource.values) {
      expect(allowed(DevPreviewRole.student, source, own: true),
          source != PostSource.broadcast);
      expect(allowed(DevPreviewRole.student, source), isFalse);
      expect(allowed(DevPreviewRole.admin, source), isTrue);
      expect(allowed(DevPreviewRole.councilMember, source),
          source == PostSource.campus);
    }
    expect(allowed(DevPreviewRole.cr, PostSource.group, classId: 'cls-cse-3a'),
        isTrue);
    expect(allowed(DevPreviewRole.cr, PostSource.group, classId: 'other'),
        isFalse);
    expect(allowed(DevPreviewRole.clubHead, PostSource.group), isFalse);
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final status in PostStatus.values) {
    testWidgets('Campus author can cancel and delete a ${status.name} post',
        (tester) async {
      final repo = _Repo();
      when(() => repo.deletePost('item')).thenAnswer((_) async {});
      await tester.pumpWidget(ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(devUser),
            effectiveUserRolesProvider
                .overrideWithValue(const AsyncData(UserRolesState.empty())),
            campusFeedRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: CampusPostCard(
            showStatusBadge: true,
            post: CampusPostModel(
                id: 'item',
                authorId: devUser.id,
                kind: PostKind.notice,
                status: status,
                title: 'Room change',
                body: 'Meet in 204',
                createdAt: DateTime.now()),
          ))))));
      await tap(tester, find.byTooltip('Delete post'));
      await tap(tester, find.text('Cancel'));
      verifyNever(() => repo.deletePost(any()));
      await tap(tester, find.byTooltip('Delete post'));
      await tap(tester, find.text('Delete'));
      verify(() => repo.deletePost('item')).called(1);
      expect(find.text('Post deleted.'), findsOneWidget);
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
}
