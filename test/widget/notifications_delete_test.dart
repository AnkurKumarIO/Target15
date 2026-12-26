import 'dart:async';

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/notifications/data/notifications_repository.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeNotificationsRepository implements NotificationsRepository {
  _FakeNotificationsRepository({this.shouldThrowOnDelete = false});

  final bool shouldThrowOnDelete;
  final List<List<String>> deletedBatches = [];

  @override
  Future<void> deleteIds(String uid, Iterable<String> ids) async {
    if (shouldThrowOnDelete) {
      throw Exception('delete failed');
    }
    deletedBatches.add(ids.toList());
  }

  @override
  Future<void> markAsRead(String id) async {}

  @override
  Future<void> markIdsAsRead(String uid, Iterable<String> ids) async {}

  @override
  Future<void> markAllAsRead(String uid, DateTime through) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const testUser = User(
    id: 'user-1',
    appMetadata: <String, dynamic>{'provider': 'google'},
    userMetadata: <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-12-01T00:00:00.000Z',
    email: 'student1@students.vnit.ac.in',
  );

  List<NotificationModel> sampleNotifications() => [
        NotificationModel(
          id: 'n1',
          userId: testUser.id,
          title: 'First Alert',
          body: 'First notification body',
          type: AppNotificationType.general,
          createdAt: DateTime(2026, 12, 14, 10, 0),
        ),
        NotificationModel(
          id: 'n2',
          userId: testUser.id,
          title: 'Second Alert',
          body: 'Second notification body',
          type: AppNotificationType.eventUpdated,
          createdAt: DateTime(2026, 12, 14, 9, 0),
        ),
        NotificationModel(
          id: 'n3',
          userId: testUser.id,
          title: 'Third Alert',
          body: 'Third notification body',
          type: AppNotificationType.adminAnnouncement,
          createdAt: DateTime(2026, 12, 14, 8, 0),
          isRead: true,
        ),
      ];

  Widget buildTestApp({
    required _FakeNotificationsRepository repo,
    required StreamController<List<NotificationModel>> streamController,
  }) {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) => testUser),
        notificationsRepositoryProvider.overrideWithValue(repo),
        notificationsActionsProvider.overrideWithValue(repo),
        notificationsControllerProvider
            .overrideWith((ref) => streamController.stream),
      ],
      child: const MaterialApp(
        home: NotificationsScreen(),
      ),
    );
  }

  group('Notifications deletion UX', () {
    testWidgets(
        'swipe right and left deletes notifications with undo and commits after SnackBar closes',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final controller = StreamController<List<NotificationModel>>();
      addTearDown(controller.close);

      await tester
          .pumpWidget(buildTestApp(repo: repo, streamController: controller));
      controller.add(sampleNotifications());
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsOneWidget);
      expect(find.text('Second Alert'), findsOneWidget);

      // Swipe right to delete First Alert.
      await tester.drag(find.text('First Alert'), const Offset(500, 0));
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsNothing);
      expect(find.text('Notification deleted'), findsOneWidget);
      expect(find.text('UNDO'), findsOneWidget);

      // Tap UNDO to restore First Alert before commit.
      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsOneWidget);
      expect(repo.deletedBatches, isEmpty);

      // Swipe left to delete Second Alert and let SnackBar expire.
      await tester.drag(find.text('Second Alert'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(find.text('Second Alert'), findsNothing);
      expect(find.text('Notification deleted'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(repo.deletedBatches, [
        ['n2'],
      ]);
    });

    testWidgets(
        '3-dot Clear all notifications supports undo and commits all IDs when not undone',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final controller = StreamController<List<NotificationModel>>();
      addTearDown(controller.close);

      await tester
          .pumpWidget(buildTestApp(repo: repo, streamController: controller));
      controller.add(sampleNotifications());
      await tester.pumpAndSettle();

      // Open 3-dot overflow menu and tap Clear all notifications.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear all notifications'));
      await tester.pumpAndSettle();

      expect(find.text('No Notifications Yet'), findsOneWidget);
      expect(find.text('All notifications cleared'), findsOneWidget);
      expect(find.text('UNDO'), findsOneWidget);

      // Undo restores every notification.
      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsOneWidget);
      expect(find.text('Second Alert'), findsOneWidget);
      expect(find.text('Third Alert'), findsOneWidget);
      expect(repo.deletedBatches, isEmpty);

      // Clear all again and allow SnackBar to close so deletion commits.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear all notifications'));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(repo.deletedBatches, hasLength(1));
      expect(repo.deletedBatches.single.toSet(), {'n1', 'n2', 'n3'});
    });

    testWidgets(
        'long-press multi-select deletes selected notifications with undo and commits',
        (tester) async {
      final repo = _FakeNotificationsRepository();
      final controller = StreamController<List<NotificationModel>>();
      addTearDown(controller.close);

      await tester
          .pumpWidget(buildTestApp(repo: repo, streamController: controller));
      controller.add(sampleNotifications());
      await tester.pumpAndSettle();

      // Long-press First Alert to enter selection mode.
      await tester.longPress(find.text('First Alert'));
      await tester.pumpAndSettle();

      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byTooltip('Delete selected'), findsOneWidget);

      // Tap Third Alert to multi-select.
      await tester.tap(find.text('Third Alert'));
      await tester.pumpAndSettle();

      expect(find.text('2 selected'), findsOneWidget);

      // Delete selected items.
      await tester.tap(find.byTooltip('Delete selected'));
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsNothing);
      expect(find.text('Second Alert'), findsOneWidget);
      expect(find.text('Third Alert'), findsNothing);
      expect(find.text('2 notifications deleted'), findsOneWidget);
      expect(find.text('UNDO'), findsOneWidget);

      // Undo restores both items.
      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsOneWidget);
      expect(find.text('Third Alert'), findsOneWidget);
      expect(repo.deletedBatches, isEmpty);

      // Re-select single item and commit deletion.
      await tester.longPress(find.text('First Alert'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete selected'));
      await tester.pumpAndSettle();

      expect(find.text('Notification deleted'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(repo.deletedBatches, [
        ['n1'],
      ]);
    });

    testWidgets(
        'restores notification and shows error SnackBar if commit fails',
        (tester) async {
      final repo = _FakeNotificationsRepository(shouldThrowOnDelete: true);
      final controller = StreamController<List<NotificationModel>>();
      addTearDown(controller.close);

      await tester
          .pumpWidget(buildTestApp(repo: repo, streamController: controller));
      controller.add(sampleNotifications());
      await tester.pumpAndSettle();

      await tester.drag(find.text('First Alert'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('First Alert'), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.text('First Alert'), findsOneWidget);
      expect(
        find.text('Could not delete notification(s). Try again.'),
        findsOneWidget,
      );
    });
  });
}
