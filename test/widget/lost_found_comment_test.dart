import 'dart:async';

import 'package:college_buddy/models/comment_model.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:college_buddy/models/post_model.dart';
import 'package:college_buddy/providers/feed_provider.dart';
import 'package:college_buddy/services/post_service.dart';
import 'package:college_buddy/widgets/lf/comment_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _DelayedCommentPostService implements PostService {
  _DelayedCommentPostService(this._posts);

  final List<PostModel> _posts;
  final List<CommentModel> inserted = [];
  Completer<void>? nextCommentCompleter;

  @override
  bool get isBackendEnabled => true;

  @override
  List<PostModel> get posts => List.unmodifiable(_posts);

  @override
  List<NotificationModel> get notifications => const [];

  @override
  Future<List<PostModel>> loadPosts() async => List<PostModel>.from(_posts);

  @override
  Future<void> addComment(String postId, CommentModel comment) async {
    inserted.add(comment);
    if (nextCommentCompleter != null) {
      await nextCommentCompleter!.future;
    }
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx >= 0) {
      _posts[idx] = _posts[idx].copyWith(
        comments: [..._posts[idx].comments, comment],
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
      'CommentSheet ignores double-taps and concurrent IME submits while posting',
      (tester) async {
    final post = PostModel(
      id: 'lf-1',
      userId: 'owner-1',
      userName: 'Owner',
      type: PostType.lost,
      title: 'Lost ID Card',
      description: 'Near Library',
      category: 'ID / Cards',
      location: 'Library',
      createdAt: DateTime(2026, 12, 17),
    );
    final service = _DelayedCommentPostService([post]);
    final firstWrite = Completer<void>();
    service.nextCommentCompleter = firstWrite;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          postServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: CommentSheet(
              post: post,
              userId: 'user-2',
              userName: 'Finder',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Found it at desk!');
    await tester.pump();

    // Tap send twice rapidly and trigger IME send while the first write is still in flight.
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.tap(find.byTooltip('Send comment'));
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();

    expect(service.inserted, hasLength(1));

    // Complete first request cleanly.
    firstWrite.complete();
    service.nextCommentCompleter = null;
    await tester.pumpAndSettle();

    expect(find.text('Comments (1)'), findsOneWidget);
    expect(find.text('Found it at desk!'), findsOneWidget);
    expect(service.inserted, hasLength(1));

    // Sending a second distinct comment afterwards still works normally.
    await tester.enterText(find.byType(TextField), 'Left with guard.');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(service.inserted, hasLength(2));
    expect(find.text('Comments (2)'), findsOneWidget);
  });
}
